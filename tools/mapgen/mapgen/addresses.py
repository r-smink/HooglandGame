"""Downloads all addresses of the game area from the Dutch address register (BAG, PDOK WFS).

The whole area is fetched at once, so no single address is ever looked up at an outside service.
"""

from __future__ import annotations

import json

import requests

from .config import CACHE_DIR
from .projection import ORIGIN_RD

WFS_URL = "https://service.pdok.nl/lv/bag/wfs/v2_0"
PAGE = 1000
# Game area in meters around the origin: west, north, east, south.
AREA = (-2477, -1982, 2313, 2137)
STEP = 800


def _tiles():
    for x in range(AREA[0], AREA[2], STEP):
        for z in range(AREA[1], AREA[3], STEP):
            yield x, z, min(x + STEP, AREA[2]), min(z + STEP, AREA[3])


def load(refresh: bool = False) -> list[dict]:
    """Return street, number (with letter and addition), x, z, building id, use and floor area."""
    path = CACHE_DIR / "addresses.json"
    if path.exists() and not refresh:
        return json.loads(path.read_text(encoding="utf8"))
    found: dict[str, dict] = {}
    for x0, z0, x1, z1 in _tiles():
        bbox = (ORIGIN_RD[0] + x0, ORIGIN_RD[1] - z1, ORIGIN_RD[0] + x1, ORIGIN_RD[1] - z0)
        start = 0
        while True:
            response = requests.get(WFS_URL, timeout=90, params={
                "service": "WFS", "version": "2.0.0", "request": "GetFeature",
                "typeNames": "bag:verblijfsobject", "outputFormat": "application/json",
                "srsName": "EPSG:28992", "count": PAGE, "startIndex": start,
                "bbox": ",".join(f"{v:.1f}" for v in bbox) + ",EPSG:28992",
            })
            response.raise_for_status()
            features = response.json()["features"]
            for feature in features:
                p = feature["properties"]
                east, north = feature["geometry"]["coordinates"][:2]
                number = f"{p['huisnummer']}{p.get('huisletter') or ''}{'-' + p['toevoeging'] if p.get('toevoeging') else ''}"
                found[p["identificatie"]] = {
                    "street": p["openbare_ruimte"], "number": number, "x": round(east - ORIGIN_RD[0], 2),
                    "z": round(ORIGIN_RD[1] - north, 2), "building": p.get("pandidentificatie"),
                    "use": p.get("gebruiksdoel"), "area": p.get("oppervlakte"),
                }
            start += PAGE
            if len(features) < PAGE:
                break
    result = sorted(found.values(), key=lambda a: (a["street"], a["number"]))
    path.write_text(json.dumps(result, ensure_ascii=False), encoding="utf8")
    return result
