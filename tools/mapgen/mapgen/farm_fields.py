"""Generates the farmland of Hoogland-West: crop fields, pastures and the places to sell.

python -m mapgen.farm_fields [output file]

A field is a grid of 2 m cells, turned along the long side of the field. It is stored as runs of cells per row,
so the game needs no polygon work. All cells are free of water, roads, buildings, trees and barriers.
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
import shapely
from shapely import affinity
from shapely.geometry import Point

from . import addresses, buildings, landcover, osm, roads
from .config import ROOT
from .geometry import polygons, union

CELL = 2.0
OUTPUT = ROOT.parents[1] / "game" / "farm" / "data" / "fields.json"
POINTS = ROOT.parents[1] / "game" / "world" / "points.json"
# Everything west of this line is Hoogland-West.
EAST_LIMIT = -440.0
MIN_FIELD = 4000.0
# Distance in meters between crops and obstacles, so a whole cell stays clear.
CROP_MARGIN = 1.6
HEADLAND = 1.5
TREE_MARGIN = 2.5

# The fields of the farm, by OSM id. The name is used in the game and in tests.
OWN_FIELDS = {
    75426902: ("field_grass", "grass"), 1241954888: ("field_maize", "maize"), 75425652: ("field_grain", "grain"),
    1241954894: ("field_maize_west", "maize"), 1241954890: ("field_maize_north", "maize"),
}
FARM_PASTURE = 75425817
FARM_HERD = 8
HERD_DISTANCE = 190.0
# How far an animal may walk from its place.
ROAM = (2.5, 14.0)
TRACTOR_WIDTH = 2.6
SEED = 3828


class Land:
    """What fields have to stay clear of, with fast lookups."""

    def __init__(self) -> None:
        data = osm.load()
        self.features = data
        self.roads = roads.build_roads(data)
        water = polygons(landcover.Water(data, self.roads).shape)
        walls = [p.buffer(0.3) for p in buildings.Buildings().footprints]
        trees = [n.shape.buffer(TREE_MARGIN) for n in data.nodes
                 if n.tags.get("natural") == "tree" or n.tags.get("power") == "tower"]
        trees += [w.shape.buffer(TREE_MARGIN) for w in data.lines if w.tags.get("natural") == "tree_row"]
        barriers = [w.shape.buffer(0.5) for w in data.lines if w.tags.get("barrier") in landcover.BARRIERS]
        covered = [roads.footprint(road) for road in self.roads]
        # Layers before farmland are drawn over it, for example a yard or a patch of forest.
        for layer in landcover.build_layers(data):
            if layer.material == "farmland":
                break
            covered += polygons(layer.shape)
        self._solid = shapely.STRtree(water + walls + trees + barriers)
        self._covered = shapely.STRtree(covered)

    def solid_near(self, shape, distance: float = 0.0):
        """Water, walls, trees and fences near a shape, as one geometry."""
        return _collect(self._solid, shape, distance)

    def covered_near(self, shape, distance: float = 0.0):
        """Roads, paths, yards and other ground near a shape where nothing grows."""
        return _collect(self._covered, shape, distance)

    def clear(self, shape, margin: float):
        """The part of a shape that keeps its distance from all obstacles."""
        for blocked in (self.solid_near(shape, margin), self.covered_near(shape, margin)):
            if not blocked.is_empty:
                shape = shape.difference(blocked.buffer(margin, quad_segs=2))
        return shape


def _collect(tree: shapely.STRtree, shape, distance: float):
    found = tree.query(shape, predicate="dwithin", distance=distance)
    return union(list(tree.geometries[found]))


def _long_side(shape) -> float:
    """Angle of the long side of the smallest rectangle around a shape, in radians."""
    corners = np.asarray(shape.minimum_rotated_rectangle.exterior.coords)
    sides = np.diff(corners[:3], axis=0)
    along = sides[np.argmax(np.linalg.norm(sides, axis=1))]
    return math.atan2(along[1], along[0])


def make_field(shape) -> dict | None:
    """Divide a shape into cells. x and z are the corner of the grid, yaw turns it like a Godot node."""
    angle = _long_side(shape)
    middle = shape.centroid
    level = affinity.rotate(shape, -angle, origin=middle, use_radians=True)
    x0, z0, x1, z1 = level.bounds
    columns, rows = math.ceil((x1 - x0) / CELL), math.ceil((z1 - z0) / CELL)
    shapely.prepare(level)
    xs, zs = np.meshgrid(x0 + (np.arange(columns) + 0.5) * CELL, z0 + (np.arange(rows) + 0.5) * CELL)
    inside = shapely.contains_xy(level, xs, zs)
    runs, count = [], 0
    for row in inside:
        edges = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(int), [0]])))
        parts = []
        for start, end in zip(edges[::2], edges[1::2]):
            if end - start >= 3:
                parts += [int(start), int(end - start)]
                count += int(end - start)
        runs.append(parts)
    if count == 0:
        return None
    corner = affinity.rotate(Point(x0, z0), angle, origin=middle, use_radians=True)
    return {"x": round(corner.x, 3), "z": round(corner.y, 3), "yaw": round(-angle, 5),
            "columns": columns, "rows": rows, "cells": count, "runs": runs}


def cell_centers(field: dict) -> np.ndarray:
    """World positions of all cells of a field."""
    cells = [(start + i + 0.5, row + 0.5) for row, runs in enumerate(field["runs"])
             for start, length in zip(runs[::2], runs[1::2]) for i in range(length)]
    local = np.asarray(cells) * CELL
    c, s = math.cos(field["yaw"]), math.sin(field["yaw"])
    return np.column_stack([field["x"] + local[:, 0] * c + local[:, 1] * s,
                            field["z"] - local[:, 0] * s + local[:, 1] * c])


def build_fields(land: Land) -> list[dict]:
    result = []
    others = 0
    for area in sorted(land.features.areas, key=lambda a: a.id):
        own = OWN_FIELDS.get(area.id)
        if own is None:
            inside = shapely.clip_by_rect(area.shape, addresses.AREA[0] + 25, addresses.AREA[1] + 25,
                                          EAST_LIMIT, addresses.AREA[3] - 25)
            if area.tags.get("landuse") != "farmland" or inside.area < MIN_FIELD:
                continue
        shape = land.clear(area.shape if own else inside, CROP_MARGIN).buffer(-HEADLAND)
        parts = sorted(polygons(shape), key=lambda p: -p.area)
        if not parts or parts[0].area < MIN_FIELD * 0.5:
            continue
        field = make_field(parts[0])
        if field is None:
            continue
        if own:
            name, crop = own
        else:
            name, crop = f"field_{area.id}", "grain" if others % 3 == 2 else "maize"
            others += 1
        result.append({"name": name, "crop": crop, "own": own is not None, **field})
    return result


def build_herds(land: Land) -> list[dict]:
    """Herds in pastures that lie apart from each other. Every animal has a free circle to walk in."""
    random = np.random.default_rng(SEED)
    pastures = [a for a in land.features.areas if a.tags.get("landuse") == "meadow" and a.id not in OWN_FIELDS]
    pastures = [a for a in pastures if a.id == FARM_PASTURE or a.shape.area > 7000]
    order = random.permutation(len(pastures))
    pastures = sorted((pastures[i] for i in order), key=lambda a: a.id != FARM_PASTURE)
    herds, centers = [], []
    for area in pastures:
        is_farm = area.id == FARM_PASTURE
        shape = shapely.clip_by_rect(area.shape, addresses.AREA[0] + 30, addresses.AREA[1] + 30,
                                     EAST_LIMIT, addresses.AREA[3] - 30)
        parts = sorted(polygons(land.clear(shape, ROAM[0] + 1.2).buffer(-ROAM[0])), key=lambda p: -p.area)
        if not parts or parts[0].area < 1500:
            continue
        room = parts[0]
        shapely.prepare(room)
        if is_farm:
            at = Point(*json.loads(POINTS.read_text(encoding="utf8"))["meadow_cows"][:2])
            center = np.array([at.x, at.y])
        else:
            spot = room.representative_point()
            center = np.array([spot.x, spot.y])
        if any(np.linalg.norm(center - other) < HERD_DISTANCE for other in centers):
            continue
        number = len(herds)
        kind = "cow" if is_farm or number % 6 not in (3, 5) else "sheep" if number % 6 == 3 else "horse"
        wanted = FARM_HERD if is_farm else int(random.integers(2, 5) if kind == "horse" else random.integers(7, 15))
        animals: list[list[float]] = []
        for _ in range(600):
            if len(animals) == wanted:
                break
            x, z = center + random.normal(0.0, 13.0 if is_farm else 20.0, 2)
            if not shapely.contains_xy(room, x, z) or any(math.hypot(x - a[0], z - a[1]) < 4.5 for a in animals):
                continue
            roam = min(room.exterior.distance(Point(x, z)) + ROAM[0], ROAM[1])
            for hole in room.interiors:
                roam = min(roam, hole.distance(Point(x, z)) + ROAM[0])
            animals.append([round(float(x), 2), round(float(z), 2), round(float(roam), 1)])
        if len(animals) < 2:
            continue
        centers.append(center)
        herds.append({"name": "meadow_cows" if is_farm else f"herd_{area.id}", "kind": kind, "own": is_farm,
                      "breed": int(random.integers(0, 3)), "animals": animals})
    return herds


def reachable(land: Land, start: tuple[float, float]):
    """The land that a tractor can reach from a position without crossing water or walls."""
    x, z = start
    region = shapely.box(x - 750, z - 750, x + 750, z + 750)
    space = region.difference(land.solid_near(region).buffer(TRACTOR_WIDTH / 2, quad_segs=2))
    return next(p for p in polygons(space) if p.distance(Point(start)) < 0.5)


def find_stand(land: Land, near: tuple[float, float], size: float) -> list[float]:
    """Free ground beside the road for a small building. The yaw turns its front (-Z) to the road."""
    at = Point(near)
    lines = [r for r in land.roads if r.is_car and r.line.distance(at) < 120]
    for reach in np.arange(0.0, 60.0, 1.0):
        for angle in np.arange(0.0, math.tau, math.tau / 24):
            spot = Point(at.x + reach * math.cos(angle), at.y + reach * math.sin(angle))
            road = min(lines, key=lambda r: r.line.distance(spot))
            if not road.width / 2 + size + 0.8 <= road.line.distance(spot) <= road.width / 2 + size + 5.0:
                continue
            around = spot.buffer(size + 0.6)
            if not land.solid_near(around).is_empty or any(
                    roads.footprint(r).intersects(around) for r in land.roads if r.line.distance(spot) < 20):
                continue
            edge = road.line.interpolate(road.line.project(spot))
            return [round(spot.x, 2), round(spot.y, 2), round(math.atan2(spot.x - edge.x, spot.y - edge.y), 3)]
    raise ValueError(f"No free ground near {near}")


def build() -> dict:
    land = Land()
    points = json.loads(POINTS.read_text(encoding="utf8"))
    fields = build_fields(land)
    space = reachable(land, tuple(points["farm_tractor"][:2])).buffer(1.0)
    shapely.prepare(space)
    for field in fields:
        if field["own"]:
            cells = cell_centers(field)
            share = float(np.mean(shapely.contains_xy(space, cells[:, 0], cells[:, 1])))
            if share < 0.99:
                raise ValueError(f"{field['name']} cannot be reached by the tractor: {share:.0%}")
    return {
        "cell": CELL, "fields": fields, "herds": build_herds(land),
        "stands": {"coop": find_stand(land, tuple(points["coop"][:2]), 2.6),
                   "farm_milk_tank": find_stand(land, tuple(points["farm_milk_tank"][:2]), 1.5)},
    }


def main() -> None:
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT
    data = build()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(data, separators=(",", ":")), encoding="utf8", newline="\n")
    for field in data["fields"]:
        print(f"{field['name']:24} {field['crop']:6} {field['cells'] * CELL * CELL:8.0f} m2")
    animals = sum(len(herd["animals"]) for herd in data["herds"])
    print(f"{len(data['herds'])} herds with {animals} animals, stands {data['stands']}")


if __name__ == "__main__":
    main()
