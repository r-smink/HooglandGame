"""Real buildings from 3D BAG: walls and roofs of every registered building (LoD 2.2)."""

from __future__ import annotations

import gzip
import hashlib
import json
import math
import pickle
import time
import zlib
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

import mapbox_earcut as earcut
import numpy as np
import shapely
from shapely.geometry import Polygon

from .config import BBOX, CACHE_DIR, ROOT
from .projection import ORIGIN_RD, chunk_of, wgs_to_game

# Raise this number when the parsing below changes, so old cache files are ignored.
CACHE_VERSION = 2
SLOW_PARSE_SECONDS = 20.0

KIND_PLAIN, KIND_INDUSTRIAL, KIND_HOME = 0.0, 0.5, 1.0
# Walls continue below the ground, so no gap shows at their foot.
WALL_FOOT = -0.3
FLAT_ROOF_NORMAL = 0.985
DEFAULT_HEIGHT = 6.0

BRICKS_OLD = [(0.48, 0.25, 0.19), (0.55, 0.30, 0.22), (0.43, 0.24, 0.20), (0.60, 0.36, 0.26)]
BRICKS_POSTWAR = [(0.66, 0.47, 0.34), (0.60, 0.37, 0.28), (0.71, 0.56, 0.41), (0.56, 0.33, 0.25)]
BRICKS_MODERN = [(0.63, 0.40, 0.29), (0.73, 0.62, 0.47), (0.50, 0.30, 0.25), (0.69, 0.50, 0.36),
                 (0.80, 0.74, 0.63), (0.42, 0.33, 0.30)]
INDUSTRIAL_WALLS = [(0.62, 0.64, 0.66), (0.74, 0.74, 0.72), (0.40, 0.45, 0.50), (0.56, 0.52, 0.47)]
BARN_WALLS = [(0.20, 0.23, 0.19), (0.24, 0.20, 0.17), (0.50, 0.30, 0.23)]
TILES_OLD = [(0.62, 0.29, 0.19), (0.55, 0.26, 0.19), (0.35, 0.33, 0.32)]
TILES_MODERN = [(0.25, 0.25, 0.27), (0.31, 0.29, 0.28), (0.57, 0.28, 0.20), (0.40, 0.25, 0.21)]
FLAT_ROOFS = [(0.31, 0.31, 0.32), (0.38, 0.38, 0.37), (0.45, 0.44, 0.42)]

# Looks of single buildings, taken from street photos. See data/building_looks.json.
LOOKS_FILE = ROOT / "data" / "building_looks.json"
ID_PREFIX = "NL.IMBAG.Pand."
# The wall style is added to uv2.x of a wall in steps of this size, the wall width stays below it.
STYLE_STEP = 1024.0
WALL_MATERIALS = {"brick": 0, "plaster": 1, "wood": 2, "panels": 3}
DARK_FRAMES = 4
SHOP_FRONTS = {"dark": 8, "light": 16}
ROOF_MATERIALS = {"tiles": 0.0, "thatch": 1.0}
# A shop front is only drawn on walls that face the given compass heading within this angle.
FRONT_ANGLE = 65.0


@dataclass
class _Building:
    id: str
    ground: float
    year: int
    area: float
    height: float
    # Unknown for most sheds, halls and farm buildings.
    has_floors: bool
    is_flat: bool
    # Outer ring and holes per face, as (n, 3) arrays in game coordinates.
    faces: list[list[np.ndarray]]
    footprints: list[Polygon]


@dataclass(frozen=True)
class Look:
    """Override of the year based look of one building. Every field that is None keeps the default."""

    wall: str | None = None
    wall_color: tuple[float, float, float] | None = None
    roof: str | None = None
    roof_color: tuple[float, float, float] | None = None
    flat_color: tuple[float, float, float] | None = None
    frames: str | None = None
    shop_front: str | None = None
    # Compass heading in degrees that the shop front faces: 0 north, 90 east. None is all sides.
    front: float | None = None
    windows: bool | None = None
    row: bool = False

    @property
    def style(self) -> int:
        return (WALL_MATERIALS.get(self.wall or "brick", 0) + (DARK_FRAMES if self.frames == "dark" else 0)
                + SHOP_FRONTS.get(self.shop_front or "", 0))

    @property
    def changes_wall(self) -> bool:
        return self.wall is not None or self.shop_front is not None or self.windows is not None


def _color(value, palette: dict) -> tuple[float, float, float] | None:
    if value is None:
        return None
    value = palette.get(value, value)
    if not (isinstance(value, str) and len(value) == 7 and value[0] == "#"):
        raise ValueError(f"unknown color {value!r}, use a palette name or #rrggbb")
    return tuple(int(value[i:i + 2], 16) / 255 for i in (1, 3, 5))


def load_looks(path: Path = LOOKS_FILE) -> dict[str, Look]:
    """Read the looks file. Keys are 3D BAG building ids without the "NL.IMBAG.Pand." prefix."""
    if not path.exists():
        return {}
    data = json.loads(path.read_text(encoding="utf8"))
    palette = data.get("colors", {})
    looks: dict[str, Look] = {}
    for item in data.get("buildings", []):
        name = str(item["id"]).removeprefix(ID_PREFIX)
        try:
            if name in looks:
                raise ValueError("listed twice")
            for key, allowed in (("wall", {*WALL_MATERIALS, "metal"}), ("roof", ROOF_MATERIALS),
                                 ("frames", ("light", "dark")), ("shop_front", SHOP_FRONTS)):
                if item.get(key) is not None and item[key] not in allowed:
                    raise ValueError(f"{key} must be one of {sorted(allowed)}")
            looks[name] = Look(
                item.get("wall"), _color(item.get("wall_color"), palette), item.get("roof"),
                _color(item.get("roof_color"), palette), _color(item.get("flat_color"), palette),
                item.get("frames"), item.get("shop_front"),
                None if item.get("front") is None else float(item["front"]),
                item.get("windows"), bool(item.get("row", False)))
        except ValueError as error:
            raise ValueError(f"building_looks.json, building {name}: {error}") from None
    return looks


@dataclass
class _Surface:
    """Triangles of one material in one chunk."""

    columns: list[list] = field(default_factory=lambda: [[], [], [], [], []])
    triangles: list = field(default_factory=list)
    count: int = 0

    def add(self, points, normal, uv, uv2, color, triangles) -> None:
        n = len(points)
        for column, value in zip(self.columns, (points, normal, uv, uv2, color)):
            column.append(np.broadcast_to(np.asarray(value, np.float64), (n, np.shape(value)[-1])))
        self.triangles.append(np.asarray(triangles, np.int64).reshape(-1, 3) + self.count)
        self.count += n

    def merged(self) -> tuple[np.ndarray, ...]:
        return (*(np.vstack(c) for c in self.columns), np.vstack(self.triangles))


class Buildings:
    """All buildings in the area, grouped by the chunk of their centroid."""

    def __init__(self) -> None:
        tiles = sorted((CACHE_DIR / "bag").glob("*.city.json.gz"))
        if not tiles:
            raise FileNotFoundError("No 3D BAG tiles in cache/bag, run the download step first")
        looks = load_looks()
        parts = (CACHE_VERSION, BBOX, ORIGIN_RD, [t.name for t in tiles])
        if looks:
            parts = (*parts, sorted(looks.items()))
        key = hashlib.sha256(repr(parts).encode()).hexdigest()
        cache = CACHE_DIR / f"buildings_{key[:12]}.pickle"
        if cache.exists():
            self.count, self.footprints, self.heights, self._chunks = pickle.loads(cache.read_bytes())
            return
        started = time.time()
        buildings = _read_tiles(tiles)
        self.count = len(buildings)
        self.footprints: list[Polygon] = [p for b in buildings for p in b.footprints]
        self.heights: list[float] = [b.height for b in buildings]
        self._chunks = _build_chunks(buildings, looks)
        if time.time() - started > SLOW_PARSE_SECONDS:
            cache.write_bytes(pickle.dumps(
                (self.count, self.footprints, self.heights, self._chunks), pickle.HIGHEST_PROTOCOL))

    @property
    def chunk_keys(self) -> list[tuple[int, int]]:
        return sorted(self._chunks)

    def add_chunk(self, key: tuple[int, int], meshes) -> None:
        for material, (points, normals, uv, uv2, color, triangles) in self._chunks.get(key, {}).items():
            meshes[material].add(points, normals, triangles, uv, uv2, color)

    def triangle_count(self, key: tuple[int, int]) -> int:
        return sum(len(arrays[-1]) for arrays in self._chunks.get(key, {}).values())


# --- Reading CityJSON -----------------------------------------------------------------------

def _read_tiles(tiles: list[Path]) -> list[_Building]:
    x0, z1 = wgs_to_game(BBOX[0], BBOX[1])
    x1, z0 = wgs_to_game(BBOX[2], BBOX[3])
    found: dict[str, _Building] = {}
    for tile in tiles:
        city = json.loads(gzip.decompress(tile.read_bytes()))
        scale, shift = np.asarray(city["transform"]["scale"]), np.asarray(city["transform"]["translate"])
        rd = np.asarray(city["vertices"], np.float64) * scale + shift
        # Still in NAP height, the ground level differs per building.
        vertices = np.column_stack([rd[:, 0] - ORIGIN_RD[0], rd[:, 2], ORIGIN_RD[1] - rd[:, 1]])
        objects = city["CityObjects"]
        for name, item in objects.items():
            if item["type"] != "Building" or name in found:
                continue
            building = _read_building(name, item, objects, vertices)
            if building is None:
                continue
            x, z = _centroid(building.footprints)
            if x0 <= x < x1 and z0 <= z < z1:
                found[name] = building
    return [found[name] for name in sorted(found)]


def _centroid(footprints: list[Polygon]) -> tuple[float, float]:
    total = sum(p.area for p in footprints)
    return (sum(p.centroid.x * p.area for p in footprints) / total,
            sum(p.centroid.y * p.area for p in footprints) / total)


def _footprint(rings: list[np.ndarray]) -> list[Polygon]:
    flat = [ring[:, [0, 2]] for ring in rings if len(ring) >= 3]
    if not flat:
        return []
    shape = Polygon(flat[0], flat[1:])
    if not shape.is_valid:
        shape = shapely.make_valid(shape)
    return [p for p in shapely.get_parts(shape) if isinstance(p, Polygon) and p.area > 0.1]


def _read_building(name: str, item: dict, objects: dict, vertices: np.ndarray) -> _Building | None:
    attributes = item.get("attributes", {})
    faces: list[list[np.ndarray]] = []
    footprints: list[Polygon] = []
    for child in item.get("children", []):
        solid = next((g for g in objects.get(child, {}).get("geometry", []) if g["lod"] == "2.2"), None)
        if solid is None:
            continue
        types = [s["type"] for s in solid["semantics"]["surfaces"]]
        for shell, values in zip(solid["boundaries"], solid["semantics"]["values"]):
            for face, value in zip(shell, values):
                rings = [vertices[ring] for ring in face]
                if types[value] == "GroundSurface":
                    footprints += _footprint(rings)
                else:
                    faces.append(rings)

    ground = attributes.get("b3_h_maaiveld")
    top = attributes.get("b3_h_dak_max")
    if not faces or not footprints:
        faces, footprints = [], []
        for geometry in item.get("geometry", []):
            for face in geometry["boundaries"]:
                footprints += _footprint([vertices[ring] for ring in face])
    if not footprints:
        return None
    if ground is None:
        ground = min(float(r[:, 1].min()) for f in faces for r in f) if faces else 0.0
    height = float(top - ground) if top is not None else DEFAULT_HEIGHT
    if faces:
        faces = [[ring - [0.0, ground, 0.0] for ring in rings] for rings in faces]
        height = max(float(rings[0][:, 1].max()) for rings in faces)
    else:
        faces = [f for p in footprints for f in _box_faces(p, max(height, 2.5))]
    return _Building(
        name, float(ground), int(attributes.get("oorspronkelijkbouwjaar") or 1975),
        sum(p.area for p in footprints), height, attributes.get("b3_bouwlagen") is not None,
        _is_mostly_flat(faces), faces, footprints)


def _is_mostly_flat(faces: list[list[np.ndarray]]) -> bool:
    """The roof type in 3D BAG is "slanted" for nearly all large halls, so measure it."""
    flat = sloped = 0.0
    for rings in faces:
        normal = _newell(rings[0])
        length = math.sqrt(normal @ normal)
        if length < 1e-4 or normal[1] / length < 0.1:
            continue
        if normal[1] / length > FLAT_ROOF_NORMAL:
            flat += normal[1]
        else:
            sloped += normal[1]
    return flat >= sloped


def _box_faces(footprint: Polygon, height: float) -> list[list[np.ndarray]]:
    """Walls and a flat roof for a building without a 3D model."""
    # Clockwise in (x, z) is counter clockwise seen from above, because z points south.
    shape = shapely.geometry.polygon.orient(footprint, -1.0)
    rings = [np.asarray(r.coords)[:-1, :2] for r in [shape.exterior, *shape.interiors]]
    faces = [[np.column_stack([r[:, 0], np.full(len(r), height), r[:, 1]]) for r in rings]]
    for ring in rings:
        for a, b in zip(ring, np.roll(ring, -1, axis=0)):
            faces.append([np.array([[a[0], 0, a[1]], [b[0], 0, b[1]], [b[0], height, b[1]], [a[0], height, a[1]]])])
    return faces


# --- Looks ----------------------------------------------------------------------------------

def _kind(building: _Building) -> str:
    if building.height < 3.4 or (building.area < 30 and building.height < 5.0):
        return "shed"
    if not building.has_floors:
        if building.is_flat and building.area > 400:
            return "industrial"
        if not building.is_flat and building.area > 200 and building.height < 12:
            return "barn"
    return "home"


def _group_rows(buildings: list[_Building]) -> list[int]:
    """Give touching buildings of the same year one group, so a terrace looks like one row."""
    parent = list(range(len(buildings)))

    def root(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    owner = [i for i, b in enumerate(buildings) for _ in b.footprints]
    shapes = np.array([p for b in buildings for p in b.footprints], dtype=object)
    for a, b in shapely.STRtree(shapes).query(shapes, predicate="dwithin", distance=0.2).T:
        i, j = owner[a], owner[b]
        if i < j and buildings[i].year == buildings[j].year:
            low, high = sorted((root(i), root(j)))
            parent[high] = low
    return [root(i) for i in range(len(buildings))]


def _pick(options: list, *key) -> tuple[float, float, float]:
    return options[zlib.crc32(repr(key).encode()) % len(options)]


def _colors(building: _Building, kind: str, place: tuple[int, int]):
    """Return the wall, roof tile and flat roof color."""
    year = building.year
    if kind == "barn":
        wall = _pick(BARN_WALLS, "barn", building.id)
    elif kind == "industrial":
        wall = _pick(INDUSTRIAL_WALLS, "industrial", building.id)
    else:
        bricks = BRICKS_OLD if year < 1945 else BRICKS_POSTWAR if year < 1980 else BRICKS_MODERN
        wall = _pick(bricks, "brick", place, year)
    tiles = TILES_OLD if year < 1970 else TILES_MODERN
    return wall, _pick(tiles, "tile", place, year), _pick(FLAT_ROOFS, "flat", place)


# --- Meshes ---------------------------------------------------------------------------------

def _assign_looks(buildings: list[_Building], groups: list[int], looks: dict[str, Look]) -> list[Look | None]:
    """Give every building its own look, or the look of a building in its row that has "row" set."""
    own = [looks.get(b.id.removeprefix(ID_PREFIX)) for b in buildings]
    rows: dict[int, Look] = {}
    for look, group in zip(own, groups):
        if look is not None and look.row:
            rows.setdefault(group, look)
    return [look if look is not None else rows.get(group) for look, group in zip(own, groups)]


def _build_chunks(buildings: list[_Building], looks: dict[str, Look] | None = None) -> dict:
    chunks: dict = defaultdict(lambda: defaultdict(_Surface))
    groups = _group_rows(buildings)
    centers = [_centroid(b.footprints) for b in buildings]
    assigned = _assign_looks(buildings, groups, looks or {})
    for building, group, center, look in zip(buildings, groups, centers, assigned):
        surfaces = chunks[chunk_of(*center)]
        place = (math.floor(centers[group][0] / 150), math.floor(centers[group][1] / 150))
        kind = _kind(building)
        wall, tile, flat = _colors(building, kind, place)
        alpha = {"home": KIND_HOME, "industrial": KIND_INDUSTRIAL}.get(kind, KIND_PLAIN)
        if look is None:
            for rings in building.faces:
                _add_face(surfaces, rings, (*wall, alpha), (*tile, 1.0), (*flat, 1.0))
            continue
        wall, tile, flat = look.wall_color or wall, look.roof_color or tile, look.flat_color or flat
        if look.wall == "metal":
            alpha = KIND_INDUSTRIAL
        elif look.windows is False:
            alpha = KIND_PLAIN
        elif look.changes_wall:
            alpha = KIND_HOME
        front = None
        if look.front is not None:
            front = (math.sin(math.radians(look.front)), -math.cos(math.radians(look.front)))
        for rings in building.faces:
            _add_face(surfaces, rings, (*wall, alpha), (*tile, 1.0), (*flat, 1.0),
                      look.style if alpha == KIND_HOME else look.style & 3,
                      ROOF_MATERIALS.get(look.roof or "tiles", 0.0), front)
    return {key: {name: s.merged() for name, s in surfaces.items()} for key, surfaces in chunks.items()}


def _newell(ring: np.ndarray) -> np.ndarray:
    following = np.concatenate([ring[1:], ring[:1]])
    a, b = ring - following, ring + following
    return np.array([a[:, 1] @ b[:, 2], a[:, 2] @ b[:, 0], a[:, 0] @ b[:, 1]])


def _triangulate(rings: list[np.ndarray], right: np.ndarray, up: np.ndarray) -> np.ndarray:
    points = np.concatenate(rings)
    if len(points) == 3:
        return np.array([[0, 1, 2]])
    flat = np.column_stack([points @ right, points @ up])
    if len(points) == 4:
        edges = np.roll(flat, -1, axis=0) - flat
        after = np.roll(edges, -1, axis=0)
        turns = edges[:, 0] * after[:, 1] - edges[:, 1] * after[:, 0]
        if (turns > 0).all() or (turns < 0).all():
            return np.array([[0, 1, 2], [0, 2, 3]])
    ends = np.cumsum([len(r) for r in rings]).astype(np.uint32)
    return np.asarray(earcut.triangulate_float64(flat, ends)).reshape(-1, 3)


def _add_face(surfaces, rings: list[np.ndarray], wall, tile, flat, style: int = 0, roof_style: float = 0.0,
              front: tuple[float, float] | None = None) -> None:
    rings = [r for r in rings if len(r) >= 3]
    if not rings:
        return
    normal = _newell(rings[0])
    length = math.sqrt(normal @ normal)
    if length < 1e-4:
        return
    normal = normal / length
    horizontal = math.hypot(normal[0], normal[2])
    right = np.array([normal[2], 0.0, -normal[0]]) / horizontal if horizontal > 1e-3 else np.array([1.0, 0.0, 0.0])
    up = np.cross(normal, right)
    triangles = _triangulate(rings, right, up)
    if len(triangles) == 0:
        return
    points = np.concatenate(rings)

    if abs(normal[1]) < 0.1:
        low = points[:, 1].min()
        along = points @ right
        along = along - along.min()
        tops = points[points[:, 1] > low + 0.3, 1]
        eave = float(tops.min()) if len(tops) else float(points[:, 1].max())
        if low < 0.6:
            points = points.copy()
            points[points[:, 1] < low + 0.05, 1] = WALL_FOOT
        width = along.max()
        if style:
            if front is not None and normal[0] * front[0] + normal[2] * front[1] < math.cos(math.radians(FRONT_ANGLE)):
                style &= ~sum(SHOP_FRONTS.values())
            width = width + STYLE_STEP * style
        surfaces["facade"].add(points, normal, np.column_stack([along, points[:, 1]]),
                               (width, max(eave, 0.0)), wall, triangles)
    elif normal[1] > FLAT_ROOF_NORMAL:
        surfaces["roof_flat"].add(points, normal, (0.0, 0.0), (0.0, 0.0), flat, triangles)
    else:
        along, slope = points @ right, points @ up
        surfaces["roof_tile"].add(points, normal, np.column_stack([along - along.min(), slope - slope.min()]),
                                  (roof_style, 0.0), tile, triangles)
