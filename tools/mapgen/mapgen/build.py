"""Combines all pipeline steps into chunk files and global data for the game."""

from __future__ import annotations

import json
import shutil
import time
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import MultiPolygon, box

from . import buildings, export, landcover, minimap, osm, places, props, roads
from .config import BBOX, CHUNK_SIZE_M
from .geometry import Layer, Mesh, difference, intersection, polygons, union
from .projection import chunk_of, wgs_to_game

SKIRT_BOTTOM = -0.1
MARKING_HEIGHT = 0.012
CYCLE_LANE_HEIGHT = 0.008
# Closes hairline gaps between ground surfaces.
UNDERLAY_HEIGHT = -0.06


def _flat(shape) -> MultiPolygon:
    """Drop loose points and lines that clipping leaves behind."""
    return MultiPolygon(polygons(shape))


class Clipper:
    """Cuts pieces out of large geometries quickly."""

    def __init__(self, shape) -> None:
        self.parts = shape if isinstance(shape, list) else polygons(shape)
        self.tree = shapely.STRtree(self.parts)

    def clip(self, area) -> object:
        found = [self.parts[i] for i in self.tree.query(area, predicate="intersects")]
        return _flat(union([_flat(shapely.make_valid(shapely.clip_by_rect(p, *area.bounds))) for p in found]))

    def touching(self, area) -> list:
        """Return whole parts whose center lies in the area, so every part is used once."""
        x0, z0, x1, z1 = area.bounds
        result = []
        for index in self.tree.query(area, predicate="intersects"):
            point = self.parts[index].centroid
            if x0 <= point.x < x1 and z0 <= point.y < z1:
                result.append(self.parts[index])
        return result


def _log(text: str, start: float) -> None:
    print(f"[{time.time() - start:6.1f} s] {text}", flush=True)


def world_bounds() -> tuple[float, float, float, float]:
    south, west, north, east = BBOX
    corners = np.array([wgs_to_game(lat, lon) for lat in (south, north) for lon in (west, east)])
    return (*corners.min(axis=0), *corners.max(axis=0))


def all_chunks(bounds) -> list[tuple[int, int]]:
    first, last = chunk_of(bounds[0], bounds[1]), chunk_of(bounds[2], bounds[3])
    return [(cx, cz) for cz in range(first[1], last[1] + 1) for cx in range(first[0], last[0] + 1)]


def chunk_box(key: tuple[int, int]):
    x, z = key[0] * CHUNK_SIZE_M, key[1] * CHUNK_SIZE_M
    return box(x, z, x + CHUNK_SIZE_M, z + CHUNK_SIZE_M)


def build_ground(area, layers: list[tuple[Layer, Clipper]], road_count: int, water: Clipper,
                 meshes: dict[str, Mesh]) -> None:
    """Split a chunk into surfaces that never overlap. The first matching layer wins."""
    wet = water.clip(area)
    meshes["dirt"].add_flat(difference(area, wet), UNDERLAY_HEIGHT)
    remaining = area
    for index, (layer, clipper) in enumerate(layers):
        if index == road_count:
            # Roads go over water, everything after them does not.
            remaining = _flat(difference(remaining, wet))
        piece = _flat(intersection(clipper.clip(area), remaining))
        if piece.is_empty:
            continue
        meshes[layer.material].add_flat(piece, layer.height)
        if layer.height > 0.0:
            meshes["curb"].add_skirt(piece, layer.height, SKIRT_BOTTOM)
        remaining = _flat(difference(remaining, piece))
    meshes["grass"].add_flat(remaining, 0.0)


def run(work_dir: Path, game_dir: Path, only: list[tuple[int, int]] | None = None) -> None:
    start = time.time()
    data = osm.load()
    road_list = roads.build_roads(data)
    urban = landcover.urban_area(data)
    road_layers = roads.build_layers(road_list, urban)
    _log(f"{len(road_list)} roads", start)
    land_layers = landcover.build_layers(data)
    water = landcover.Water(data, road_list)
    barriers = landcover.Barriers(data, road_list)
    extras = landcover.build_extras(data, road_list, water)
    _log("land cover and water", start)
    houses = buildings.Buildings()
    _log(f"{len(houses.footprints)} buildings", start)

    junctions = roads.find_junctions(road_list)
    white, red = roads.build_markings(road_list, junctions, data)
    street_area = union([roads.footprint(r) for r in road_list if r.is_car or r.kind == "cycleway"])
    blocked = shapely.GeometryCollection([*polygons(street_area), *houses.footprints, *polygons(water.shape)])
    signs = roads.build_name_signs(road_list, junctions, blocked)
    _log(f"{len(signs)} sign posts, {len(white)} markings", start)
    placed_props = props.build_props(data, road_list, blocked, urban)
    _log("props", start)

    game_dir.mkdir(parents=True, exist_ok=True)
    bounds = world_bounds()
    chunks = all_chunks(bounds)
    image = minimap.render([*road_layers, *land_layers], water.shape, houses.footprints, game_dir / "minimap.png")
    (game_dir / "world.json").write_text(json.dumps({
        "bounds": [round(float(v), 2) for v in bounds], "chunks": chunks, "minimap": image,
        "places": places.find_places(data, road_list)}, ensure_ascii=False), encoding="utf8")
    (game_dir / "streets.json").write_text(
        json.dumps(roads.build_streets(road_list, data), ensure_ascii=False, separators=(",", ":")), encoding="utf8")
    _log("minimap and global data", start)

    layers = [(layer, Clipper(layer.shape)) for layer in [*road_layers, *land_layers]]
    water_clipper = Clipper(water.shape)
    white_clipper, red_clipper = Clipper(white), Clipper(red)
    signs_by_chunk = defaultdict(list)
    for sign in signs:
        signs_by_chunk[chunk_of(sign["x"], sign["z"])].append(sign)

    if only is None and work_dir.exists():
        shutil.rmtree(work_dir)
    work_dir.mkdir(parents=True, exist_ok=True)
    for count, key in enumerate(only or chunks, 1):
        area = chunk_box(key)
        meshes: dict[str, Mesh] = defaultdict(Mesh)
        build_ground(area, layers, len(road_layers), water_clipper, meshes)
        water.add_chunk(area, meshes)
        barriers.add_chunk(area, meshes)
        landcover.add_extras_chunk(extras, area, meshes)
        houses.add_chunk(key, meshes)
        for polygon in white_clipper.touching(area):
            meshes["marking_white"].add_flat(polygon, MARKING_HEIGHT)
        for polygon in red_clipper.touching(area):
            meshes["marking_red"].add_flat(polygon, CYCLE_LANE_HEIGHT)
        export.write_chunk(work_dir, key, {k: m for k, m in meshes.items() if m.parts},
                           placed_props.get(key, {}), signs_by_chunk.get(key, []))
        if count % 40 == 0:
            _log(f"{count} chunks", start)
    _log("done", start)
