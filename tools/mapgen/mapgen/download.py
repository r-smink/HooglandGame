"""Step 1: fetch open geodata and reduce it to the Hoogland area.

Raw files go to cache/, so the pipeline can run again offline.
"""

from __future__ import annotations

import gzip
import hashlib
import json
from pathlib import Path

import requests
from pyproj import Transformer

from .config import BBOX, CACHE_DIR, GEOFABRIK_URL, OSM_EXTRACT, TILE_INDEX_URL

LINE_KEYS = ("highway", "waterway", "barrier", "railway", "power")
AREA_KEYS = ("landuse", "leisure", "natural", "amenity", "highway", "area:highway", "man_made", "waterway", "place")
NODE_KEYS = (
    "highway", "natural", "power", "traffic_sign", "traffic_calming", "amenity",
    "place", "barrier", "crossing", "man_made",
)
# Margin in degrees, about 150 m, so objects at the edge stay complete.
MARGIN = 0.002


def fetch(url: str, target: Path, sha256: str | None = None) -> Path:
    if not target.exists():
        print(f"  downloading {target.name}")
        part = target.with_suffix(target.suffix + ".part")
        with requests.get(url, stream=True, timeout=120) as response:
            response.raise_for_status()
            with part.open("wb") as file:
                # Raw bytes: requests would unpack .gz files and break the checksum.
                for block in response.raw.stream(1 << 20, decode_content=False):
                    file.write(block)
        part.replace(target)
    if sha256 and hashlib.sha256(target.read_bytes()).hexdigest() != sha256:
        target.unlink()
        raise RuntimeError(f"Checksum mismatch for {target.name}, run again")
    return target


def download_buildings() -> list[Path]:
    """Download the 3D BAG tiles that touch the area."""
    folder = CACHE_DIR / "bag"
    folder.mkdir(parents=True, exist_ok=True)
    index_path = folder / "tiles.json"
    if not index_path.exists():
        to_rd = Transformer.from_crs("EPSG:4326", "EPSG:28992", always_xy=True)
        x0, y0 = to_rd.transform(BBOX[1], BBOX[0])
        x1, y1 = to_rd.transform(BBOX[3], BBOX[2])
        response = requests.get(TILE_INDEX_URL, timeout=120, params={
            "SERVICE": "WFS", "VERSION": "2.0.0", "REQUEST": "GetFeature",
            "OUTPUTFORMAT": "application/json", "TYPENAMES": "BAG3D:tiles",
            "BBOX": f"{x0},{y0},{x1},{y1},urn:ogc:def:crs:EPSG::28992",
        })
        response.raise_for_status()
        tiles = [f["properties"] for f in response.json()["features"]]
        index_path.write_text(json.dumps([
            {"url": t["cj_download"], "sha256": t["cj_sha256"]} for t in tiles]))
    tiles = json.loads(index_path.read_text())
    return [fetch(t["url"], folder / t["url"].rsplit("/", 1)[1], t["sha256"]) for t in tiles]


def extract_osm() -> None:
    """Write all useful OSM objects in the area to one small compressed file."""
    import osmium

    source = fetch(GEOFABRIK_URL, CACHE_DIR / "utrecht.osm.pbf")
    south, west, north, east = BBOX
    south, west, north, east = south - MARGIN, west - MARGIN, north + MARGIN, east + MARGIN

    def inside(lat: float, lon: float) -> bool:
        return south <= lat <= north and west <= lon <= east

    def wanted(tags, keys) -> bool:
        return any(key in tags for key in keys)

    nodes, lines, areas = [], [], []
    geojson = osmium.geom.GeoJSONFactory()
    for item in osmium.FileProcessor(str(source)).with_locations().with_areas():
        if item.is_node():
            if item.tags and inside(item.lat, item.lon) and wanted(item.tags, NODE_KEYS):
                nodes.append({"id": item.id, "tags": dict(item.tags), "at": [item.lat, item.lon]})
        elif item.is_way():
            if not wanted(item.tags, LINE_KEYS) and item.tags.get("natural") != "tree_row":
                continue
            points = [(n.ref, n.lat, n.lon) for n in item.nodes if n.location.valid()]
            if len(points) > 1 and any(inside(p[1], p[2]) for p in points):
                lines.append({"id": item.id, "tags": dict(item.tags), "points": points})
        elif item.is_area():
            if not wanted(item.tags, AREA_KEYS):
                continue
            if not any(inside(n.lat, n.lon) for ring in item.outer_rings() for n in ring):
                continue
            try:
                shape = json.loads(geojson.create_multipolygon(item))
            except RuntimeError as error:
                print(f"  skipped broken area {item.orig_id()}: {error}")
                continue
            areas.append({"id": item.orig_id(), "tags": dict(item.tags), "rings": shape["coordinates"]})

    OSM_EXTRACT.parent.mkdir(parents=True, exist_ok=True)
    payload = json.dumps({"nodes": nodes, "lines": lines, "areas": areas}, separators=(",", ":"), ensure_ascii=False)
    # A fixed mtime keeps the file identical when the data is identical.
    OSM_EXTRACT.write_bytes(gzip.compress(payload.encode("utf8"), mtime=0))
    print(f"  {len(nodes)} nodes, {len(lines)} lines, {len(areas)} areas")


def run(refresh: bool = False) -> None:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    if refresh or not OSM_EXTRACT.exists():
        extract_osm()
    download_buildings()
