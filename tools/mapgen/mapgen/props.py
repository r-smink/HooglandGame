"""Places trees, street lamps, traffic lights and other street furniture.

Positions are world coordinates. A prop faces -Z at yaw 0, like everything in the game.
"""

from __future__ import annotations

import math
from collections import defaultdict

import numpy as np
import shapely
from shapely.geometry import Point

from .config import BBOX
from .geometry import polygons
from .osm import Feature, OsmData
from .projection import chunk_of, wgs_to_game

SEED = 3828
SCATTER_CAP = 400
TREES = ("tree_a", "tree_b", "tree_c")
CONIFER = "tree_c"
LAMP_SPACING = 30.0
LAMP_TYPES = {"residential", "living_street", "unclassified", "tertiary", "secondary", "primary"}
# Grid spacing in meters and whether the area grows shrubs or trees.
SCATTER = {
    "forest": (8.0, False), "wood": (8.0, False), "orchard": (6.5, False),
    "scrub": (4.0, True), "shrubbery": (3.0, True),
}
NODE_PROPS = {
    ("amenity", "bench"): "bench", ("amenity", "waste_basket"): "bin", ("amenity", "waste_disposal"): "bin",
    ("barrier", "bollard"): "bollard", ("amenity", "post_box"): "post_box",
    ("highway", "street_lamp"): "street_lamp", ("highway", "bus_stop"): "bus_stop",
    ("power", "tower"): "power_tower",
}
# Free distance in meters between a prop and roads, buildings or water.
CLEARANCE = {"bench": 0.5, "bin": 0.3, "post_box": 0.4, "street_lamp": 0.3, "traffic_light": 0.3,
             "bus_stop": 1.0, "power_tower": 0.0, "shrub": 0.6}
TREE_CLEARANCE = 0.8


class Placer:
    """Collects props and keeps them off blocked ground."""

    def __init__(self, blocked) -> None:
        self.tree = shapely.STRtree(_split(blocked))
        south, west, north, east = BBOX
        x0, z1 = wgs_to_game(south, west)
        x1, z0 = wgs_to_game(north, east)
        self.bounds = (x0, z0, x1, z1)
        self.result: dict[tuple[int, int], dict[str, list[list[float]]]] = defaultdict(lambda: defaultdict(list))

    def is_free(self, points: np.ndarray, clearance: float) -> np.ndarray:
        """Return per point whether it is inside the world and clear of blocked ground."""
        x0, z0, x1, z1 = self.bounds
        free = (points[:, 0] > x0) & (points[:, 0] < x1) & (points[:, 1] > z0) & (points[:, 1] < z1)
        hits = self.tree.query(shapely.points(points), predicate="dwithin", distance=clearance)
        free[np.unique(hits[0])] = False
        return free

    def add(self, name: str, at, yaw: float = 0.0, scale: float = 1.0) -> None:
        x, z = float(at[0]), float(at[1])
        self.result[chunk_of(x, z)][name].append(
            [round(x, 2), 0.0, round(z, 2), round(float(yaw), 3), round(float(scale), 2)])

    def nearest_free(self, at: np.ndarray, away: np.ndarray, clearance: float, reach: float) -> np.ndarray | None:
        """Move from a point in one direction until the ground is free."""
        spots = at + np.arange(0.0, reach, 0.4)[:, None] * away
        free = np.flatnonzero(self.is_free(spots, clearance))
        return spots[free[0]] if len(free) else None


def _split(shape, limit: int = 250) -> list:
    """Cut large polygons into small parts, which makes distance checks fast."""
    done, todo = [], polygons(shape)
    while todo:
        part = todo.pop()
        x0, y0, x1, y1 = part.bounds
        if shapely.get_num_coordinates(part) <= limit or max(x1 - x0, y1 - y0) < 8.0:
            done.append(part)
        elif x1 - x0 > y1 - y0:
            middle = (x0 + x1) / 2
            todo += polygons(shapely.clip_by_rect(part, x0, y0, middle, y1))
            todo += polygons(shapely.clip_by_rect(part, middle, y0, x1, y1))
        else:
            middle = (y0 + y1) / 2
            todo += polygons(shapely.clip_by_rect(part, x0, y0, x1, middle))
            todo += polygons(shapely.clip_by_rect(part, x0, middle, x1, y1))
    return done


def _facing(direction) -> float:
    """Yaw that turns the front (-Z) towards a direction."""
    return math.atan2(-direction[0], -direction[1])


def _tree_kind(tags: dict[str, str], random: np.random.Generator) -> str:
    if tags.get("leaf_type") == "needleleaved":
        return CONIFER
    return TREES[0] if random.random() < 0.6 else TREES[1]


def build_props(osm: OsmData, roads: list, blocked, urban) -> dict:
    """Return {(cx, cz): {prop name: [[x, y, z, yaw, scale], ...]}}."""
    placer = Placer(blocked)
    _add_mapped_trees(placer, osm)
    _add_scatter(placer, osm)
    _add_nodes(placer, osm, roads)
    _add_lamps(placer, roads, urban)
    _add_traffic_lights(placer, osm, roads)
    return {key: dict(props) for key, props in placer.result.items()}


def _add_mapped_trees(placer: Placer, osm: OsmData) -> None:
    random = np.random.default_rng(SEED)
    spots, kinds = [], []
    for node in osm.nodes:
        if node.tags.get("natural") in {"tree", "shrub"}:
            spots.append((node.shape.x, node.shape.y))
            kinds.append("shrub" if node.tags["natural"] == "shrub" else _tree_kind(node.tags, random))
    for way in osm.lines:
        if way.tags.get("natural") == "tree_row":
            kind = _tree_kind(way.tags, random)
            for at in np.arange(0.0, way.shape.length, 8.0):
                point = way.shape.interpolate(at)
                spots.append((point.x, point.y))
                kinds.append(kind)
    if not spots:
        return
    spots = np.asarray(spots)
    # Mapped trees are real, so they only have to stay out of the way itself.
    free = placer.is_free(spots, 0.2)
    for spot, kind, ok in zip(spots, kinds, free):
        yaw, scale = random.uniform(0, math.tau), random.uniform(0.8, 1.2)
        if ok:
            placer.add(kind, spot, yaw, scale)


def _scatter_kind(area: Feature) -> str | None:
    for key in ("landuse", "natural"):
        if area.tags.get(key) in SCATTER:
            return area.tags[key]
    return None


def _add_scatter(placer: Placer, osm: OsmData) -> None:
    by_chunk: dict[tuple[int, int], list[tuple[float, str, np.ndarray, float, float]]] = defaultdict(list)
    for area in osm.areas:
        kind = _scatter_kind(area)
        if kind is None:
            continue
        spacing, is_shrub = SCATTER[kind]
        random = np.random.default_rng([SEED, area.id])
        x0, z0, x1, z1 = area.shape.bounds
        xs, zs = np.meshgrid(np.arange(x0, x1 + spacing, spacing), np.arange(z0, z1 + spacing, spacing))
        points = np.column_stack([xs.ravel(), zs.ravel()])
        if kind != "orchard":
            points = points + random.uniform(-0.45, 0.45, points.shape) * spacing
        shapely.prepare(area.shape)
        points = points[shapely.contains_xy(area.shape, points[:, 0], points[:, 1])]
        if len(points) == 0:
            continue
        points = points[placer.is_free(points, CLEARANCE["shrub"] if is_shrub else TREE_CLEARANCE)]
        needles = {"needleleaved": 1.0, "mixed": 0.4}.get(area.tags.get("leaf_type", ""), 0.1)
        for point in points:
            if is_shrub:
                name = "shrub"
            elif kind == "orchard":
                name = TREES[1]
            elif random.random() < needles:
                name = CONIFER
            else:
                name = _tree_kind({}, random)
            scale = random.uniform(0.5, 0.65) if kind == "orchard" else random.uniform(0.75, 1.3)
            by_chunk[chunk_of(*point)].append((random.random(), name, point, random.uniform(0, math.tau), scale))
    for items in by_chunk.values():
        # The random first value makes this an even thinning, not a cut.
        for _, name, point, yaw, scale in sorted(items, key=lambda item: item[0])[:SCATTER_CAP]:
            placer.add(name, point, yaw, scale)


def _add_nodes(placer: Placer, osm: OsmData, roads: list) -> None:
    car_roads = [road for road in roads if road.is_car]
    paths = [road for road in roads if not road.is_car]
    car_tree = shapely.STRtree([road.line for road in car_roads])
    path_tree = shapely.STRtree([road.line for road in paths])
    wires = [way.shape for way in osm.lines if way.tags.get("power") == "line"]
    for node in osm.nodes:
        name = next((prop for (key, value), prop in NODE_PROPS.items() if node.tags.get(key) == value), None)
        if name is None:
            continue
        at = np.array([node.shape.x, node.shape.y])
        if name in {"bollard", "power_tower"}:
            # Bollards stand on paths on purpose, towers are too large to move.
            yaw = 0.0
            if name == "power_tower" and wires:
                wire = min(wires, key=node.shape.distance)
                yaw = _facing(_ahead(wire, wire.project(node.shape)))
            _add_in_world(placer, name, at, yaw)
            continue
        towards = _direction_to_road(at, car_tree, car_roads)
        if name == "bench":
            closest = _direction_to_road(at, path_tree, paths)
            if closest is not None and (towards is None or closest[1] < towards[1]):
                towards = closest
        direction = towards[0] if towards else np.array([0.0, -1.0])
        # Bus stops are often mapped on the road, then the side has to come from the road itself.
        if name == "bus_stop" and towards and towards[1] < 0.5:
            direction = _left_of_road(at, car_tree, car_roads)
        spot = placer.nearest_free(at, -direction, CLEARANCE[name], 9.0)
        if spot is not None:
            placer.add(name, spot, _facing(direction))


def _add_in_world(placer: Placer, name: str, at: np.ndarray, yaw: float = 0.0) -> None:
    x0, z0, x1, z1 = placer.bounds
    if x0 < at[0] < x1 and z0 < at[1] < z1:
        placer.add(name, at, yaw)


def _direction_to_road(at: np.ndarray, tree, roads: list, reach: float = 40.0):
    """Return the unit direction to the nearest road and its distance."""
    if len(roads) == 0:
        return None
    point = Point(at)
    found = tree.query_nearest(point, max_distance=reach)
    if len(found) == 0:
        return None
    line = roads[found[0]].line
    target = line.interpolate(line.project(point))
    delta = np.array([target.x, target.y]) - at
    length = float(np.linalg.norm(delta))
    if length < 0.05:
        return np.array([0.0, -1.0]), length
    return delta / length, length


def _left_of_road(at: np.ndarray, tree, roads: list) -> np.ndarray:
    """Direction from the right hand verge to the road, for a point on the road."""
    line = roads[tree.query_nearest(Point(at))[0]].line
    ahead = _ahead(line, line.project(Point(at)))
    return np.array([ahead[1], -ahead[0]])


def _ahead(line, distance: float) -> np.ndarray:
    a = line.interpolate(max(distance - 0.5, 0.0))
    b = line.interpolate(min(distance + 0.5, line.length))
    delta = np.array([b.x - a.x, b.y - a.y])
    return delta / max(np.linalg.norm(delta), 1e-6)


def _add_lamps(placer: Placer, roads: list, urban) -> None:
    shapely.prepare(urban)
    mapped = [item[:3:2] for props in placer.result.values() for item in props.get("street_lamp", [])]
    cells: dict[tuple[int, int], list[np.ndarray]] = defaultdict(list)

    def is_crowded(spot: np.ndarray) -> bool:
        cx, cz = (int(v // LAMP_SPACING) for v in spot)
        return any(np.linalg.norm(other - spot) < LAMP_SPACING * 0.6
                   for x in range(cx - 1, cx + 2) for z in range(cz - 1, cz + 2) for other in cells[(x, z)])

    def remember(spot: np.ndarray) -> None:
        cells[tuple(int(v // LAMP_SPACING) for v in spot)].append(spot)

    for spot in mapped:
        remember(np.asarray(spot))
    for road in roads:
        if road.kind not in LAMP_TYPES or road.is_bridge or not urban.intersects(road.line):
            continue
        # Start a quarter in, so lamps stay off the junction corners.
        for index, at in enumerate(np.arange(min(LAMP_SPACING / 2, road.line.length / 2),
                                             road.line.length, LAMP_SPACING)):
            center = road.line.interpolate(at)
            if not urban.contains(center):
                continue
            ahead = _ahead(road.line, at)
            side = np.array([-ahead[1], ahead[0]]) * (1 if index % 2 == 0 else -1)
            start = np.array([center.x, center.y]) + side * (road.width / 2 + 0.4)
            spot = placer.nearest_free(start, side, CLEARANCE["street_lamp"], 3.0)
            if spot is None or is_crowded(spot):
                continue
            remember(spot)
            placer.add("street_lamp", spot, _facing(-side))


def _add_traffic_lights(placer: Placer, osm: OsmData, roads: list) -> None:
    by_ref = {}
    for road in roads:
        if road.is_car:
            for index, ref in enumerate(road.refs):
                by_ref.setdefault(ref, (road, index))
    for node in osm.nodes:
        if node.tags.get("highway") != "traffic_signals" or node.id not in by_ref:
            continue
        road, index = by_ref[node.id]
        coords = np.asarray(road.line.coords)
        ahead = coords[min(index + 1, len(coords) - 1)] - coords[max(index - 1, 0)]
        ahead = ahead / max(np.linalg.norm(ahead), 1e-6)
        if node.tags.get("traffic_signals:direction", node.tags.get("direction")) == "backward":
            ahead = -ahead
        right = np.array([-ahead[1], ahead[0]])
        start = coords[index] + right * (road.width / 2 + 0.3)
        spot = placer.nearest_free(start, right, CLEARANCE["traffic_light"], 6.0)
        if spot is not None:
            # The lights face the approaching driver.
            placer.add("traffic_light", spot, _facing(-ahead))
