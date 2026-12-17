"""Conversion between WGS84, RD New (EPSG:28992) and game coordinates.

Game axes: +X is east, -Z is north, 1 unit is 1 meter.
"""

from __future__ import annotations

import math

from pyproj import Transformer

from .config import CHUNK_SIZE_M, ORIGIN_LAT, ORIGIN_LON

_TO_RD = Transformer.from_crs("EPSG:4326", "EPSG:28992", always_xy=True)
_TO_WGS = Transformer.from_crs("EPSG:28992", "EPSG:4326", always_xy=True)

ORIGIN_RD: tuple[float, float] = _TO_RD.transform(ORIGIN_LON, ORIGIN_LAT)


def wgs_to_game(lat: float, lon: float) -> tuple[float, float]:
    """Return the game (x, z) position of a WGS84 coordinate."""
    east, north = _TO_RD.transform(lon, lat)
    return east - ORIGIN_RD[0], ORIGIN_RD[1] - north


def game_to_wgs(x: float, z: float) -> tuple[float, float]:
    """Return the WGS84 (lat, lon) of a game position."""
    lon, lat = _TO_WGS.transform(ORIGIN_RD[0] + x, ORIGIN_RD[1] - z)
    return lat, lon


def chunk_of(x: float, z: float) -> tuple[int, int]:
    """Return the index of the chunk that contains a game position."""
    return math.floor(x / CHUNK_SIZE_M), math.floor(z / CHUNK_SIZE_M)
