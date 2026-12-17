"""Finds and checks positions for missions, so nothing is placed in a wall or in the water.

python -m mapgen.locate street "Kerklaan"        free spots beside the road, every 40 m
python -m mapgen.locate address "Kerklaan" 12    front door spot and the road in front of it
python -m mapgen.locate near -1230 775 60        free spots, fields and roads within 60 m
python -m mapgen.locate check -1230 775          is this position free, and what is there
Positions are game coordinates: x east, z south, in meters.
"""

from __future__ import annotations

import pickle
import sys
from functools import lru_cache

import shapely
from shapely.geometry import Point

from . import addresses, buildings, landcover, osm, roads
from .config import CACHE_DIR, OSM_EXTRACT
from .geometry import polygons

CLEARANCE = 0.6
_LANDUSE = ("farmland", "meadow", "farmyard", "grass", "forest", "residential", "industrial", "retail")


class Ground:
    """Buildings, water, roads and fields, with fast lookups."""

    def __init__(self) -> None:
        data = osm.load()
        road_list = roads.build_roads(data)
        self.walls = list(buildings.Buildings().footprints)
        self.water = polygons(landcover.Water(data, road_list).shape)
        self.roads = [(r.name or r.kind, r.width, r.line) for r in road_list if r.is_car]
        self.fields = [(a.tags["landuse"], a.id, a.shape) for a in data.areas if a.tags.get("landuse") in _LANDUSE]

    def prepare(self) -> Ground:
        self.wall_tree = shapely.STRtree(self.walls)
        self.water_tree = shapely.STRtree(self.water)
        self.road_tree = shapely.STRtree([r[2] for r in self.roads])
        self.field_tree = shapely.STRtree([f[2] for f in self.fields])
        return self

    def problem(self, x: float, z: float, clearance: float = CLEARANCE) -> str | None:
        """Return why a position is unusable, or None when it is free."""
        at = Point(x, z)
        if len(self.wall_tree.query(at, predicate="dwithin", distance=clearance)):
            return "in or against a building"
        if len(self.water_tree.query(at, predicate="dwithin", distance=clearance)):
            return "in the water"
        x0, z0, x1, z1 = addresses.AREA
        if not (x0 + 20 < x < x1 - 20 and z0 + 20 < z < z1 - 20):
            return "outside the map"
        return None

    def road_at(self, x: float, z: float) -> tuple[str, float, tuple[float, float]]:
        """Return name, distance and nearest point of the closest car road."""
        at = Point(x, z)
        name, _, line = self.roads[self.road_tree.nearest(at)]
        spot = line.interpolate(line.project(at))
        return name, round(at.distance(spot), 1), (round(spot.x, 1), round(spot.y, 1))

    def fields_at(self, x: float, z: float, distance: float = 0.0) -> list[tuple[str, int, int]]:
        found = self.field_tree.query(Point(x, z), predicate="dwithin", distance=distance)
        return [(self.fields[i][0], self.fields[i][1], round(self.fields[i][2].area)) for i in found]


@lru_cache(maxsize=1)
def ground() -> Ground:
    path = CACHE_DIR / f"locate_{OSM_EXTRACT.stat().st_size}.pickle"
    if path.exists():
        return pickle.loads(path.read_bytes()).prepare()
    result = Ground()
    path.write_bytes(pickle.dumps(result))
    return result.prepare()


def street_spots(street: str, step: float = 40.0) -> list[tuple[float, float]]:
    g = ground()
    spots = []
    for name, width, line in g.roads:
        if name != street:
            continue
        side = line.parallel_offset(width * 0.5 + 1.0, "right")
        for part in getattr(side, "geoms", [side]):
            for i in range(int(part.length // step) + 1):
                p = part.interpolate(min(i * step + step * 0.5, part.length))
                if g.problem(p.x, p.y) is None:
                    spots.append((round(p.x, 1), round(p.y, 1)))
    return spots


def front_door(street: str, number: str) -> dict | None:
    """Return the door spot outside an address, the yaw facing the door and the road before it."""
    g = ground()
    match = next((a for a in addresses.load() if a["street"] == street and a["number"].upper() == number.upper()), None)
    if match is None:
        return None
    at = Point(match["x"], match["z"])
    walls = g.walls[g.wall_tree.nearest(at)]
    name, _, road = g.road_at(at.x, at.y)
    edge = walls.exterior.interpolate(walls.exterior.project(Point(road)))
    length = max(edge.distance(Point(road)), 0.01)
    out = ((road[0] - edge.x) / length, (road[1] - edge.y) / length)
    for gap in (1.2, 1.6, 2.2, 3.0):
        x, z = edge.x + out[0] * gap, edge.y + out[1] * gap
        if g.problem(x, z) is None:
            break
    return {"door": [round(edge.x, 2), round(edge.y, 2)], "spot": [round(x, 2), round(z, 2)],
            "free": g.problem(x, z) is None, "road": name, "road_at": road, "building": match["building"]}


def main() -> None:
    command, *rest = sys.argv[1:] or ["help"]
    g = ground() if command != "help" else None
    if command == "street":
        print(street_spots(rest[0]))
    elif command == "address":
        print(front_door(rest[0], rest[1]))
    elif command == "near":
        x, z, radius = (float(v) for v in rest)
        free = [(round(x + dx), round(z + dz)) for dx in range(-int(radius), int(radius) + 1, 10)
                for dz in range(-int(radius), int(radius) + 1, 10) if g.problem(x + dx, z + dz, 2.0) is None]
        print("free:", free[:80], "\nfields:", g.fields_at(x, z, radius), "\nroad:", g.road_at(x, z))
    elif command == "check":
        x, z = float(rest[0]), float(rest[1])
        print(g.problem(x, z) or "free", g.fields_at(x, z), g.road_at(x, z))
    else:
        print(__doc__)


if __name__ == "__main__":
    main()
