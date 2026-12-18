"""Writes the water of the map as polygons for the fishing: game/fishing/data/water.json.

Run from the repo root after the map changed:
    tools/mapgen/.venv/Scripts/python -X utf8 game/fishing/tools/export_water.py [output file]
Positions are game coordinates: x east, z south, in meters. Every ring is a flat list x0, z0, x1, z1, ...
The water lies on the left of every ring when it is walked in the order of the file.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from shapely.geometry.polygon import orient

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools" / "mapgen"))

from mapgen import landcover, locate  # noqa: E402

TOLERANCE = 0.2
MIN_AREA = 4.0


def ring_to_list(ring) -> list[float]:
    return [round(value, 1) for point in list(ring.coords)[:-1] for value in point]


def main() -> None:
    default = Path(__file__).resolve().parents[1] / "data" / "water.json"
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else default
    shapes = []
    for shape in locate.ground().water:
        shape = shape.simplify(TOLERANCE)
        if shape.is_empty or shape.geom_type != "Polygon" or shape.area < MIN_AREA:
            continue
        shape = orient(shape, 1.0)
        rings = [ring_to_list(shape.exterior)] + [ring_to_list(hole) for hole in shape.interiors if hole.length > 6.0]
        shapes.append({"area": round(shape.area), "rings": rings})
    data = {"level": landcover.WATER_LEVEL, "bank_slope": landcover.BANK_SLOPE, "bed": landcover.BED_LEVEL, "water": shapes}
    target.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    points = sum(len(ring) // 2 for shape in shapes for ring in shape["rings"])
    print(f"{len(shapes)} waters, {points} points, {target.stat().st_size // 1024} kB -> {target}")


if __name__ == "__main__":
    main()
