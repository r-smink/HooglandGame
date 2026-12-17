"""Generates the walking network of the residents: pavements, footpaths and crossings.

python -m mapgen.walkways [output file]

The network is a graph. Every link is a straight piece that is free of buildings, water, hedges and fences.
Links over a car road are crossings. Every point has an activity from 0 (fields) to 9 (shops).
"""

from __future__ import annotations

import json
import math
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Point
from shapely.ops import substring

from . import addresses, buildings, landcover, osm, props, roads
from .config import ROOT
from .geometry import polygons, union

OUTPUT = ROOT.parents[1] / "game" / "street" / "data" / "walkways.json"

# Distance from the edge of the road to the middle of the walking line.
PAVEMENT_OFFSET = 1.05
# In a living street people walk on the edge of the street itself.
LIVING_STREET_OFFSET = -0.1
# Free space next to a line, in meters.
WALL_SPACE, WATER_SPACE, BARRIER_SPACE = 0.5, 0.5, 0.4
PROP_SPACE = {"street_lamp": 0.6, "traffic_light": 0.6, "bollard": 0.55, "bin": 0.75, "post_box": 0.85, "bench": 1.2,
              "bus_stop": 1.6, "tree_a": 0.8, "tree_b": 0.8, "tree_c": 1.0, "shrub": 0.9}
# A dead end may be joined to another line: anywhere this close, or further away when it lies ahead.
JOIN_NEAR, JOIN_AHEAD, JOIN_ANGLE = 2.5, 13.0, 0.7
# Roads that people cross at every corner. Larger roads only have the crossings in OSM.
CORNER_TYPES = {"residential", "unclassified", "living_street", "service", "tertiary"}
MIN_STUB, MIN_GROUP = 4.0, 80.0
MAX_LINK = 24.0
MAX_CROSSING = 22.0
MAP_MARGIN = 25.0
HOME_REACH, SHOP_REACH = 45.0, 90.0
SHOP_AMENITIES = {"restaurant", "cafe", "fast_food", "pub", "bar", "pharmacy", "library", "place_of_worship",
                  "marketplace", "community_centre", "bank", "ice_cream"}
ACTIVE_AMENITIES = {"school", "kindergarten", "childcare"}


class Map:
    """Everything that decides where people can walk."""

    def __init__(self) -> None:
        self.data = data = osm.load()
        self.roads = road_list = roads.build_roads(data)
        self.urban = landcover.urban_area(data)
        self.walls = buildings.Buildings().footprints
        water_shape = landcover.Water(data, road_list).shape
        bridges = union([roads.footprint(r) for r in road_list if r.is_bridge])
        self.water = polygons(water_shape.difference(bridges))
        self.barriers = [shape for strips in landcover.Barriers(data, road_list)._strips for shape in strips.shapes]
        self.cars = [roads.footprint(r) for r in road_list if r.is_car]
        self.main = shapely.STRtree([roads.footprint(r) for r in road_list if r.kind in roads.MAIN_TYPES])
        cycles = [roads.footprint(r) for r in road_list if r.kind == "cycleway"]
        self.car_tree = shapely.STRtree(self.cars)
        self.street_tree = shapely.STRtree([*self.cars, *cycles])
        self.solid = shapely.STRtree([
            *(w.buffer(WALL_SPACE, quad_segs=2) for w in self.walls),
            *(w.buffer(WATER_SPACE, quad_segs=2) for w in self.water),
            *(b.buffer(BARRIER_SPACE, quad_segs=2) for b in self.barriers)])
        street_area = union([roads.footprint(r) for r in road_list if r.is_car or r.kind == "cycleway"])
        blocked = shapely.GeometryCollection([*polygons(street_area), *self.walls, *polygons(water_shape)])
        self.props = [(x, z, PROP_SPACE[name]) for chunk in props.build_props(data, road_list, blocked, self.urban).values()
                      for name, items in chunk.items() if name in PROP_SPACE for x, _, z, _, _ in items]

    def is_free(self, line) -> bool:
        return len(self.solid.query(line, predicate="intersects")) == 0


def _cut(line, tree: shapely.STRtree):
    """The parts of a line outside the shapes of a tree."""
    for index in tree.query(line, predicate="intersects"):
        line = shapely.difference(line, tree.geometries[index])
    return line


def _lines(shape) -> list[LineString]:
    return [g for g in shapely.get_parts(shape) if g.geom_type == "LineString" and g.length > 0.05]


def _side_line(line: LineString, distance: float) -> list[LineString]:
    """Line next to a road. Short pieces, because a long offset line loses parts where the road bends back."""
    cuts = np.linspace(0, line.length, int(line.length // 40.0) + 2)
    result = []
    for start, end in zip(cuts, cuts[1:]):
        result += _lines(substring(line, start, end).offset_curve(distance, quad_segs=3))
    return result


# --- Where people walk ----------------------------------------------------------------------

def find_pavements(area: Map) -> list[LineString]:
    """The middle of every pavement of roads.build_sidewalks, and the edges of living streets."""
    foot = shapely.STRtree([r.line for r in area.roads if r.kind in {"footway", "pedestrian"}])
    result = []
    shapely.prepare(area.urban)
    for road in area.roads:
        if not area.urban.intersects(road.line) or road.is_roundabout:
            continue
        if road.kind == "living_street":
            for side in (-1, 1):
                result += _side_line(road.line, side * (road.width / 2 + LIVING_STREET_OFFSET))
            continue
        tag = road.tags.get("sidewalk", road.tags.get("sidewalk:both", ""))
        if road.kind not in roads.SIDEWALK_TYPES or tag in {"no", "none", "separate"}:
            continue
        for side, name in ((1, "right"), (-1, "left")):
            own = road.tags.get(f"sidewalk:{name}")
            if own in {"no", "separate"} or (tag and tag not in {"both", "yes", name}):
                continue
            if not tag and own is None:
                zone = roads._side_strip(road.line, side * (road.width / 2 + 8.0), 2)
                near = foot.geometries[foot.query(zone, predicate="intersects")]
                if len(near) and shapely.length(shapely.intersection(near, zone)).sum() > 0.4 * road.line.length:
                    continue
            for line in _side_line(road.line, side * (road.width / 2 + PAVEMENT_OFFSET)):
                result += _lines(_cut(line, area.street_tree))
    return [part for line in result for part in _lines(shapely.intersection(line, area.urban))]


def find_footpaths(area: Map) -> list[LineString]:
    result = []
    for road in area.roads:
        closed = road.tags.get("foot") in {"no", "private"} or road.tags.get("access") in {"no", "private"}
        if road.kind in roads.FOOT_TYPES and not closed and not road.tags.get("layer", "0").startswith("-"):
            result.append(road.line)
    return result


def find_crossings(area: Map, lines: list[LineString]) -> list[LineString]:
    """Short lines over a road, between two pavements: at street corners and at the crossings in OSM."""
    tree = shapely.STRtree(lines)
    by_ref = {ref: (road, index) for road in area.roads if road.is_car for index, ref in enumerate(road.refs)}
    spots = []
    for junction in roads.find_junctions(area.roads).values():
        for ahead, road in junction.arms:
            if road.kind not in CORNER_TYPES or road.is_roundabout:
                continue
            others = [r.width for d, r in junction.arms if r.is_car and abs(float(d @ ahead)) < 0.85]
            if others:
                spots.append((junction.at + ahead * (max(others) / 2 + PAVEMENT_OFFSET + 0.3), ahead, road))
    for node in area.data.nodes:
        if node.tags.get("highway") == "crossing" and node.id in by_ref:
            road, index = by_ref[node.id]
            coords = np.asarray(road.line.coords)
            ahead = coords[min(index + 1, len(coords) - 1)] - coords[max(index - 1, 0)]
            spots.append((coords[index], ahead / max(np.linalg.norm(ahead), 1e-6), road))
    result = []
    for at, ahead, road in spots:
        side = np.array([-ahead[1], ahead[0]]) * (road.width / 2 + PAVEMENT_OFFSET)
        if all(len(tree.query(Point(at + side * s), predicate="dwithin", distance=0.8)) for s in (-1, 1)):
            result.append(LineString([at - side * 1.3, at + side * 1.3]))
    return result


# --- Graph ----------------------------------------------------------------------------------

class Graph:
    """Points with links. Points closer together than SNAP are one."""

    SNAP = 0.3

    def __init__(self) -> None:
        self.points: list[tuple[float, float]] = []
        self.links: dict[int, set[int]] = defaultdict(set)
        self.cells: dict[tuple[int, int], list[int]] = defaultdict(list)

    def point(self, at) -> int:
        x, z = float(at[0]), float(at[1])
        cx, cz = math.floor(x), math.floor(z)
        for i in range(cx - 1, cx + 2):
            for j in range(cz - 1, cz + 2):
                for index in self.cells.get((i, j), ()):
                    if math.dist(self.points[index], (x, z)) < self.SNAP:
                        return index
        self.points.append((x, z))
        self.cells[cx, cz].append(len(self.points) - 1)
        return len(self.points) - 1

    def link(self, a: int, b: int) -> None:
        if a != b:
            self.links[a].add(b)
            self.links[b].add(a)

    def unlink(self, a: int, b: int) -> None:
        self.links[a].discard(b)
        self.links[b].discard(a)

    def add_line(self, line: LineString) -> None:
        indices = [self.point(c) for c in line.coords]
        for a, b in zip(indices, indices[1:]):
            self.link(a, b)

    def length(self, a: int, b: int) -> float:
        return math.dist(self.points[a], self.points[b])

    def segment(self, a: int, b: int) -> LineString:
        return LineString([self.points[a], self.points[b]])

    def pairs(self) -> list[tuple[int, int]]:
        return [(a, b) for a, others in self.links.items() for b in others if a < b]

    def chain(self, start: int) -> tuple[list[int], float]:
        """The points from a dead end to the first junction or other end."""
        path, length, before, at = [start], 0.0, -1, start
        while True:
            ahead = [n for n in self.links[at] if n != before]
            if len(ahead) != 1 or (at != start and len(self.links[at]) != 2):
                return path, length
            length += self.length(at, ahead[0])
            before, at = at, ahead[0]
            path.append(at)

    def groups(self) -> list[list[int]]:
        seen: set[int] = set()
        result = []
        for start in list(self.links):
            if start in seen or not self.links[start]:
                continue
            group, todo = [], [start]
            seen.add(start)
            while todo:
                at = todo.pop()
                group.append(at)
                for other in self.links[at] - seen:
                    seen.add(other)
                    todo.append(other)
            result.append(group)
        return result


def join_ends(graph: Graph, area: Map) -> int:
    """Connects dead ends with a line nearby: around corners and over side streets, never over a main road."""
    pairs = graph.pairs()
    tree = shapely.STRtree([graph.segment(a, b) for a, b in pairs])
    ends = [i for i, others in graph.links.items() if len(others) == 1]
    splits: dict[tuple[int, int], list[int]] = defaultdict(list)
    joins = []
    for end in ends:
        path, _ = graph.chain(end)
        own = set(path[:-1])
        at = np.array(graph.points[end])
        back = np.array(graph.points[path[min(2, len(path) - 1)]])
        ahead = (at - back) / max(np.linalg.norm(at - back), 1e-6)
        options = []
        for index in tree.query(Point(at), predicate="dwithin", distance=JOIN_AHEAD):
            a, b = pairs[index]
            if a in own or b in own:
                continue
            segment = tree.geometries[index]
            spots = [segment.interpolate(segment.project(Point(at)))]
            hit = shapely.intersection(segment, LineString([at, at + ahead * JOIN_AHEAD]))
            if hit.geom_type == "Point" and not hit.is_empty:
                spots.append(hit)
            for spot in spots:
                way = np.array([spot.x, spot.y]) - at
                distance = float(np.linalg.norm(way))
                angle = math.acos(min(max(float(way @ ahead) / max(distance, 1e-6), -1.0), 1.0))
                if distance < JOIN_NEAR or (distance < JOIN_AHEAD and angle < JOIN_ANGLE):
                    options.append((distance * (1.0 + angle), spot.x, spot.y, a, b))
        for _, x, z, a, b in sorted(options)[:12]:
            line = LineString([at, (x, z)])
            if line.length > 0.02 and (not area.is_free(line) or len(area.main.query(line, predicate="intersects"))):
                continue
            target = graph.point((x, z))
            if target not in (a, b):
                splits[a, b].append(target)
            joins.append((end, target))
            break
    for (a, b), middle in splits.items():
        graph.unlink(a, b)
        order = sorted(set(middle), key=lambda i: graph.length(a, i))
        for first, second in zip([a, *order], [*order, b]):
            graph.link(first, second)
    for end, target in joins:
        graph.link(end, target)
    return len(joins)


def remove_stubs(graph: Graph) -> None:
    while True:
        stubs = []
        for end in [i for i, others in graph.links.items() if len(others) == 1]:
            path, length = graph.chain(end)
            if length < MIN_STUB and len(graph.links[path[-1]]) > 1:
                stubs.append(path)
        if not stubs:
            break
        for path in stubs:
            for a, b in zip(path, path[1:]):
                graph.unlink(a, b)
    for group in graph.groups():
        if sum(graph.length(a, b) for a in group for b in graph.links[a]) / 2 < MIN_GROUP:
            for a in group:
                for b in list(graph.links[a]):
                    graph.unlink(a, b)


def pass_props(graph: Graph, area: Map) -> None:
    """Leads links around lamps, trees and benches when there is room."""
    tree = shapely.STRtree([Point(x, z) for x, z, _ in area.props])
    for a, b in graph.pairs():
        line = graph.segment(a, b)
        near = []
        for index in tree.query(line, predicate="dwithin", distance=1.6):
            x, z, space = area.props[index]
            along = line.project(Point(x, z))
            if line.distance(Point(x, z)) < space and 0.3 < along < line.length - 0.3:
                near.append((along, x, z, space))
        if not near:
            continue
        start, end = np.array(graph.points[a]), np.array(graph.points[b])
        ahead = (end - start) / np.linalg.norm(end - start)
        side = np.array([-ahead[1], ahead[0]])
        path = [a]
        for along, x, z, space in sorted(near):
            prop = np.array([x, z])
            own = 1.0 if (start - prop) @ side >= 0 else -1.0
            for direction in (own, -own):
                spot = prop + side * direction * (space + 0.05)
                before = np.array(graph.points[path[-1]])
                if (spot - before) @ ahead > 0.3 and area.is_free(LineString([before, spot])) and area.is_free(
                        LineString([spot, end])):
                    path.append(graph.point(spot))
                    break
        if len(path) > 1:
            graph.unlink(a, b)
            for first, second in zip(path, [*path[1:], b]):
                graph.link(first, second)


def split_links(graph: Graph, area: Map) -> list[tuple[int, int]]:
    """Cuts links at the edge of car roads and to a handy length. Returns the links over a road."""
    for a, b in graph.pairs():
        line = graph.segment(a, b)
        cuts = {0.0, line.length}
        for index in area.car_tree.query(line, predicate="intersects"):
            edge = shapely.intersection(line, area.car_tree.geometries[index].exterior)
            cuts |= {line.project(p) for p in shapely.get_parts(edge) if p.geom_type == "Point"}
        marks = sorted(cuts)
        every = [m for start, end in zip(marks, marks[1:])
                 for m in np.linspace(start, end, math.ceil((end - start) / MAX_LINK) + 1)[:-1]]
        middle = [graph.point(line.interpolate(m).coords[0]) for m in every[1:]]
        if middle:
            graph.unlink(a, b)
            for first, second in zip([a, *middle], [*middle, b]):
                graph.link(first, second)
    crossings = []
    for a, b in graph.pairs():
        inside = graph.segment(a, b).interpolate(0.5, normalized=True)
        if len(area.car_tree.query(inside, predicate="within")):
            crossings.append((a, b))
    return crossings


def remove_long_crossings(graph: Graph, crossings: list[tuple[int, int]], allowed) -> list[tuple[int, int]]:
    """Paths that run along a car road instead of over it are no place to walk."""
    joined = defaultdict(set)
    for a, b in crossings:
        joined[a].add(b)
        joined[b].add(a)
    keep, seen = [], set()
    for start in joined:
        if start in seen:
            continue
        group, todo = [], [start]
        seen.add(start)
        while todo:
            at = todo.pop()
            for other in joined[at]:
                if at < other:
                    group.append((at, other))
                if other not in seen:
                    seen.add(other)
                    todo.append(other)
        ends = [graph.points[i] for link in group for i in link]
        size = max(math.dist(p, q) for p in ends for q in ends)
        if size <= MAX_CROSSING or allowed(group):
            keep += group
        else:
            for a, b in group:
                graph.unlink(a, b)
    return keep


# --- How busy it is -------------------------------------------------------------------------

def find_activity(points: np.ndarray, area: Map) -> np.ndarray:
    """0 in the fields, about 3 to 5 between houses, up to 9 near shops."""
    homes = shapely.STRtree([w.centroid for w in area.walls if w.area > 35])
    spots = shapely.points(points)
    count = np.bincount(homes.query(spots, predicate="dwithin", distance=HOME_REACH)[0], minlength=len(points))
    shops, active = [], []
    for feature in [*area.data.nodes, *area.data.areas]:
        if "shop" in feature.tags or feature.tags.get("amenity") in SHOP_AMENITIES:
            shops.append(feature.shape.centroid)
        elif feature.tags.get("amenity") in ACTIVE_AMENITIES:
            active.append(feature.shape.centroid)
        elif feature.tags.get("landuse") == "retail":
            shops += [feature.shape.centroid] * 3
    result = np.minimum(np.ceil(count / 6.0), 5.0)

    def near(shapes: list) -> np.ndarray:
        if not shapes:
            return np.zeros(len(points))
        hits = shapely.STRtree(shapes).query(spots, predicate="dwithin", distance=SHOP_REACH)[0]
        return np.bincount(hits, minlength=len(points))

    result += np.minimum(near(shops), 4.0) + np.minimum(near(active), 1.0)
    return np.minimum(result, 9.0).astype(int)


# --- Output ---------------------------------------------------------------------------------

def build(area: Map | None = None) -> dict:
    area = area or Map()
    lines = [*find_pavements(area), *find_footpaths(area)]
    lines += find_crossings(area, lines)
    lines = [part for line in lines for part in _lines(_cut(line, area.solid))]
    x0, z0, x1, z1 = addresses.AREA
    edge = shapely.box(x0 + MAP_MARGIN, z0 + MAP_MARGIN, x1 - MAP_MARGIN, z1 - MAP_MARGIN)
    lines = [part for line in lines for part in _lines(shapely.intersection(line, edge))]
    graph = Graph()
    for line in _lines(shapely.line_merge(shapely.union_all(lines))):
        graph.add_line(line.simplify(0.12))
    for _ in range(3):
        if join_ends(graph, area) == 0:
            break
        remove_stubs(graph)
    remove_stubs(graph)
    pass_props(graph, area)
    crossings = split_links(graph, area)
    living = shapely.STRtree([r.line.buffer(r.width / 2 + 0.3) for r in area.roads if r.kind == "living_street"])

    def is_living_street(group: list[tuple[int, int]]) -> bool:
        middles = [graph.segment(a, b).interpolate(0.5, normalized=True) for a, b in group]
        return all(len(living.query(p, predicate="within")) for p in middles)

    remove_long_crossings(graph, crossings, is_living_street)
    # Moving points can push a link against a wall, so the last word is a check of every link.
    for a, b in graph.pairs():
        if not area.is_free(graph.segment(a, b)):
            graph.unlink(a, b)
    remove_stubs(graph)

    used = sorted(i for i, others in graph.links.items() if others)
    number = {old: new for new, old in enumerate(used)}
    points = np.array([graph.points[i] for i in used])
    pairs = sorted((number[a], number[b]) if number[a] < number[b] else (number[b], number[a]) for a, b in graph.pairs())
    middles = shapely.points([(points[a] + points[b]) / 2 for a, b in pairs])
    on_road = set(area.car_tree.query(middles, predicate="within")[0].tolist())
    on_living = set(living.query(middles, predicate="within")[0].tolist())
    return {
        "points": [round(float(v) * 10) for v in points.ravel()],
        "activity": "".join(str(v) for v in find_activity(points, area)),
        "links": [i for pair in pairs for i in pair],
        "crossings": sorted(on_road - on_living),
    }


def main() -> None:
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT
    data = build()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(data, separators=(",", ":")), encoding="utf8", newline="\n")
    points = np.array(data["points"]).reshape(-1, 2) / 10
    links = np.array(data["links"]).reshape(-1, 2)
    length = np.linalg.norm(points[links[:, 0]] - points[links[:, 1]], axis=1).sum()
    print(f"{len(points)} points, {len(links)} links, {length / 1000:.1f} km, {len(data['crossings'])} crossings, "
          f"{target.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
