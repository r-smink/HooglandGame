"""Looks of single buildings: overrides change that building only, everything else stays as it was."""

import hashlib
import json
import pickle

import numpy as np
import pytest
import shapely
from shapely.geometry import Polygon, box

from mapgen import buildings as module
from mapgen.config import BBOX, CACHE_DIR
from mapgen.projection import ORIGIN_RD

TILES = sorted((CACHE_DIR / "bag").glob("*.city.json.gz"))
needs_tiles = pytest.mark.skipif(not TILES, reason="3D BAG tiles are not downloaded")
RED, GREY, BLUE = (0.5, 0.1, 0.1), (0.2, 0.2, 0.2), (0.1, 0.1, 0.5)


def _house(name: str, x: float, year: int = 1960, width: float = 5.9) -> module._Building:
    """A box of 6 m high with a ridge roof, its front faces north (-z). Neighbours are 0.1 m apart."""
    shape = Polygon([(x, 0), (x + width, 0), (x + width, 8), (x, 8)])
    faces = [f for f in module._box_faces(shape, 6.0) if abs(module._newell(f[0])[1]) < 0.1]
    ridge = [(x, 9.0, 4.0), (x + width, 9.0, 4.0)]
    faces.append([np.array([(x, 6.0, 0.0), ridge[0], ridge[1], (x + width, 6.0, 0.0)])])
    faces.append([np.array([(x + width, 6.0, 8.0), ridge[1], ridge[0], (x, 6.0, 8.0)])])
    return module._Building(module.ID_PREFIX + name, 0.0, year, shape.area, 9.0, True, False, faces, [shape])


@pytest.fixture
def street() -> list[module._Building]:
    # Two houses of one terrace, a third house of the same year across a gap, and a later neighbour.
    return [_house("0001", 0.0), _house("0002", 6.0), _house("0003", 20.0), _house("0004", 12.0, 1995)]


def _parts(chunks: dict, x0: float, x1: float) -> dict[str, tuple[np.ndarray, ...]]:
    """The vertices of every surface between two x positions: points, uv2, color and normals."""
    found = {}
    for surfaces in chunks.values():
        for name, (points, normals, _, uv2, color, _) in surfaces.items():
            keep = (points[:, 0] > x0 - 0.01) & (points[:, 0] < x1 + 0.01)
            found[name] = (points[keep], uv2[keep], color[keep], normals[keep])
    return found


def _same(a: dict, b: dict) -> bool:
    return a.keys() == b.keys() and all(
        np.array_equal(x, y) for name in a for x, y in zip(a[name], b[name]))


def _write(tmp_path, buildings: list[dict], colors: dict | None = None):
    path = tmp_path / "looks.json"
    path.write_text(json.dumps({"colors": colors or {}, "buildings": buildings}), encoding="utf8")
    return path


def test_no_looks_keeps_the_year_based_pick(street):
    plain = module._build_chunks(street)
    assert _same(_parts(plain, -1, 99), _parts(module._build_chunks(street, {}), -1, 99))
    groups = module._group_rows(street)
    assert groups[0] == groups[1] and len(set(groups)) == 3
    for house, x in zip(street, (0.0, 6.0, 20.0, 12.0)):
        part = _parts(plain, x, x + 5.9)
        wall, tile, _ = module._colors(house, "home", (0, 0))
        assert np.allclose(part["facade"][2], (*wall, module.KIND_HOME))
        assert np.allclose(part["roof_tile"][2], (*tile, 1.0))
        assert part["facade"][1][:, 0].max() < module.STYLE_STEP
        assert not part["roof_tile"][1].any()


def test_look_changes_that_building_only(street):
    look = module.Look(wall="plaster", wall_color=BLUE, roof="thatch", roof_color=GREY, frames="dark")
    before = module._build_chunks(street)
    after = module._build_chunks(street, {"0003": look})
    assert _same(_parts(before, -1, 18.5), _parts(after, -1, 18.5))
    part = _parts(after, 20.0, 25.9)
    assert np.allclose(part["facade"][2], (*BLUE, module.KIND_HOME))
    assert np.allclose(part["roof_tile"][2], (*GREY, 1.0))
    assert set(np.floor(part["facade"][1][:, 0] / module.STYLE_STEP)) == {1 + module.DARK_FRAMES}
    assert set(part["roof_tile"][1][:, 0]) == {1.0}
    # The wall width that the shader reads back is the real width.
    assert set(np.round(part["facade"][1][:, 0] % module.STYLE_STEP, 3)) <= {5.9, 8.0}


def test_partial_look_keeps_the_other_defaults(street):
    before = _parts(module._build_chunks(street), 20.0, 25.9)
    after = _parts(module._build_chunks(street, {"0003": module.Look(roof_color=GREY)}), 20.0, 25.9)
    assert all(np.array_equal(x, y) for x, y in zip(before["facade"], after["facade"]))
    assert np.allclose(after["roof_tile"][2], (*GREY, 1.0))


def test_row_look_covers_the_terrace_and_own_entries_win(street):
    row = module.Look(wall="brick", wall_color=RED, row=True)
    chunks = module._build_chunks(street, {"0001": row, "0002": module.Look(wall_color=BLUE)})
    assert np.allclose(_parts(chunks, 0.0, 5.9)["facade"][2][:, :3], RED)
    assert np.allclose(_parts(chunks, 6.0, 11.9)["facade"][2][:, :3], BLUE)
    chunks = module._build_chunks(street, {"0001": row})
    assert np.allclose(_parts(chunks, 6.0, 11.9)["facade"][2][:, :3], RED)
    # The later neighbour touches the terrace but is not part of the row.
    assert _same(_parts(chunks, 12.0, 17.9), _parts(module._build_chunks(street), 12.0, 17.9))
    without_row = module._build_chunks(street, {"0001": module.Look(wall_color=RED)})
    assert _same(_parts(without_row, 6.0, 11.9), _parts(module._build_chunks(street), 6.0, 11.9))


def test_shop_front_is_only_on_the_walls_that_face_the_street(street):
    look = module.Look(shop_front="dark", front=0.0)
    _, uv2, _, normals = _parts(module._build_chunks(street, {"0003": look}), 19, 27)["facade"]
    styles = np.floor(uv2[:, 0] / module.STYLE_STEP)
    north, south = normals[:, 2] < -0.9, normals[:, 2] > 0.9
    assert north.any() and south.any()
    assert set(styles[north]) == {module.SHOP_FRONTS["dark"]}
    assert set(styles[~north]) == {0}
    everywhere = module.Look(shop_front="light")
    uv2 = _parts(module._build_chunks(street, {"0003": everywhere}), 19, 27)["facade"][1]
    assert set(np.floor(uv2[:, 0] / module.STYLE_STEP)) == {module.SHOP_FRONTS["light"]}


def test_closed_walls_and_metal_halls(street):
    closed = _parts(module._build_chunks(street, {"0003": module.Look(wall="plaster", windows=False)}), 20.0, 25.9)
    assert set(closed["facade"][2][:, 3]) == {module.KIND_PLAIN}
    assert set(np.floor(closed["facade"][1][:, 0] / module.STYLE_STEP)) == {1}
    metal = _parts(module._build_chunks(street, {"0003": module.Look(wall="metal")}), 20.0, 25.9)
    assert set(metal["facade"][2][:, 3]) == {module.KIND_INDUSTRIAL}
    assert metal["facade"][1][:, 0].max() < module.STYLE_STEP


def test_reading_the_file(tmp_path):
    path = _write(tmp_path, [
        {"id": module.ID_PREFIX + "0001", "wall": "wood", "wall_color": "dark", "roof_color": "#ff8000",
         "shop_front": "light", "front": 90, "row": True, "address": "note"},
        {"id": "0002"}], {"dark": "#000000"})
    looks = module.load_looks(path)
    assert looks["0001"] == module.Look(wall="wood", wall_color=(0.0, 0.0, 0.0), roof_color=(1.0, 128 / 255, 0.0),
                                        shop_front="light", front=90.0, row=True)
    assert looks["0001"].style == 2 + module.SHOP_FRONTS["light"]
    assert looks["0002"] == module.Look() and looks["0002"].style == 0
    assert module.load_looks(tmp_path / "missing.json") == {}


@pytest.mark.parametrize("item", [
    {"id": "1", "wall": "marble"}, {"id": "1", "roof": "slate"}, {"id": "1", "frames": "green"},
    {"id": "1", "shop_front": "red"}, {"id": "1", "wall_color": "unknown"}, {"id": "1", "roof_color": "#12345"}])
def test_mistakes_in_the_file_are_reported(tmp_path, item):
    with pytest.raises(ValueError, match="building 1"):
        module.load_looks(_write(tmp_path, [item]))
    with pytest.raises(ValueError, match="listed twice"):
        module.load_looks(_write(tmp_path, [{"id": "1"}, {"id": module.ID_PREFIX + "1"}]))


def test_the_looks_of_the_game_are_valid():
    looks = module.load_looks()
    assert looks, "tools/mapgen/data/building_looks.json is missing or empty"
    assert all(name.isdigit() and len(name) == 16 for name in looks)
    # The style must fit in the steps above the largest wall width.
    assert max(look.style for look in looks.values()) < 32
    text = module.LOOKS_FILE.read_text(encoding="utf8")
    assert "\u2013" not in text and "\u2014" not in text


@pytest.fixture(scope="module")
def town() -> list[module._Building]:
    return module._read_tiles(TILES)


@pytest.fixture(scope="module")
def plain_town(town) -> dict:
    return module._build_chunks(town, {})


@needs_tiles
def test_town_without_looks_equals_the_stored_result_of_the_old_code(plain_town):
    """The cache without looks keeps its old name, so a cache written before looks existed proves the default."""
    key = hashlib.sha256(repr((module.CACHE_VERSION, BBOX, ORIGIN_RD, [t.name for t in TILES])).encode()).hexdigest()
    cache = CACHE_DIR / f"buildings_{key[:12]}.pickle"
    if not cache.exists():
        pytest.skip("no stored result")
    stored = pickle.loads(cache.read_bytes())[3]
    assert stored.keys() == plain_town.keys()
    for chunk, surfaces in stored.items():
        assert surfaces.keys() == plain_town[chunk].keys()
        for name, arrays in surfaces.items():
            for old, new in zip(arrays, plain_town[chunk][name]):
                assert np.array_equal(old, new), (chunk, name)


@needs_tiles
def test_town_with_looks_differs_only_at_the_listed_buildings(town, plain_town):
    looks = module.load_looks()
    known = {b.id.removeprefix(module.ID_PREFIX) for b in town}
    assert not set(looks) - known, "buildings in building_looks.json that are not on the map"
    assigned = module._assign_looks(town, module._group_rows(town), looks)
    changed = [b for b, look in zip(town, assigned) if look is not None]
    assert len(looks) <= len(changed) < 400
    area = shapely.union_all([p.buffer(0.5) for b in changed for p in b.footprints])
    shapely.prepare(area)
    styled = module._build_chunks(town, looks)
    assert styled.keys() == plain_town.keys()
    touched = 0
    for chunk, surfaces in plain_town.items():
        assert surfaces.keys() == styled[chunk].keys()
        for name, old in surfaces.items():
            new = styled[chunk][name]
            for index in (0, 1, 2, 5):
                assert np.array_equal(old[index], new[index]), (chunk, name)
            differs = (old[3] != new[3]).any(axis=1) | (old[4] != new[4]).any(axis=1)
            touched += int(differs.sum())
            if differs.any():
                points = old[0][differs]
                assert shapely.contains_xy(area, points[:, 0], points[:, 2]).all(), (chunk, name)
            if name == "facade":
                assert set(np.unique(new[4][:, 3])) <= {0.0, 0.5, 1.0}
                assert new[3][:, 0].max() < 32 * module.STYLE_STEP
    assert touched > 1000
    bounds = box(*area.bounds)
    assert bounds.area < 2500 * 2500, "the looks belong to three streets in the village"
