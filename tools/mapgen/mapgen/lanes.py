"""Generates the lane graph and the parking spots for the traffic in the game.

python -m mapgen.lanes [output file]

Run this again after changing roads, props, mission positions or named points.

Format of lanes.json, all positions in whole centimeters (x east, z south):
  lanes: [kind, speed in km/h, flags, next links, x, z, dx, dz, dx, dz, ...]   flags: 1 roundabout, 2 leaves the map
  links: [from lane, to lane, links that go first, other links in the way, x, z, dx, dz, ...]
  spots: [x, z, yaw in thousandths of a radian, 1 on a pavement or 0, x, z, yaw, ...]
  signals: [x, z, kind per phase, heads]   kind: 0 main road, 1 side road, 2 people cross and all cars wait
    heads: [lane, stop line in cm from the start of the lane, phase, pole x, pole z, pole yaw in thousandths of a
            radian, 1 when a traffic_light prop of the world stands at the pole, lane, ...]
A link is the way over a junction from the end of one lane to the start of the next.
A signal is one junction or crossing with traffic lights. Its phases get green one after the other.
"""

from __future__ import annotations

import json
import math
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon

from . import addresses, buildings, landcover, osm, props, roads
from .config import ROOT
from .geometry import polygons, union

GAME = ROOT.parents[1] / "game"
OUTPUT = GAME / "traffic" / "data" / "lanes.json"
POINTS = GAME / "world" / "points.json"
MISSION_FILES = ("missions/data/*.json", "people/data/*.json")

# Index in this list is the kind in the file.
KINDS = ("motorway", "primary", "secondary", "tertiary", "unclassified", "residential", "living_street")
RANKS = {"motorway": 4, "primary": 3, "secondary": 2, "tertiary": 1}
SPEEDS = {"motorway": 100, "primary": 70, "secondary": 50, "tertiary": 50, "unclassified": 45, "residential": 30,
          "living_street": 15}
CLOSED = {"no", "private", "designated", "agricultural", "forestry"}
ROUNDABOUT, EXIT = 1, 2

# Roads end this far inside the map.
MAP_MARGIN = 15.0
CYCLE_LANES = 2.4
SAMPLE = 3.0
# Half the width that a driving car needs.
BODY = 0.95
TURN_RADIUS = 3.0
SHARP = -0.8
MIN_COMPONENT = 400.0

CAR_LENGTH, CAR_WIDTH = 4.7, 1.95
PARALLEL_STEP, PERPENDICULAR_STEP = 6.0, 2.6
# Streets without mapped parking get pairs of cars beside the road, this far apart.
STREET_STEP = 24.0
JUNCTION_MARGIN = 9.0
POINT_MARGIN, PUMP_MARGIN = 6.5, 16.0
# A stop line further than this before the end of its lane belongs to a crossing for people.
SIGNAL_REACH = 45.0
# Stop lines whose junctions are closer together than this share one set of phases.
SIGNAL_CLUSTER = 40.0
# Directions that differ less than about 40 degrees, or are opposite, get green together.
SAME_AXIS = 0.766
MAIN, SIDE, WALK = 0, 1, 2
POLE_REACH = 9.0
PROP_MARGINS = {"street_lamp": 0.35, "traffic_light": 0.35, "bollard": 0.35, "bench": 0.9, "bin": 0.6, "post_box": 0.7,
                "bus_stop": 2.5, "power_tower": 4.0, "shrub": 0.4}


@dataclass
class Piece:
    """A road between two nodes where traffic has a choice, or where the road changes."""

    refs: list[int]
    points: np.ndarray
    road: roads.Road
    speed: int


@dataclass
class Lane:
    kind: int
    speed: int
    flags: int
    line: LineString
    start: int
    end: int
    piece: int
    rank: float
    alive: bool = True
    # OSM nodes along the lane, in driving direction.
    refs: tuple[int, ...] = ()


@dataclass
class Link:
    source: int
    target: int
    line: LineString
    node: int
    is_left: bool = False
    first: list[int] = field(default_factory=list)
    crossing: list[int] = field(default_factory=list)
    alive: bool = True


def _unit(vector: np.ndarray) -> np.ndarray:
    return vector / max(float(np.linalg.norm(vector)), 1e-9)


def _right(direction: np.ndarray) -> np.ndarray:
    return np.array([-direction[1], direction[0]])


def _speed(road: roads.Road) -> int:
    kind = road.kind.removesuffix("_link")
    tag = road.tags.get("maxspeed", "")
    speed = int(tag) if tag.isdigit() else SPEEDS[kind]
    if road.kind.endswith("_link"):
        speed = min(speed, 50)
    if kind == "unclassified":
        # Narrow country lanes, nobody drives 60 there.
        speed = min(speed, 45)
    return min(speed, 30) if road.is_roundabout else min(speed, 100)


def is_open(road: roads.Road) -> bool:
    """Whether ordinary cars drive here."""
    return (road.kind.removesuffix("_link") in KINDS and road.tags.get("access") not in CLOSED
            and road.tags.get("motor_vehicle") not in CLOSED and road.tags.get("motorcar") not in CLOSED)


# --- Roads to pieces --------------------------------------------------------------------------

def split_roads(road_list: list[roads.Road]) -> list[Piece]:
    x0, z0, x1, z1 = (addresses.AREA[0] + MAP_MARGIN, addresses.AREA[1] + MAP_MARGIN,
                      addresses.AREA[2] - MAP_MARGIN, addresses.AREA[3] - MAP_MARGIN)
    uses: dict[int, int] = defaultdict(int)
    for road in road_list:
        for index, ref in enumerate(road.refs):
            uses[ref] += 1 if index in (0, len(road.refs) - 1) else 2
    pieces = []
    for road in road_list:
        coords = np.asarray(road.line.coords)
        inside = (coords[:, 0] > x0) & (coords[:, 0] < x1) & (coords[:, 1] > z0) & (coords[:, 1] < z1)
        start = None
        for index, ref in enumerate(road.refs):
            if not inside[index]:
                if start is not None and index - start > 1:
                    pieces.append(Piece(list(road.refs[start:index]), coords[start:index], road, _speed(road)))
                start = None
                continue
            if start is None:
                start = index
            elif uses[ref] != 2 or index == len(road.refs) - 1:
                pieces.append(Piece(list(road.refs[start:index + 1]), coords[start:index + 1], road, _speed(road)))
                start = index
    return _merge([p for p in pieces if len(p.refs) > 1 and LineString(p.points).length > 0.3])


def _merge(pieces: list[Piece]) -> list[Piece]:
    """Join pieces that continue in each other, so most lanes run from junction to junction."""
    ends: dict[int, list[int]] = defaultdict(list)
    for index, piece in enumerate(pieces):
        ends[piece.refs[0]].append(index)
        ends[piece.refs[-1]].append(index)
    alive = {index: piece for index, piece in enumerate(pieces)}
    for node, users in ends.items():
        if len(users) != 2 or users[0] == users[1]:
            continue
        a, b = (alive.get(i) for i in users)
        if a is None or b is None or not _fits(a, b) or a is b:
            continue
        if a.refs[-1] != node:
            if a.road.oneway:
                a, b = b, a
                users[0], users[1] = users[1], users[0]
            else:
                a = Piece(a.refs[::-1], a.points[::-1], a.road, a.speed)
        if b.refs[0] != node:
            if b.road.oneway:
                continue
            b = Piece(b.refs[::-1], b.points[::-1], b.road, b.speed)
        if a.refs[-1] != node or a.refs[0] == b.refs[-1]:
            continue
        joined = Piece(a.refs + b.refs[1:], np.vstack([a.points, b.points[1:]]), a.road, a.speed)
        alive[users[0]] = joined
        del alive[users[1]]
        for index, user in enumerate(ends[joined.refs[-1]]):
            if user == users[1]:
                ends[joined.refs[-1]][index] = users[0]
    return list(alive.values())


def _fits(a: Piece, b: Piece) -> bool:
    return (a.speed == b.speed and a.road.kind == b.road.kind and a.road.oneway == b.road.oneway
            and a.road.is_roundabout == b.road.is_roundabout and abs(_offset(a.road) - _offset(b.road)) < 0.05)


# --- Lanes ------------------------------------------------------------------------------------

def _drive_width(road: roads.Road) -> float:
    return road.width - (CYCLE_LANES if roads._has_cycle_lane(road.tags) else 0.0)


def _offset(road: roads.Road) -> float:
    """Distance of the right hand lane from the middle of the road."""
    width = _drive_width(road)
    if not road.oneway:
        return width / 4
    return 0.0 if road.lanes < 2 or width < 5.5 else width / 2 - 1.95


def _resample(points: np.ndarray, step: float) -> np.ndarray:
    line = LineString(points)
    count = max(int(math.ceil(line.length / step)), 2)
    return np.asarray([line.interpolate(i / count, normalized=True).coords[0] for i in range(count + 1)])


def _smooth(points: np.ndarray, rounds: int) -> np.ndarray:
    points = points.copy()
    for _ in range(rounds):
        points[1:-1] = points[1:-1] * 0.5 + (points[:-2] + points[2:]) * 0.25
    return points


def _side_line(points: np.ndarray, offset: float) -> LineString:
    """A smooth line beside a road, on the right hand side of its direction."""
    points = _smooth(_resample(points, SAMPLE), 2)
    along = np.gradient(points, axis=0)
    along /= np.maximum(np.linalg.norm(along, axis=1), 1e-9)[:, None]
    moved = points + np.column_stack([-along[:, 1], along[:, 0]]) * offset
    # On the inside of a sharp bend the line can run back for a moment.
    keep = [0]
    for i in range(1, len(moved)):
        if (moved[i] - moved[keep[-1]]) @ along[i] > 0.4:
            keep.append(i)
    if keep[-1] != len(moved) - 1:
        keep = (keep[:-1] if len(keep) > 1 else keep) + [len(moved) - 1]
    return LineString(_smooth(moved[keep], 1))


def build_lanes(pieces: list[Piece], give_way: set[int]) -> list[Lane]:
    arms: dict[int, list[Piece]] = defaultdict(list)
    for piece in pieces:
        arms[piece.refs[0]].append(piece)
        arms[piece.refs[-1]].append(piece)

    def setback(node: int, piece: Piece, length: float) -> float:
        if len(arms[node]) == 1:
            return 0.5
        if len(arms[node]) == 2:
            return min(2.5, length * 0.3)
        others = [p.road.width / 2 for p in arms[node] if p is not piece]
        return min(max(others) + 1.2, length * 0.35)

    lanes = []
    for index, piece in enumerate(pieces):
        kind = KINDS.index(piece.road.kind.removesuffix("_link"))
        directions = [(piece.refs, piece.points)]
        if not piece.road.oneway:
            directions.append((piece.refs[::-1], piece.points[::-1]))
        for refs, points in directions:
            line = _side_line(points, _offset(piece.road))
            length = line.length
            line = shapely.ops.substring(line, setback(refs[0], piece, length), length - setback(refs[-1], piece, length))
            if line.geom_type != "LineString" or line.length < 0.2:
                continue
            rank = RANKS.get(KINDS[kind], 0) + (0.0 if not give_way & set(refs[-4:]) else -0.5)
            flags = ROUNDABOUT if piece.road.is_roundabout else 0
            if len(arms[refs[-1]]) == 1 and _is_near_edge(points[-1]):
                flags |= EXIT
            lanes.append(Lane(kind, piece.speed, flags, line.simplify(0.06), refs[0], refs[-1], index, rank,
                              refs=tuple(refs)))
    return lanes


def _is_near_edge(at) -> bool:
    x0, z0, x1, z1 = addresses.AREA
    return min(at[0] - x0, x1 - at[0], at[1] - z0, z1 - at[1]) < 130.0


# --- Links ------------------------------------------------------------------------------------

def _ends(line: LineString) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """First and last point with the directions there."""
    coords = np.asarray(line.coords)
    return coords[0], _unit(coords[1] - coords[0]), coords[-1], _unit(coords[-1] - coords[-2])


def _curve(a: np.ndarray, da: np.ndarray, b: np.ndarray, db: np.ndarray) -> LineString:
    distance = float(np.linalg.norm(b - a))
    if distance < 0.05:
        return LineString([a, a + da * 0.05])
    angle = math.acos(float(np.clip(da @ db, -1.0, 1.0)))
    # The handle length that makes a circle of equal tangents.
    handle = distance * (1 / 3 if angle < 0.05 else 4 / 3 * math.tan(angle / 4) / (2 * math.sin(angle / 2)))
    handle = min(handle, distance * 0.7)
    t = np.linspace(0.0, 1.0, max(int(distance / 0.9), 2) + 1)[:, None]
    points = ((1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * (a + da * handle)
              + 3 * (1 - t) * t ** 2 * (b - db * handle) + t ** 3 * b)
    return LineString(points).simplify(0.04)


def _turn_back(a: np.ndarray, da: np.ndarray, b: np.ndarray, db: np.ndarray) -> LineString:
    """A wide loop at the end of a road, from the right hand lane to the one on the left."""
    gap = float(np.linalg.norm(b - a))
    radius = max(TURN_RADIUS, gap / 2)
    middle = (a + b) / 2 + da * (4.5 if gap < 2 * radius - 0.1 else 0.0)
    side = _right(da)
    arc = [middle + side * radius * math.cos(t) + da * radius * math.sin(t) for t in np.linspace(0.0, math.pi, 13)]
    into = np.asarray(_curve(a, da, arc[0], da).coords)
    out = np.asarray(_curve(arc[-1], -da, b, db).coords)
    return LineString(np.vstack([into, arc[1:-1], out]))


def build_links(lanes: list[Lane], is_blocked) -> list[Link]:
    starts: dict[int, list[int]] = defaultdict(list)
    for index, lane in enumerate(lanes):
        starts[lane.start].append(index)
    links: list[Link] = []
    for index, lane in enumerate(lanes):
        _, _, a, da = _ends(lane.line)
        options, back = [], []
        for target in starts[lane.end]:
            b, db, _, _ = _ends(lanes[target].line)
            if lanes[target].piece == lane.piece and lanes[target].start == lane.end and lanes[target].end == lane.start:
                back.append(target)
            elif da @ db > SHARP:
                options.append((target, _curve(a, da, b, db), float(_right(da) @ db) < -0.5))
        if not options and back and not lane.flags & ROUNDABOUT:
            b, db, _, _ = _ends(lanes[back[0]].line)
            options.append((back[0], _turn_back(a, da, b, db), True))
        for target, line, is_left in options:
            if not is_blocked(line):
                links.append(Link(index, target, line, lane.end, is_left))
    return links


def shorten_dead_ends(lanes: list[Lane], is_blocked) -> None:
    """Moves the end of a road back until there is room to turn around."""
    by_piece: dict[int, list[Lane]] = defaultdict(list)
    for lane in lanes:
        by_piece[lane.piece].append(lane)
    leaving: dict[int, int] = defaultdict(int)
    for lane in lanes:
        leaving[lane.start] += 1
    for lane in lanes:
        if len(by_piece[lane.piece]) != 2 or leaving[lane.end] != 1:
            continue
        back = next(other for other in by_piece[lane.piece] if other is not lane)
        for _ in range(12):
            _, _, a, da = _ends(lane.line)
            b, db, _, _ = _ends(back.line)
            if not is_blocked(_turn_back(a, da, b, db)) or min(lane.line.length, back.line.length) < 12.0:
                break
            lane.line = shapely.ops.substring(lane.line, 0.0, lane.line.length - 3.0)
            back.line = shapely.ops.substring(back.line, 3.0, back.line.length)


def set_priorities(lanes: list[Lane], links: list[Link]) -> None:
    """Who goes first: the roundabout, the larger road, the right, and then whoever does not turn left."""
    by_node: dict[int, list[int]] = defaultdict(list)
    for index, link in enumerate(links):
        link.first, link.crossing = [], []
        by_node[link.node].append(index)
    for group in by_node.values():
        bands = {i: links[i].line.buffer(BODY, cap_style="flat") for i in group}
        for i in group:
            for j in group:
                if links[i].source == links[j].source or not bands[i].intersects(bands[j]):
                    continue
                waits = _goes_first(lanes, links[j], links[i]) and not _goes_first(lanes, links[i], links[j])
                (links[i].first if waits else links[i].crossing).append(j)


def _goes_first(lanes: list[Lane], a: Link, b: Link) -> bool:
    """Whether a goes before b."""
    lane_a, lane_b = lanes[a.source], lanes[b.source]
    ring_a, ring_b = lane_a.flags & ROUNDABOUT, lane_b.flags & ROUNDABOUT
    if ring_a != ring_b:
        return bool(ring_a)
    if lane_a.rank != lane_b.rank:
        return lane_a.rank > lane_b.rank
    da, db = _ends(lane_a.line)[3], _ends(lane_b.line)[3]
    from_right = float(da @ _right(db))
    if from_right < -0.5:
        return True
    return da @ db < -0.5 and b.is_left and not a.is_left


def prune(lanes: list[Lane], links: list[Link]) -> tuple[list[Lane], list[Link]]:
    """Removes lanes that lead nowhere and loose networks."""
    changed = True
    while changed:
        onward = {link.source for link in links if link.alive}
        changed = False
        for index, lane in enumerate(lanes):
            if lane.alive and index not in onward and not lane.flags & EXIT:
                lane.alive = False
                changed = True
        for link in links:
            link.alive = link.alive and lanes[link.source].alive and lanes[link.target].alive
    parent = list(range(len(lanes)))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for link in links:
        if link.alive:
            parent[find(link.source)] = find(link.target)
    lengths: dict[int, float] = defaultdict(float)
    for index, lane in enumerate(lanes):
        lengths[find(index)] += lane.line.length if lane.alive else 0.0
    for index, lane in enumerate(lanes):
        lane.alive = lane.alive and lengths[find(index)] >= MIN_COMPONENT
    number = {index: n for n, index in enumerate(i for i, lane in enumerate(lanes) if lane.alive)}
    kept = [link for link in links if link.alive and link.source in number and link.target in number]
    for link in kept:
        link.source, link.target = number[link.source], number[link.target]
    return [lane for lane in lanes if lane.alive], kept


# --- Traffic lights ---------------------------------------------------------------------------

@dataclass
class Head:
    """One light: where a lane stops, and the pole on the right hand side of the road."""

    lane: int
    stop: float
    phase: int
    pole: np.ndarray
    yaw: float
    has_prop: bool


@dataclass
class Signal:
    at: np.ndarray
    phases: list[int]
    heads: list[Head]


def _pose(line: LineString, distance: float) -> tuple[np.ndarray, np.ndarray]:
    """Position and direction at a distance along a line."""
    a, b = (np.asarray(line.interpolate(float(np.clip(distance + step, 0.0, line.length))).coords[0])
            for step in (-0.5, 0.5))
    return np.asarray(line.interpolate(distance).coords[0]), _unit(b - a)


def find_stops(nodes: list, road_list: list[roads.Road], lanes: list[Lane]) -> dict[int, tuple[float, roads.Road]]:
    """Per lane with a traffic light: the distance of the stop line from its start, and the road of the light."""
    tagged = {node.id: node for node in nodes if node.tags.get("highway") == "traffic_signals"}
    ways: dict[int, tuple[roads.Road, np.ndarray]] = {}
    for road in road_list:
        coords = np.asarray(road.line.coords)
        for index, ref in enumerate(road.refs):
            if ref in tagged and ref not in ways:
                ways[ref] = road, _unit(coords[min(index + 1, len(coords) - 1)] - coords[max(index - 1, 0)])
    stops = {}
    for index, lane in enumerate(lanes):
        if lane.flags & ROUNDABOUT:
            continue
        for ref in lane.refs[1:]:
            if ref not in ways:
                continue
            road, forward = ways[ref]
            distance = min(lane.line.project(tagged[ref].shape), lane.line.length - 0.3)
            tag = tagged[ref].tags.get("traffic_signals:direction", tagged[ref].tags.get("direction", ""))
            along = float(_pose(lane.line, distance)[1] @ forward)
            if distance < 2.0 or (tag == "forward" and along < 0) or (tag == "backward" and along > 0):
                continue
            # With two lights on one lane the one at the junction counts.
            if index not in stops or distance > stops[index][0]:
                stops[index] = distance, road
    return stops


def build_signals(nodes: list, road_list: list[roads.Road], lanes: list[Lane], light_props: list) -> list[Signal]:
    stops = find_stops(nodes, road_list, lanes)
    order = sorted(stops)
    # A light close before the end of its lane guards that junction, another one guards the place where it stands.
    guarded = {}
    for index in order:
        line = lanes[index].line
        at_junction = line.length - stops[index][0] <= SIGNAL_REACH
        guarded[index] = np.asarray(line.coords[-1]) if at_junction else _pose(line, stops[index][0])[0], at_junction
    parent = {index: index for index in order}

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for a in order:
        for b in order:
            if a < b and np.linalg.norm(guarded[a][0] - guarded[b][0]) < SIGNAL_CLUSTER:
                parent[find(a)] = find(b)
    groups: dict[int, list[int]] = defaultdict(list)
    for index in order:
        groups[find(index)].append(index)

    free_props = list(light_props)
    signals = []
    for members in groups.values():
        directions = {index: _pose(lanes[index].line, stops[index][0])[1] for index in members}
        ranks = {index: RANKS.get(KINDS[lanes[index].kind], 0) for index in members}
        axes: list[np.ndarray] = []
        phase_of = {}
        # The largest road sets the first direction.
        for index in sorted(members, key=lambda i: (-ranks[i], i)):
            phase = next((p for p, axis in enumerate(axes) if abs(float(axis @ directions[index])) > SAME_AXIS), None)
            if phase is None:
                phase = len(axes)
                axes.append(directions[index])
            phase_of[index] = phase
        best = max(ranks.values())
        phases = [MAIN if any(ranks[i] == best for i in members if phase_of[i] == p) else SIDE
                  for p in range(len(axes))]
        if not any(guarded[index][1] for index in members) or len(phases) == 1:
            # Nobody drives across, so the cars wait for people now and then.
            phases.append(WALK)
        heads = []
        for index in members:
            distance, road = stops[index]
            at, direction = _pose(lanes[index].line, distance)
            yaw = math.atan2(direction[0], direction[1])
            prop = _find_prop(free_props, at, yaw)
            if prop is not None:
                free_props.remove(prop)
                pole = np.array([prop[0], prop[1]])
            else:
                pole = at + _right(direction) * (road.width / 2 - _offset(road) + 0.6)
            heads.append(Head(index, distance, phase_of[index], pole, yaw, prop is not None))
        middle = np.mean([guarded[index][0] for index in members], axis=0)
        signals.append(Signal(middle, phases, heads))
    return sorted(signals, key=lambda signal: (signal.at[0], signal.at[1]))


def _find_prop(light_props: list, at: np.ndarray, yaw: float):
    """The nearest traffic light of the world on the right hand side that faces the same way."""
    best, nearest = None, POLE_REACH
    heading = np.array([math.sin(yaw), math.cos(yaw)])
    for prop in light_props:
        offset = np.array([prop[0], prop[1]]) - at
        distance = float(np.linalg.norm(offset))
        turn = abs((prop[2] - yaw + math.pi) % math.tau - math.pi)
        if distance < nearest and turn < 0.9 and float(offset @ _right(heading)) > 0.5:
            best, nearest = prop, distance
    return best


# --- Parking ----------------------------------------------------------------------------------

def _frame(area: Polygon) -> tuple[np.ndarray, np.ndarray, float, float]:
    """Middle, long direction, length and depth of the smallest rectangle around an area."""
    corners = np.asarray(area.minimum_rotated_rectangle.exterior.coords)[:4]
    a, b = corners[1] - corners[0], corners[2] - corners[1]
    if np.linalg.norm(a) < np.linalg.norm(b):
        a, b = b, a
    return corners.mean(axis=0), _unit(a), float(np.linalg.norm(a)), float(np.linalg.norm(b))


def _row(middle: np.ndarray, along: np.ndarray, length: float, depth: float, kind: str | None) -> list[tuple]:
    """Spots in one strip beside a street."""
    is_parallel = depth < 3.6 if kind not in {"parallel", "perpendicular"} else kind == "parallel" and depth < 5.0
    step = PARALLEL_STEP if is_parallel else PERPENDICULAR_STEP
    heading = along if is_parallel else _right(along)
    count = int((length + 0.5) // step)
    if count == 0 and length > (CAR_LENGTH if is_parallel else 2.1):
        count = 1
    return [(middle + along * (i - (count - 1) / 2) * step, heading) for i in range(count)]


def parking_candidates(areas, aisles: shapely.STRtree) -> list[tuple[np.ndarray, np.ndarray]]:
    result = []
    for area in areas:
        if area.tags.get("amenity") not in {"parking", "parking_space"} or area.tags.get("parking") in {
                "underground", "multi-storey", "rooftop", "carports"}:
            continue
        for polygon in polygons(area.shape):
            middle, along, length, depth = _frame(polygon)
            if 1.6 < depth < 7.5:
                # Long strips can bend with the street, so follow them in parts.
                if polygon.area > 0.8 * length * depth or length < 12.0:
                    result += _row(middle, along, length, depth, area.tags.get("orientation"))
                    continue
                for part in np.arange(-length / 2, length / 2, 12.0):
                    corner = middle + along * part
                    across = _right(along) * depth
                    box = Polygon([corner - across, corner + along * 12.0 - across, corner + along * 12.0 + across,
                                   corner + across])
                    for piece in polygons(polygon.intersection(box)):
                        result += _row(*_frame(piece), area.tags.get("orientation"))
            elif depth >= 7.5:
                for line in aisles.geometries[aisles.query(polygon, predicate="intersects")]:
                    result += _beside_aisle(line)
    return result


def _beside_aisle(line: LineString) -> list[tuple]:
    result = []
    for at in np.arange(PERPENDICULAR_STEP, line.length - PERPENDICULAR_STEP / 2, PERPENDICULAR_STEP):
        a, b = (np.asarray(line.interpolate(at + step).coords[0]) for step in (-0.5, 0.5))
        side = _right(_unit(b - a))
        result += [((a + b) / 2 + side * 5.1, side), ((a + b) / 2 - side * 5.1, -side)]
    return result


def street_candidates(road_list: list[roads.Road], urban, parking: shapely.STRtree) -> list[tuple]:
    """Cars half on the pavement, in residential streets without parking of their own. They change sides along the way."""
    result = []
    shapely.prepare(urban)
    for road in road_list:
        if road.kind != "residential" or any("no" in road.tags.get(f"parking:{side}", "") for side in ("both", "left", "right")):
            continue
        for index, at in enumerate(np.arange(STREET_STEP / 2, road.line.length - STREET_STEP / 2, STREET_STEP)):
            side = 1 if (index // 2 + road.id) % 2 == 0 else -1
            for step in (-PARALLEL_STEP / 2, PARALLEL_STEP / 2):
                a, b = (np.asarray(road.line.interpolate(at + step + d).coords[0]) for d in (-1.0, 1.0))
                heading = _unit(b - a) * side
                spot = (a + b) / 2 + _right(heading) * (road.width / 2 + CAR_WIDTH / 2 - 0.2)
                point = Point(spot)
                if urban.contains(point) and not len(parking.query(point, predicate="dwithin", distance=14.0)):
                    result.append((spot, heading))
    return result


def _outline(at: np.ndarray, heading: np.ndarray) -> Polygon:
    along, across = heading * CAR_LENGTH / 2, _right(heading) * CAR_WIDTH / 2
    return Polygon([at + along + across, at + along - across, at - along - across, at - along + across])


def place_spots(candidates, street, inside: shapely.STRtree, obstacles: shapely.STRtree, pavement,
                seed: int = 3828) -> list[int]:
    """Keeps the spots that are clear of everything else. The candidates must lie on parking ground as well."""
    random = np.random.default_rng(seed)
    cells: dict[tuple[int, int], list[Polygon]] = defaultdict(list)
    spots: list[int] = []
    shapely.prepare(pavement)
    for index, (at, heading) in enumerate([*candidates, *street]):
        outline = _outline(at, heading)
        if len(obstacles.query(outline, predicate="intersects")):
            continue
        if index < len(candidates):
            ground = union([inside.geometries[i].intersection(outline)
                            for i in inside.query(outline, predicate="intersects")])
            if ground.area < 0.8 * outline.area:
                continue
        cell = int(at[0] // 10), int(at[1] // 10)
        near = [o for x in range(cell[0] - 1, cell[0] + 2) for z in range(cell[1] - 1, cell[1] + 2) for o in cells[x, z]]
        if any(outline.intersects(other) for other in near):
            continue
        cells[cell].append(outline)
        if index < len(candidates) and random.random() < 0.4:
            heading = -heading
        yaw = math.atan2(-heading[0], -heading[1])
        spots += [round(at[0] * 100), round(at[1] * 100), round(yaw * 1000),
                  int(pavement.contains(Point(at)))]
    return spots


def named_positions() -> list[tuple[float, float, float]]:
    """Positions of missions, people and places that cars must stay away from, with the distance."""
    found = []

    def collect(value) -> None:
        if isinstance(value, dict):
            for key, item in value.items():
                if key not in {"look", "color"}:
                    collect(item)
        elif isinstance(value, list):
            if len(value) in (2, 3) and all(isinstance(v, (int, float)) for v in value):
                found.append((float(value[0]), float(value[1]), POINT_MARGIN))
            else:
                for item in value:
                    collect(item)

    for pattern in MISSION_FILES:
        for file in sorted(GAME.glob(pattern)):
            collect(json.loads(file.read_text(encoding="utf8")))
    for name, at in json.loads(POINTS.read_text(encoding="utf8")).items():
        found.append((at[0], at[1], PUMP_MARGIN if name == "peut_pump" else POINT_MARGIN))
    return found


# --- Everything together ----------------------------------------------------------------------

def _tree_query(shapes: list):
    tree = shapely.STRtree(shapes)
    return lambda shape: len(tree.query(shape, predicate="intersects")) > 0


def build() -> dict:
    data = osm.load()
    all_roads = roads.build_roads(data)
    walls = list(buildings.Buildings().footprints)
    water = polygons(landcover.Water(data, all_roads).shape)
    give_way = {n.id for n in data.nodes if n.tags.get("highway") == "give_way"}

    solid = shapely.STRtree([*walls, *water])

    def is_blocked(line: LineString) -> bool:
        return len(solid.query(line, predicate="dwithin", distance=BODY)) > 0

    pieces = split_roads([road for road in all_roads if is_open(road)])
    lanes = build_lanes(pieces, give_way)
    for lane in lanes:
        lane.alive = not is_blocked(lane.line)
    lanes = [lane for lane in lanes if lane.alive]
    shorten_dead_ends(lanes, is_blocked)
    lanes, links = prune(lanes, build_links(lanes, is_blocked))
    set_priorities(lanes, links)

    urban = landcover.urban_area(data)
    street_area = union([roads.footprint(r) for r in all_roads if r.is_car or r.kind == "cycleway"])
    blocked = shapely.GeometryCollection([*polygons(street_area), *walls, *water])
    junctions = roads.find_junctions(all_roads)
    posts = [Point(s["x"], s["z"]).buffer(0.35) for s in roads.build_name_signs(all_roads, junctions, blocked)]
    light_props = []
    for chunk in props.build_props(data, all_roads, blocked, urban).values():
        for name, items in chunk.items():
            posts += [Point(item[0], item[2]).buffer(PROP_MARGINS.get(name, 0.5)) for item in items]
            if name == "traffic_light":
                light_props += [(item[0], item[2], item[3]) for item in items]
    signals = build_signals(data.nodes, [road for road in all_roads if is_open(road)], lanes, light_props)
    crossings = [Point(j.at).buffer(JUNCTION_MARGIN) for j in junctions.values()
                 if len([r for _, r in j.arms if r.is_car and r.kind != "service"]) >= 3]
    barriers = [w.shape.buffer(0.3) for w in data.lines if w.tags.get("barrier") in landcover.BARRIERS]
    obstacles = shapely.STRtree([
        *[w.buffer(0.4) for w in walls], *water, *posts, *crossings, *barriers,
        *[Point(x, z).buffer(distance) for x, z, distance in named_positions()],
        *[shape.line.buffer(BODY + 0.1) for shape in [*lanes, *links]],
        *[r.line.buffer(max(r.width / 2 - 0.5, 0.5)) for r in all_roads if r.is_car or r.kind == "cycleway"]])
    aisles = shapely.STRtree([r.line for r in all_roads if r.tags.get("service") == "parking_aisle"])
    inside = shapely.STRtree([p for a in data.areas if a.tags.get("amenity") in {"parking", "parking_space"}
                              for p in polygons(a.shape)])
    spots = place_spots(parking_candidates(data.areas, aisles), street_candidates(all_roads, urban, inside), inside,
                        obstacles, roads.build_sidewalks(all_roads, urban))
    return {"lanes": lanes, "links": links, "spots": spots, "signals": signals}


def _packed(line: LineString) -> list[int]:
    coords = np.rint(np.asarray(line.coords) * 100).astype(int)
    steps = np.diff(coords, axis=0)
    steps = steps[np.any(steps != 0, axis=1)]
    return [int(v) for v in np.vstack([coords[:1], steps]).ravel()]


def to_json(data: dict) -> dict:
    onward: dict[int, list[int]] = defaultdict(list)
    for index, link in enumerate(data["links"]):
        onward[link.source].append(index)
    return {
        "lanes": [[lane.kind, lane.speed, lane.flags, onward[i], *_packed(lane.line)] for i, lane in enumerate(data["lanes"])],
        "links": [[link.source, link.target, link.first, link.crossing, *_packed(link.line)] for link in data["links"]],
        "spots": data["spots"],
        "signals": [[round(signal.at[0] * 100), round(signal.at[1] * 100), signal.phases, [
            value for head in signal.heads for value in (
                head.lane, round(head.stop * 100), head.phase, round(head.pole[0] * 100), round(head.pole[1] * 100),
                round(head.yaw * 1000), int(head.has_prop))]] for signal in data.get("signals", [])],
    }


def unpack(values: list[int]) -> np.ndarray:
    """Positions in meters of a lane or link in the file."""
    return np.cumsum(np.asarray(values).reshape(-1, 2), axis=0) / 100


def main() -> None:
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT
    data = build()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(to_json(data), separators=(",", ":")), encoding="utf8", newline="\n")
    length = sum(lane.line.length for lane in data["lanes"]) / 1000
    print(f"{len(data['lanes'])} lanes of {length:.0f} km, {len(data['links'])} links, "
          f"{len(data['spots']) // 4} parking spots, {len(data['signals'])} signals with "
          f"{sum(len(signal.heads) for signal in data['signals'])} lights, {target.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
