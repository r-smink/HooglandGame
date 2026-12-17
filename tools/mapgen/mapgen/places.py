"""Finds recognizable spots on drivable roads, used as teleport targets. The first is the spawn."""

from __future__ import annotations

import math

import numpy as np
from shapely.geometry import Point

from .projection import wgs_to_game

# Distance kept from the ends of a road, where junctions are.
END_MARGIN = 12.0
DRIVABLE = {"primary", "secondary", "tertiary", "unclassified", "residential"}

# Name, street name (empty for any), target in WGS84, compass heading for roads with two directions.
WANTED = [
    ("Hoogland centrum", "", (52.19015, 5.38408), 0),
    ("Hamseweg", "Hamseweg", (52.1792, 5.3747), 0),
    ("Zeldert", "Zeldertseweg", (52.1998, 5.3614), 270),
    ("Nieuwland", "", (52.1990, 5.3800), 0),
    ("Schothorst", "", (52.1757, 5.3905), 90),
    ("Coelhorst", "Coelhorsterweg", (52.1837, 5.3479), 90),
    ("RWZI", "", (52.1739, 5.3499), 90),
    ("Eemdijk", "Neonweg", (52.1727, 5.3535), 300),
    ("Vliegerveld", "", (52.1819, 5.3889), 0),
    ("N199 noord", "Bunschoterstraat", (52.2010, 5.3658), 180),
    ("N199 zuid", "Bunschoterstraat", (52.1737, 5.3651), 0),
    ("Rondweg Noord", "Rondweg Noord", (52.1945, 5.3815), 90),
]


def find_places(osm, roads) -> list[dict]:
    """Return name, x, z and yaw for every place, in the right hand lane and facing along it."""
    church = next((a for a in osm.areas if a.tags.get("name") == "Sint-Martinuskerk"), None)
    places = []
    for name, street, (lat, lon), heading in WANTED:
        target = Point(wgs_to_game(lat, lon))
        if church is not None and name == "Hoogland centrum":
            target = church.shape.centroid
        kinds = DRIVABLE | {"service"} if name == "RWZI" else DRIVABLE
        # "N199" also has quiet parallel roads with the same street name.
        if name.startswith("N199"):
            kinds = {"primary"}
        options = [r for r in roads if r.kind in kinds and not r.is_bridge and not r.is_roundabout
                   and r.line.length > 2 * END_MARGIN and (not street or r.name == street)]
        if not options:
            raise ValueError(f"No road found for place {name}")
        road = min(options, key=lambda r: r.line.distance(target))
        along = min(max(road.line.project(target), END_MARGIN), road.line.length - END_MARGIN)
        before, after = (np.array(road.line.interpolate(along + step).coords[0]) for step in (-2.0, 2.0))
        direction = (after - before) / np.linalg.norm(after - before)
        wish = np.array([math.sin(math.radians(heading)), -math.cos(math.radians(heading))])
        if not road.oneway and direction @ wish < 0:
            direction = -direction
        at = np.array(road.line.interpolate(along).coords[0])
        if not road.oneway:
            at = at + np.array([-direction[1], direction[0]]) * road.width / 4
        places.append({
            "name": name, "x": round(float(at[0]), 2), "z": round(float(at[1]), 2),
            "yaw": round(math.atan2(-direction[0], -direction[1]), 4)})
    return places
