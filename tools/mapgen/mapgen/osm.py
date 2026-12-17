"""Loads the OSM extract and projects it to game coordinates (x east, z south)."""

from __future__ import annotations

import gzip
import json
from dataclasses import dataclass

import numpy as np
import shapely
from shapely.geometry import LineString, MultiPolygon, Point, Polygon

from .config import OSM_EXTRACT
from .projection import ORIGIN_RD, _TO_RD


@dataclass
class Feature:
    id: int
    tags: dict[str, str]
    shape: object
    # OSM node ids of a line, used to find junctions.
    refs: tuple[int, ...] = ()


@dataclass
class OsmData:
    nodes: list[Feature]
    lines: list[Feature]
    areas: list[Feature]


def _project(lats, lons) -> np.ndarray:
    east, north = _TO_RD.transform(np.asarray(lons), np.asarray(lats))
    return np.column_stack([np.asarray(east) - ORIGIN_RD[0], ORIGIN_RD[1] - np.asarray(north)])


def _ring(ring) -> np.ndarray:
    points = np.asarray(ring)
    return _project(points[:, 1], points[:, 0])


def load() -> OsmData:
    raw = json.loads(gzip.decompress(OSM_EXTRACT.read_bytes()))
    nodes = [Feature(n["id"], n["tags"], Point(_project([n["at"][0]], [n["at"][1]])[0])) for n in raw["nodes"]]
    lines = []
    for way in raw["lines"]:
        points = way["points"]
        coords = _project([p[1] for p in points], [p[2] for p in points])
        lines.append(Feature(way["id"], way["tags"], LineString(coords), tuple(p[0] for p in points)))
    areas = []
    for area in raw["areas"]:
        parts = [Polygon(_ring(rings[0]), [_ring(r) for r in rings[1:]]) for rings in area["rings"]]
        areas.append(Feature(area["id"], area["tags"], shapely.make_valid(MultiPolygon(parts))))
    return OsmData(nodes, lines, areas)
