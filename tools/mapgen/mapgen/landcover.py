"""Land cover: ground layers, water with banks, hedges and fences, pitch lines, rails and bridge edges."""

from __future__ import annotations

import math
from collections import defaultdict
from dataclasses import dataclass, field

import numpy as np
import shapely
from shapely import affinity
from shapely.geometry import LineString, Point, box as make_box

from .geometry import Layer, difference, polygons, union
from .osm import OsmData

# --- Ground layers --------------------------------------------------------------------------

URBAN_LANDUSE = {"residential", "commercial", "retail", "industrial", "education"}
GRAVEL_SURFACES = {"gravel", "fine_gravel", "compacted", "dirt", "ground", "unpaved", "woodchips"}
PITCH_MATERIALS = {
    "tennis": "cycle_red", "paddle_tennis": "cycle_red", "athletics": "cycle_red",
    "basketball": "asphalt", "multi": "asphalt", "skateboard": "concrete", "table_tennis": "tiles", "chess": "tiles",
    "beachvolleyball": "sand", "equestrian": "sand", "boules": "gravel",
}
LANDUSE_MATERIALS = {
    "forest": "forest_floor", "grass": "grass", "village_green": "grass", "recreation_ground": "grass",
    "cemetery": "grass", "greenery": "shrub_floor", "flowerbed": "shrub_floor", "meadow": "meadow",
    "orchard": "meadow", "farmland": "farmland", "farmyard": "concrete", "allotments": "garden",
    "construction": "sand", "brownfield": "gravel", "greenfield": "grass", "landfill": "dirt", "railway": "gravel",
}
NATURAL_MATERIALS = {
    "wood": "forest_floor", "scrub": "shrub_floor", "shrubbery": "shrub_floor", "grassland": "meadow",
    "heath": "meadow", "sand": "sand", "beach": "sand", "grass": "grass",
}
LEISURE_MATERIALS = {
    "garden": "garden", "park": "grass", "golf_course": "grass", "playground": "sand", "schoolyard": "tiles",
    "outdoor_seating": "tiles", "sports_centre": "grass", "nature_reserve": None,
}
BASE_MATERIALS = {
    "residential": "garden", "education": "tiles", "commercial": "tiles", "retail": "tiles", "industrial": "tiles",
}
# Small and specific objects first, they cut holes in what follows.
PRIORITY = ["paved", "pitch", "playground", "parking", "sand", "shrub", "garden", "forest", "grass",
            "yard", "farmland", "meadow", "park", "base"]


def urban_area(osm: OsmData):
    """Built-up area, with small gaps between the land use polygons closed."""
    parts = [a.shape for a in osm.areas if a.tags.get("landuse") in URBAN_LANDUSE]
    return union(parts).buffer(15, quad_segs=2).buffer(-15, quad_segs=2)


def _classify(tags: dict[str, str]) -> tuple[str, str] | None:
    """Return the priority group and material of an area."""
    if _number(tags.get("layer"), 0) < 0 or tags.get("location") == "underground":
        return None
    surface = tags.get("surface", "")
    leisure, natural, landuse = tags.get("leisure"), tags.get("natural"), tags.get("landuse")
    if "highway" in tags or "area:highway" in tags:
        # A closed footway is a loop, not a square, unless it is tagged as an area.
        is_area = "area:highway" in tags or tags.get("area") == "yes" or tags.get("type") == "multipolygon"
        if not is_area or tags.get("highway") in {"services", "rest_area", "construction"}:
            return None
        return "paved", "asphalt" if surface == "asphalt" else "gravel" if surface in GRAVEL_SURFACES else "tiles"
    if leisure == "pitch":
        if "artificial" in surface or surface == "grass":
            return "pitch", "turf"
        sport = tags.get("sport", "").split(";")[0]
        return "pitch", PITCH_MATERIALS.get(sport, "turf")
    if leisure == "playground":
        return "playground", "grass" if surface == "grass" else "sand"
    if tags.get("amenity") in {"parking", "parking_space"}:
        if tags.get("parking") in {"underground", "multi-storey", "rooftop"}:
            return None
        return "parking", "asphalt" if surface == "asphalt" else "parking"
    if natural in {"sand", "beach"}:
        return "sand", "sand"
    if natural in {"scrub", "shrubbery"} or landuse in {"flowerbed", "greenery"}:
        return "shrub", "shrub_floor"
    if natural == "wetland":
        return "shrub", "shrub_floor" if tags.get("wetland") == "reedbed" else "meadow"
    if natural in NATURAL_MATERIALS:
        material = NATURAL_MATERIALS[natural]
        return {"forest_floor": "forest", "grass": "grass"}.get(material, "meadow"), material
    if leisure == "garden":
        return "garden", "garden"
    if landuse in LANDUSE_MATERIALS:
        material = LANDUSE_MATERIALS[landuse]
        group = {"forest_floor": "forest", "grass": "grass", "garden": "garden", "farmland": "farmland",
                 "meadow": "meadow"}.get(material, "yard")
        return group, material
    if LEISURE_MATERIALS.get(leisure or ""):
        return "park", LEISURE_MATERIALS[leisure]
    if landuse in BASE_MATERIALS:
        return "base", BASE_MATERIALS[landuse]
    return None


def build_layers(osm: OsmData) -> list[Layer]:
    """Ground layers in order of priority. What is left over is plain grass."""
    groups: dict[tuple[int, str], list] = defaultdict(list)
    for area in osm.areas:
        found = _classify(area.tags)
        if found:
            groups[PRIORITY.index(found[0]), found[1]].append(area.shape)
    return [Layer(material, union(shapes)) for (_, material), shapes in sorted(groups.items(), key=lambda g: g[0])]


# --- Water ----------------------------------------------------------------------------------

WATER_WIDTHS = {"ditch": 2.4, "drain": 2.4, "stream": 3.0, "canal": 6.0}
WATER_LEVEL = -0.45
BED_LEVEL = -1.6
# 0.9 down per meter is 42 degrees, so the player can always walk out.
BANK_SLOPE = 0.9
# Distances to the water edge where the bank mesh gets extra points. The last one is the bed.
BANK_STEPS = (0.55, 0.95, -BED_LEVEL / BANK_SLOPE)
ROAD_SHOULDER = 0.4


class Water:
    """All open water. `shape` is the area that is lower than the ground."""

    def __init__(self, osm: OsmData, roads: list) -> None:
        from .roads import footprint

        parts = [a.shape for a in osm.areas if a.tags.get("natural") == "water"
                 or a.tags.get("landuse") in {"basin", "reservoir"} or _is_settling_tank(a)]
        for line in osm.lines:
            width = WATER_WIDTHS.get(line.tags.get("waterway", ""))
            if width is None or line.tags.get("tunnel", "no") != "no":
                continue
            width = min(_number(line.tags.get("width"), width), 12.0)
            parts.append(line.shape.buffer(max(width, 1.6) / 2, cap_style="flat", quad_segs=3))
        dams = [footprint(road).buffer(ROAD_SHOULDER, quad_segs=2) for road in roads if not road.is_bridge]
        dams += [line.shape.buffer(BALLAST_WIDTH / 2 + ROAD_SHOULDER) for line in osm.lines if _is_open_rail(line.tags)
                 and line.tags.get("bridge", "no") == "no"]
        water = difference(union(parts), union(dams))
        # Drop slivers that are too narrow to look like water.
        water = water.buffer(-0.5, quad_segs=2).buffer(0.5, quad_segs=2)
        self.shape = shapely.segmentize(water.simplify(0.05), 12.0)
        self._contours = [self.shape]
        for step in BANK_STEPS:
            self._contours.append(self.shape.buffer(-step, quad_segs=3))
        shapely.prepare(self._contours)

    def add_chunk(self, box, meshes) -> None:
        if not self.shape.intersects(box):
            return
        # The edge slightly outside the chunk counts too, so neighbours agree on heights.
        around = box.buffer(3.0)
        edge = shapely.intersection(self.shape.boundary, around)
        edge = union_lines(edge)

        def heights(points: np.ndarray) -> np.ndarray:
            if edge.is_empty:
                return np.full(len(points), BED_LEVEL)
            distance = shapely.distance(shapely.points(points), edge)
            return np.maximum(-distance * BANK_SLOPE, BED_LEVEL)

        pieces = [shapely.intersection(contour, box) for contour in self._contours]
        for outer, inner in zip(pieces, pieces[1:]):
            _add_bank(meshes["dirt"], shapely.difference(outer, inner), heights)
        meshes["dirt"].add_flat(pieces[-1], BED_LEVEL)
        meshes["water"].add_flat(pieces[0], WATER_LEVEL)


def _add_bank(mesh, shape, height_of) -> None:
    """Add sloped ground. Delaunay avoids the long thin triangles that would make steep spikes."""
    parts = polygons(shape)
    if not parts:
        return
    triangles = shapely.get_parts(shapely.constrained_delaunay_triangles(parts))
    flat = shapely.get_coordinates(triangles).reshape(-1, 4, 2)[:, :3].reshape(-1, 2)
    corners = np.column_stack([flat[:, 0], height_of(flat), flat[:, 1]])
    normals = np.cross(corners[1::3] - corners[0::3], corners[2::3] - corners[0::3])
    length = np.linalg.norm(normals, axis=1)
    keep = length > 1e-6
    normals = normals[keep] / length[keep, None]
    normals[normals[:, 1] < 0] *= -1
    corners = corners[np.repeat(keep, 3)]
    mesh.add(corners, np.repeat(normals, 3, axis=0), np.arange(len(corners)))


def union_lines(shape):
    """Return the line parts of a geometry as one prepared object."""
    lines = [g for g in shapely.get_parts(shape) if g.geom_type == "LineString"]
    result = shapely.multilinestrings(lines) if lines else LineString()
    shapely.prepare(result)
    return result


def _is_settling_tank(area) -> bool:
    """The large round tanks of the water treatment plant are open basins."""
    return (area.tags.get("man_made") == "storage_tank" and "building" not in area.tags
            and area.shape.area > 600)


# --- Solid strips: barriers, rails and bridge edges -------------------------------------------

@dataclass
class _Strips:
    """Extruded polygons of one material and height, with a spatial index."""

    material: str
    bottom: float
    top: float
    shapes: list = field(default_factory=list)
    has_sides: bool = True
    _tree: object = None

    def add_chunk(self, box, meshes) -> None:
        if self._tree is None:
            self._tree = shapely.STRtree(self.shapes)
        found = self._tree.query(box, predicate="intersects")
        for index in found:
            piece = shapely.intersection(self.shapes[index], box)
            meshes[self.material].add_flat(piece, self.top)
            if self.has_sides:
                meshes[self.material].add_skirt(piece, self.top, self.bottom)


GATES = {"gate", "lift_gate", "sliding_gate", "swing_gate", "cycle_barrier", "kissing_gate", "entrance", "stile"}
GATE_WIDTH = 3.2
# Thickness and height in meters.
BARRIERS = {"hedge": (0.7, 1.4), "fence": (0.07, 1.1), "wall": (0.24, 1.5), "retaining_wall": (0.4, 0.5),
            "guard_rail": (0.12, 0.75), "handrail": (0.06, 1.0)}


class Barriers:
    """Hedges, fences and walls, with openings at gates and roads."""

    def __init__(self, osm: OsmData, roads: list) -> None:
        from .roads import footprint

        openings = [footprint(road).buffer(0.3, quad_segs=2) for road in roads]
        openings += [n.shape.buffer(GATE_WIDTH / 2) for n in osm.nodes if n.tags.get("barrier") in GATES]
        tree = shapely.STRtree(openings)
        urban = urban_area(osm)
        shapely.prepare(urban)
        groups: dict[tuple[str, float], _Strips] = {}
        for line in osm.lines:
            kind = line.tags.get("barrier", "")
            if kind not in BARRIERS:
                continue
            thickness, height = BARRIERS[kind]
            height = min(max(_number(line.tags.get("height"), height), 0.4), 4.0)
            material = {"hedge": "hedge", "wall": "brick_wall", "retaining_wall": "brick_wall",
                        "fence": "metal" if urban.intersects(line.shape) else "wood"}.get(kind, "metal")
            if line.tags.get("area") == "yes" and line.shape.is_closed:
                shape = shapely.make_valid(shapely.polygons(line.shape.coords))
            else:
                shape = line.shape.buffer(thickness / 2, cap_style="flat", join_style="mitre", mitre_limit=2)
            for index in tree.query(shape, predicate="intersects"):
                shape = shape.difference(openings[index])
            strips = groups.setdefault((material, height), _Strips(material, -0.05, height))
            strips.shapes += polygons(shape)
        self._strips = list(groups.values())

    def add_chunk(self, box, meshes) -> None:
        for strips in self._strips:
            strips.add_chunk(box, meshes)


BALLAST_WIDTH = 3.4
BALLAST_HEIGHT = 0.15
RAIL_OFFSET = 0.76
LINE_HEIGHT = 0.015


def _is_open_rail(tags: dict[str, str]) -> bool:
    return tags.get("railway") == "rail" and tags.get("tunnel", "no") == "no"


def build_extras(osm: OsmData, roads: list, water: Water) -> list[_Strips]:
    """Collect pitch lines, the railway, piers, basin rims and bridge edges for add_extras_chunk."""
    from .roads import footprint

    footprints = [footprint(road) for road in roads]
    tree = shapely.STRtree(footprints)

    def without_roads(shape):
        for index in tree.query(shape, predicate="intersects"):
            shape = shape.difference(footprints[index])
        return shape

    lines = _Strips("marking_white", 0.0, LINE_HEIGHT, has_sides=False)
    for area in osm.areas:
        if area.tags.get("leisure") == "pitch":
            for polygon in polygons(area.shape):
                lines.shapes += _pitch_lines(polygon, area.tags.get("sport", "").split(";")[0])

    ballast = _Strips("ballast", -0.05, BALLAST_HEIGHT)
    rails = _Strips("rail", BALLAST_HEIGHT - 0.02, BALLAST_HEIGHT + 0.14)
    crossing = _Strips("rail", 0.0, LINE_HEIGHT, has_sides=False)
    beds = []
    for line in osm.lines:
        if not _is_open_rail(line.tags):
            continue
        beds.append(line.shape.buffer(BALLAST_WIDTH / 2, cap_style="flat"))
        for side in (-1, 1):
            rail = line.shape.offset_curve(side * RAIL_OFFSET).buffer(0.04, cap_style="flat", join_style="mitre")
            open_rail = without_roads(rail)
            rails.shapes += polygons(open_rail)
            crossing.shapes += polygons(rail.difference(open_rail))
    ballast.shapes = polygons(without_roads(union(beds)))

    piers = _Strips("wood", -0.3, 0.08)
    rims = _Strips("concrete", -0.6, 0.9)
    for area in osm.areas:
        if area.tags.get("man_made") == "pier":
            piers.shapes += polygons(area.shape)
        elif area.tags.get("water") == "wastewater" or _is_settling_tank(area):
            rims.shapes += polygons(area.shape.buffer(0.3).difference(area.shape.buffer(-0.05)))

    # Bridges: a visible deck edge and a railing, only where there is water below.
    deck = _Strips("concrete", -0.4, -0.002)
    railing = _Strips("metal", -0.1, 1.0)
    near_water = water.shape.buffer(1.5, quad_segs=2)
    shapely.prepare(near_water)
    for road, shape in zip(roads, footprints):
        if not road.is_bridge or not near_water.intersects(shape):
            continue
        deck.shapes += polygons(shapely.intersection(shape, near_water))
        others = [footprints[i].buffer(0.15) for i in tree.query(shape, predicate="intersects") if roads[i] is not road]
        for side in (-1, 1):
            edge = road.line.offset_curve(side * (road.width / 2 + 0.04)).buffer(0.05, cap_style="flat")
            edge = shapely.intersection(edge, near_water)
            railing.shapes += polygons(edge.difference(shapely.union_all(others)) if others else edge)
    return [lines, ballast, rails, crossing, piers, rims, deck, railing]


def add_extras_chunk(osm_extras: list[_Strips], box, meshes) -> None:
    for strips in osm_extras:
        strips.add_chunk(box, meshes)


def _pitch_lines(pitch, sport: str) -> list:
    """White lines fitted in the smallest rectangle around a pitch."""
    if sport not in {"soccer", "field_hockey", "korfball", "handball", "tennis", "padel", "basketball", "multi"}:
        return []
    frame = pitch.minimum_rotated_rectangle
    # Odd shapes and clusters of fields would get wrong lines.
    if frame.geom_type != "Polygon" or pitch.area < 0.85 * frame.area or pitch.area < 120:
        return []
    corners = np.asarray(frame.exterior.coords)[:4]
    sides = np.linalg.norm(np.roll(corners, -1, axis=0) - corners, axis=1)
    if sides[0] < sides[1]:
        corners, sides = np.roll(corners, -1, axis=0), np.roll(sides, -1)
    length, width = float(sides[0]), float(sides[1])
    angle = math.atan2(*(corners[1] - corners[0])[::-1])
    margin = {"soccer": 3.0, "field_hockey": 3.0, "tennis": 0.0}.get(sport, 0.6)
    if sport == "tennis":
        if length > 45 or width > 25:
            return []
        half_l, half_w = min(11.89, length / 2 - 0.5), min(5.49, width / 2 - 0.5)
    else:
        margin = min(margin, width * 0.06)
        half_l, half_w = length / 2 - margin, width / 2 - margin

    paths = [make_box(-half_l, -half_w, half_l, half_w).exterior]
    if sport == "tennis":
        paths += [LineString([(-half_l, s * half_w * 0.75), (half_l, s * half_w * 0.75)]) for s in (-1, 1)]
        paths += [LineString([(s * 6.4, -half_w * 0.75), (s * 6.4, half_w * 0.75)]) for s in (-1, 1)]
        paths.append(LineString([(-6.4, 0), (6.4, 0)]))
    else:
        paths.append(LineString([(0, -half_w), (0, half_w)]))
    if sport == "soccer":
        scale = min(half_l / 50, 1.0)
        paths.append(Point(0, 0).buffer(9.15 * scale).exterior)
        for side in (-1, 1):
            for depth, half in ((16.5, 20.15), (5.5, 9.16)):
                x0, x1 = sorted((side * half_l, side * (half_l - depth * scale)))
                paths.append(make_box(x0, -half * scale, x1, half * scale).exterior)
    center = frame.centroid
    result = []
    for path in paths:
        strip = path.buffer(0.06, cap_style="square", join_style="mitre")
        strip = affinity.translate(affinity.rotate(strip, angle, origin=(0, 0), use_radians=True), center.x, center.y)
        result += polygons(strip)
    return result


def _number(text: str | None, default: float) -> float:
    try:
        return float(str(text).replace(",", ".").split()[0])
    except (ValueError, IndexError):
        return default
