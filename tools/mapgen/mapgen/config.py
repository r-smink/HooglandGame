"""Shared constants of the map pipeline."""

from pathlib import Path

# World origin in WGS84. This point is (0, 0, 0) in the game.
ORIGIN_LAT = 52.1872
ORIGIN_LON = 5.3762

# Map area in WGS84: south, west, north, east.
BBOX = (52.168, 5.340, 52.205, 5.410)

CHUNK_SIZE_M = 256.0

ROOT = Path(__file__).resolve().parents[1]
CACHE_DIR = ROOT / "cache"
# Small extract of OpenStreetMap that is kept in git, so builds are reproducible.
OSM_EXTRACT = ROOT / "data" / "osm_hoogland.json.gz"

GEOFABRIK_URL = "https://download.geofabrik.de/europe/netherlands/utrecht-latest.osm.pbf"
TILE_INDEX_URL = "https://data.3dbag.nl/api/BAG3D/wfs"
