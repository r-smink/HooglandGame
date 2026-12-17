"""Road network: widths, surfaces, sidewalks, markings, junctions, name signs and street data."""

from __future__ import annotations

import math
from collections import defaultdict
from dataclasses import dataclass, field

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import substring

from .geometry import Layer, polygons, union
from .osm import OsmData

CAR_TYPES = {
    "motorway", "motorway_link", "primary", "primary_link", "secondary", "secondary_link",
    "tertiary", "tertiary_link", "unclassified", "residential", "living_street", "service", "busway",
}
MAIN_TYPES = {"motorway", "motorway_link", "primary", "primary_link", "secondary", "secondary_link",
              "tertiary", "tertiary_link", "busway"}
FOOT_TYPES = {"footway", "path", "pedestrian", "steps"}
ALL_TYPES = CAR_TYPES | FOOT_TYPES | {"cycleway", "track"}
# Lane width and extra width in meters.
LANE_WIDTHS = {"motorway": (3.5, 1.6), "motorway_link": (3.5, 1.0), "primary": (3.25, 0.7),
               "primary_link": (3.25, 0.7), "secondary": (3.1, 0.6), "secondary_link": (3.1, 0.6),
               "tertiary": (3.0, 0.3), "tertiary_link": (3.0, 0.3), "busway": (3.3, 0.2)}
WIDTHS = {"unclassified": 4.6, "residential": 5.2, "living_street": 4.6, "service": 3.6, "track": 2.8,
          "cycleway": 2.7, "footway": 1.8, "path": 1.4, "steps": 1.8, "pedestrian": 3.5}
SIDEWALK_WIDTH = 1.8
SIDEWALK_HEIGHT = 0.08
SIDEWALK_TYPES = {"residential", "unclassified", "tertiary", "secondary"}
LOOSE_SURFACES = {"gravel", "fine_gravel", "compacted", "dirt", "ground", "unpaved", "grass", "sand",
                  "woodchips", "earth", "shells", "mud", "pebblestone"}
BRICK_SURFACES = {"paving_stones", "sett", "cobblestone", "bricks"}


@dataclass
class Road:
    id: int
    kind: str
    name: str
    line: LineString
    refs: tuple[int, ...]
    tags: dict[str, str]
    lanes: int
    oneway: bool
    width: float
    material: str
    is_bridge: bool
    is_roundabout: bool

    @property
    def is_car(self) -> bool:
        return self.kind in CAR_TYPES


@dataclass
class Junction:
    at: np.ndarray
    # Unit direction away from the junction, and the road in that direction.
    arms: list[tuple[np.ndarray, Road]] = field(default_factory=list)


def _number(text: str | None, default: float) -> float:
    try:
        return float(str(text).replace(",", ".").split()[0])
    except (ValueError, IndexError):
        return default


def _material(kind: str, tags: dict[str, str]) -> str:
    surface = tags.get("surface", "")
    if surface in LOOSE_SURFACES:
        return "gravel"
    if kind == "cycleway":
        return "klinker" if surface in BRICK_SURFACES else "concrete" if surface.startswith("concrete") else "cycle_red"
    if kind in {"footway", "pedestrian", "steps"}:
        return "asphalt" if surface == "asphalt" else "tiles"
    if kind == "path":
        return {"asphalt": "asphalt", "paving_stones": "tiles", "concrete": "concrete"}.get(surface, "gravel")
    if surface.startswith("concrete"):
        return "concrete"
    if surface in BRICK_SURFACES:
        return "klinker"
    if kind == "track":
        return "asphalt" if surface == "asphalt" else "gravel"
    if not surface and kind in {"residential", "living_street", "service"}:
        return "klinker"
    return "asphalt"


def _has_cycle_lane(tags: dict[str, str]) -> bool:
    return any(tags.get(key) == "lane" for key in ("cycleway", "cycleway:both", "cycleway:right", "cycleway:left"))


def _width(kind: str, tags: dict[str, str], lanes: int, oneway: bool, roundabout: bool) -> float:
    if kind in LANE_WIDTHS:
        lane, extra = LANE_WIDTHS[kind]
        width = max(lane * lanes + extra, 3.6 if oneway else 5.6, 5.5 if roundabout else 0.0)
    elif tags.get("service") == "driveway":
        width = 2.8
    elif tags.get("service") == "parking_aisle":
        width = 5.0
    elif oneway and kind == "residential":
        width = 4.0
    elif oneway and kind == "cycleway":
        width = 2.0
    else:
        width = WIDTHS[kind]
    if _has_cycle_lane(tags):
        width = max(width, 4.5) + 2.4
    return min(max(_number(tags.get("width"), width), 1.0), 18.0)


def build_roads(osm: OsmData) -> list[Road]:
    roads = []
    for way in osm.lines:
        tags = way.tags
        kind = tags.get("highway", "")
        if kind not in ALL_TYPES or tags.get("area") == "yes" or tags.get("indoor") == "yes":
            continue
        if kind in FOOT_TYPES and tags.get("tunnel") == "building_passage":
            continue
        roundabout = tags.get("junction") in {"roundabout", "circular"}
        oneway = roundabout or tags.get("oneway") == "yes" or kind in {"motorway", "motorway_link"}
        lanes = max(int(_number(tags.get("lanes"), 1 if oneway else 2)), 1)
        roads.append(Road(
            way.id, kind, tags.get("name", ""), way.shape, way.refs, tags, lanes, oneway,
            _width(kind, tags, lanes, oneway, roundabout), _material(kind, tags),
            tags.get("bridge", "no") != "no", roundabout))
    return roads


def footprint(road: Road):
    return road.line.buffer(road.width / 2, cap_style="round", quad_segs=5)


# --- Ground layers --------------------------------------------------------------------------

def _side_strip(line: LineString, distance: float, quad_segs: int):
    """Area on one side of a line. Short pieces, as a one-sided buffer fills lines that loop back."""
    cuts = np.linspace(0, line.length, int(line.length // 30.0) + 2)
    parts = [substring(line, start, end) for start, end in zip(cuts, cuts[1:])]
    return shapely.union_all([p.buffer(distance, single_sided=True, quad_segs=quad_segs) for p in parts])


def build_sidewalks(roads: list[Road], urban):
    """Sidewalks next to urban streets, unless OSM has its own footway there."""
    foot = shapely.STRtree([r.line for r in roads if r.kind in {"footway", "pedestrian"}])
    result = []
    shapely.prepare(urban)
    for road in roads:
        if road.kind not in SIDEWALK_TYPES or road.is_roundabout or not urban.intersects(road.line):
            continue
        tag = road.tags.get("sidewalk", road.tags.get("sidewalk:both", ""))
        if tag in {"no", "none", "separate"}:
            continue
        # A positive offset is the right hand side, because z points south.
        for side, name in ((1, "right"), (-1, "left")):
            own = road.tags.get(f"sidewalk:{name}")
            if own in {"no", "separate"} or (tag and tag not in {"both", "yes", name}):
                continue
            if not tag and own is None:
                zone = _side_strip(road.line, side * (road.width / 2 + 8.0), 2)
                near = foot.geometries[foot.query(zone, predicate="intersects")]
                if len(near) and shapely.length(shapely.intersection(near, zone)).sum() > 0.4 * road.line.length:
                    continue
            result.append(_side_strip(road.line, side * (road.width / 2 + SIDEWALK_WIDTH), 4))
    return union(result).intersection(urban)


def build_layers(roads: list[Road], urban) -> list[Layer]:
    """Ground layers in priority order: car roads, cycleways, then footways and sidewalks."""
    cars: dict[str, list] = defaultdict(list)
    cycles: dict[str, list] = defaultdict(list)
    feet: dict[str, list] = defaultdict(list)
    for road in roads:
        group = feet if road.kind in FOOT_TYPES else cycles if road.kind == "cycleway" else cars
        group[road.material].append(footprint(road))
    layers = [Layer(m, union(cars[m])) for m in ("asphalt", "klinker", "concrete", "gravel")]
    layers += [Layer(m, union(cycles[m])) for m in ("cycle_red", "klinker", "concrete", "gravel")]
    feet["tiles"].append(build_sidewalks(roads, urban))
    layers += [Layer(m, union(feet[m]), SIDEWALK_HEIGHT if m == "tiles" else 0.0)
               for m in ("tiles", "asphalt", "concrete", "gravel")]
    return [layer for layer in layers if not layer.shape.is_empty]


# --- Junctions and markings -----------------------------------------------------------------

def find_junctions(roads: list[Road]) -> dict[int, Junction]:
    """Find nodes where car roads or cycleways meet, keyed by OSM node id."""
    uses: dict[int, list[tuple[Road, int]]] = defaultdict(list)
    for road in roads:
        if road.is_car or road.kind == "cycleway":
            for index, ref in enumerate(road.refs):
                uses[ref].append((road, index))
    junctions = {}
    for ref, users in uses.items():
        if len(users) < 2:
            continue
        arms, at = [], None
        for road, index in users:
            coords = np.asarray(road.line.coords)
            at = coords[index]
            for step in (-1, 1):
                if 0 <= index + step < len(coords):
                    delta = coords[index + step] - at
                    length = np.linalg.norm(delta)
                    if length > 0.01:
                        arms.append((delta / length, road))
        # Two ways in line are also kept when the street name changes there.
        names = {road.name for _, road in arms if road.name and road.is_car}
        if len(arms) >= 3 or len(names) >= 2:
            junctions[ref] = Junction(at, arms)
    return junctions


def _dashes(line: LineString, dash: float, gap: float, width: float) -> list[Polygon]:
    result, at = [], gap / 2
    while at + dash < line.length:
        result += polygons(substring(line, at, at + dash).buffer(width / 2, cap_style="flat"))
        at += dash + gap
    return result


def _offset(line: LineString, distance: float) -> list[LineString]:
    if abs(distance) < 0.01:
        return [line]
    return [p for p in shapely.get_parts(line.offset_curve(distance, quad_segs=3)) if p.length > 1.0]


def build_markings(roads: list[Road], junctions: dict[int, Junction], osm: OsmData) -> tuple[list, list]:
    """Return (white markings, red cycle lanes) as polygons."""
    white: list[Polygon] = []
    red: list[Polygon] = []
    discs = []
    for junction in junctions.values():
        cars = [r for _, r in junction.arms if r.is_car and "service" not in r.tags and r.kind != "service"]
        if len(cars) >= 3:
            discs.append(Point(junction.at).buffer(max(r.width for r in cars) / 2 + 2.0))
    tree = shapely.STRtree(discs)
    cars = [road for road in roads if road.is_car]
    car_tree = shapely.STRtree([footprint(road) for road in cars])

    def other_roads(road: Road):
        """Area of crossing and merging car roads, slightly smaller so own edges survive."""
        near_index = car_tree.query(road.line, predicate="dwithin", distance=road.width / 2)
        return union([car_tree.geometries[i].buffer(-0.3) for i in near_index
                      if cars[i].id != road.id and _splits(road, cars[i])])

    for road in roads:
        if road.is_roundabout or road.material not in {"asphalt", "cycle_red"}:
            continue
        is_main = road.kind in MAIN_TYPES
        is_cycle = road.kind == "cycleway" and not road.oneway and road.width >= 2.4
        has_lane = road.is_car and _has_cycle_lane(road.tags)
        if not (is_main or is_cycle or has_lane):
            continue
        near = tree.geometries[tree.query(road.line, predicate="intersects")]
        open_line = shapely.difference(road.line, shapely.union_all(near)) if len(near) else road.line
        others = other_roads(road) if is_main or is_cycle else None
        if is_cycle:
            open_line = shapely.difference(open_line, others)
        for line in shapely.get_parts(open_line):
            if line.length < 4.0:
                continue
            if is_cycle:
                white += _dashes(line, 0.6, 2.4, 0.1)
            elif has_lane:
                for side in (-1, 1):
                    for edge in _offset(line, side * (road.width / 2 - 0.8)):
                        red += polygons(edge.buffer(0.75, cap_style="flat"))
                    for edge in _offset(line, side * (road.width / 2 - 1.65)):
                        white += _dashes(edge, 1.0, 1.0, 0.1)
            else:
                white += _lane_markings(road, line, others)
    return white + _node_markings(roads, osm), red


def _splits(a: Road, b: Road) -> bool:
    """Whether two roads overlap as a fork or crossing, not as one road continuing in the next."""
    shared = {a.refs[0], a.refs[-1]} & {b.refs[0], b.refs[-1]}
    if not shared:
        return True
    return not _continues(a, b, shared)


def _continues(a: Road, b: Road, shared: set[int]) -> bool:
    def away(road: Road) -> np.ndarray:
        coords = np.asarray(road.line.coords)
        first = road.refs[0] in shared
        delta = coords[1] - coords[0] if first else coords[-2] - coords[-1]
        return delta / max(np.linalg.norm(delta), 1e-6)
    return float(away(a) @ away(b)) < -0.5


def _lane_markings(road: Road, line: LineString, others) -> list[Polygon]:
    result = []
    for lane in range(1, road.lanes):
        for divider in _offset(line, (lane / road.lanes - 0.5) * (road.width - 0.6)):
            result += _dashes(divider, 3.0, 6.0, 0.12)
    if road.kind.startswith(("motorway", "primary", "secondary")):
        for side in (-1, 1):
            for edge in _offset(line, side * (road.width / 2 - 0.2)):
                for part in shapely.get_parts(shapely.difference(edge, others)):
                    result += polygons(part.buffer(0.06, cap_style="flat"))
    return result


def _node_markings(roads: list[Road], osm: OsmData) -> list[Polygon]:
    """Zebra crossings, give way triangles and stop lines."""
    by_ref: dict[int, tuple[Road, int]] = {}
    for road in roads:
        if road.is_car:
            for index, ref in enumerate(road.refs):
                by_ref.setdefault(ref, (road, index))
    result = []
    for node in osm.nodes:
        kind = node.tags.get("highway")
        if kind not in {"crossing", "give_way", "traffic_signals"} or node.id not in by_ref:
            continue
        road, index = by_ref[node.id]
        coords = np.asarray(road.line.coords)
        at = coords[index]
        ahead = coords[min(index + 1, len(coords) - 1)] - coords[max(index - 1, 0)]
        ahead = ahead / max(np.linalg.norm(ahead), 1e-6)
        direction = node.tags.get("direction", node.tags.get("traffic_signals:direction", ""))
        # Without a tag, drivers are taken to head for the nearest end of the road.
        towards_start = not direction and not road.oneway and index < (len(coords) - 1) / 2
        if direction == "backward" or towards_start:
            ahead = -ahead
        right = np.array([-ahead[1], ahead[0]])
        half = road.width / 2 - 0.25
        left_edge = -half if road.oneway else 0.1
        if kind == "crossing":
            if node.tags.get("crossing_ref") == "zebra" or node.tags.get("crossing") in {
                    "marked", "zebra", "uncontrolled"}:
                for across in np.arange(-half, half - 0.49, 1.0):
                    result.append(_quad(at, right, ahead, across, across + 0.5, -1.75, 1.75))
        elif kind == "give_way":
            for across in np.arange(left_edge, half - 0.49, 0.75):
                result.append(Polygon([at + right * across, at + right * (across + 0.5),
                                       at + right * (across + 0.25) - ahead * 0.7]))
        else:
            result.append(_quad(at, right, ahead, left_edge, half, -0.3, 0.0))
    return result


def _quad(at, right, ahead, across0, across1, along0, along1) -> Polygon:
    return Polygon([at + right * a + ahead * b for a, b in (
        (across0, along0), (across1, along0), (across1, along1), (across0, along1))])


# --- Street name signs ----------------------------------------------------------------------

def _can_have_sign(road: Road) -> bool:
    return bool(road.name) and (road.is_car or road.kind in {"cycleway", "track", "pedestrian"})


def build_name_signs(roads: list[Road], junctions: dict[int, Junction], blocked) -> list[dict]:
    """Place posts with a board per street on street corners. Every named street gets a sign.

    blocked is the area where no post may stand: roads, buildings and water.
    """
    signs: list[dict] = []
    placed: dict[frozenset, list[np.ndarray]] = defaultdict(list)
    signed_names: set[str] = set()
    # Many small polygons with an index are much faster than one large shape.
    obstacles = shapely.STRtree(polygons(blocked))

    def place(junction: Junction, boards: dict[str, np.ndarray], spacing: float) -> bool:
        key = frozenset(boards)
        if any(np.linalg.norm(junction.at - other) < spacing for other in placed[key]):
            return False
        spot = _corner_spot(junction, obstacles)
        if spot is None:
            return False
        placed[key].append(junction.at)
        signed_names.update(boards)
        signs.append({
            "x": round(float(spot[0]), 2), "z": round(float(spot[1]), 2),
            "boards": [{"text": name, "yaw": _board_yaw(d)} for name, d in sorted(boards.items())]})
        return True

    for junction in junctions.values():
        boards: dict[str, np.ndarray] = {}
        for direction, road in junction.arms:
            if _can_have_sign(road):
                boards.setdefault(road.name, direction)
        if len(boards) >= 2:
            place(junction, dict(list(boards.items())[:3]), 35.0)

    # Streets without such a corner get a sign along the street itself, starting at the ends.
    for road in sorted(roads, key=lambda r: -r.line.length):
        if not _can_have_sign(road) or road.name in signed_names:
            continue
        for fraction in (0.02, 0.98, 0.25, 0.5, 0.75):
            at = np.asarray(road.line.interpolate(fraction, normalized=True).coords[0])
            ahead = np.asarray(road.line.interpolate(min(fraction + 0.02, 1.0), normalized=True).coords[0])
            back = np.asarray(road.line.interpolate(max(fraction - 0.02, 0.0), normalized=True).coords[0])
            direction = (ahead - back) / max(np.linalg.norm(ahead - back), 1e-6)
            arms = [(direction, road), (-direction, road)]
            if place(Junction(at, arms), {road.name: direction}, 0.0):
                break
    return signs


def _board_yaw(direction: np.ndarray) -> float:
    """Rotation around y that turns local +X into the street direction, kept within half a turn."""
    yaw = math.atan2(-direction[1], direction[0])
    return round((yaw + math.pi / 2) % math.pi - math.pi / 2, 3)


def _corner_spot(junction: Junction, obstacles: shapely.STRtree) -> np.ndarray | None:
    """Find free ground near a junction, preferring gaps that look like a street corner."""
    angles = sorted({round(math.atan2(d[1], d[0]), 3) for d, _ in junction.arms})
    gaps = []
    for index, angle in enumerate(angles):
        gap = (angles[(index + 1) % len(angles)] - angle) % math.tau or math.tau
        gaps.append((gap, angle + gap / 2))
    gaps.sort(key=lambda item: abs(item[0] - math.pi / 2))
    for distance in np.arange(2.5, 18.0, 0.5):
        for _, angle in gaps:
            spot = junction.at + distance * np.array([math.cos(angle), math.sin(angle)])
            if len(obstacles.query(Point(spot), predicate="dwithin", distance=0.3)) == 0:
                return spot
    return None


# --- Street data for the game ---------------------------------------------------------------

def build_streets(roads: list[Road], osm: OsmData) -> dict:
    """Named streets and district outlines, used for the location name on screen."""
    streets = [{"name": r.name, "kind": r.kind, "points": _rounded(r.line.simplify(0.3).coords)}
               for r in roads if r.name and r.kind not in {"footway", "path", "steps"}]
    districts = []
    for area in osm.areas:
        if area.tags.get("place") in {"quarter", "neighbourhood"} and area.tags.get("name"):
            for polygon in polygons(area.shape.simplify(2.0)):
                districts.append({"name": area.tags["name"], "kind": area.tags["place"],
                                  "rings": [_rounded(polygon.exterior.coords)]})
    return {"streets": streets, "districts": districts}


def _rounded(coords) -> list[list[float]]:
    return [[round(float(c[0]), 1), round(float(c[1]), 1)] for c in coords]
