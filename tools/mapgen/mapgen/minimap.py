"""Draws the map image for the minimap and the pause map."""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from .config import BBOX
from .geometry import polygons
from .projection import wgs_to_game

# Drawn larger and scaled down, which smooths the edges.
OVERSAMPLE = 2

BACKGROUND = (30, 36, 33)
WATER = (52, 104, 150)
BUILDING = (58, 63, 64)
GREEN, FOREST, FIELD = (46, 76, 46), (38, 66, 40), (37, 50, 38)
COLORS = {
    "asphalt": (186, 190, 194), "concrete": (112, 116, 120), "klinker": (134, 139, 144),
    "parking": (84, 88, 92), "tiles": (74, 78, 80), "gravel": (92, 90, 80), "cycle_red": (124, 78, 70),
    "grass": GREEN, "turf": (56, 94, 54), "shrub_floor": FOREST, "forest_floor": FOREST,
    "meadow": FIELD, "farmland": (46, 50, 36), "garden": (38, 46, 38), "sand": (96, 90, 70),
    "ballast": (70, 66, 64),
}


def get_bounds() -> tuple[int, int, int, int]:
    """Return the image area in whole meters: x0, z0, x1, z1."""
    south, west, north, east = BBOX
    corners = [wgs_to_game(lat, lon) for lat in (south, north) for lon in (west, east)]
    xs, zs = zip(*corners)
    return math.floor(min(xs)), math.floor(min(zs)), math.ceil(max(xs)), math.ceil(max(zs))


def render(layers, water, footprints, path, bounds: tuple[int, int, int, int] | None = None) -> dict:
    """Draw the map, north up at 1 pixel per meter, and return its bounds for world.json.

    Earlier layers lie on top, water lies above land but below roads.
    """
    x0, z0, x1, z1 = bounds or get_bounds()
    size = (x1 - x0, z1 - z0)
    image = Image.new("RGB", (size[0] * OVERSAMPLE, size[1] * OVERSAMPLE), BACKGROUND)
    draw = ImageDraw.Draw(image)

    def to_pixels(ring):
        points = (np.asarray(ring.coords)[:, :2] - (x0, z0)) * OVERSAMPLE
        return [tuple(p) for p in points]

    def fill(shape, color) -> None:
        for polygon in polygons(shape):
            if not polygon.interiors:
                draw.polygon(to_pixels(polygon.exterior), fill=color)
                continue
            # Holes need a mask, so whatever lies below stays visible.
            left, top, right, bottom = polygon.bounds
            left = max(math.floor((left - x0) * OVERSAMPLE), 0)
            top = max(math.floor((top - z0) * OVERSAMPLE), 0)
            right = min(math.ceil((right - x0) * OVERSAMPLE) + 1, image.width)
            bottom = min(math.ceil((bottom - z0) * OVERSAMPLE) + 1, image.height)
            if right <= left or bottom <= top:
                continue
            mask = Image.new("1", (right - left, bottom - top))
            mask_draw = ImageDraw.Draw(mask)

            def shifted(ring):
                return [(x - left, y - top) for x, y in to_pixels(ring)]

            mask_draw.polygon(shifted(polygon.exterior), fill=1)
            for hole in polygon.interiors:
                mask_draw.polygon(shifted(hole), fill=0)
            image.paste(color, (left, top), mask)

    roads = {"asphalt", "concrete", "klinker", "gravel", "cycle_red", "tiles", "parking", "ballast"}
    land = [layer for layer in layers if layer.material not in roads]
    for layer in reversed(land):
        if layer.material in COLORS:
            fill(layer.shape, COLORS[layer.material])
    fill(water, WATER)
    for footprint in footprints:
        fill(footprint, BUILDING)
    for layer in reversed(layers):
        if layer.material in roads:
            fill(layer.shape, COLORS[layer.material])

    Path(path).parent.mkdir(parents=True, exist_ok=True)
    image.resize(size, Image.Resampling.BOX).save(path, optimize=True)
    return {"bounds": [x0, z0, x1, z1]}
