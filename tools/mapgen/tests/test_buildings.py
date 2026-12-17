from collections import defaultdict

import numpy as np
import pytest
from shapely.geometry import Polygon

from mapgen import buildings as module
from mapgen.config import CACHE_DIR, CHUNK_SIZE_M
from mapgen.geometry import Mesh

needs_tiles = pytest.mark.skipif(
    not list((CACHE_DIR / "bag").glob("*.city.json.gz")), reason="3D BAG tiles are not downloaded")


@pytest.fixture(scope="module")
def town():
    return module.Buildings()


def _meshes(town, key):
    meshes = defaultdict(Mesh)
    town.add_chunk(key, meshes)
    return meshes


def test_box_fallback_faces_outwards():
    for rings in module._box_faces(Polygon([(0, 0), (4, 0), (4, 6), (0, 6)]), 3.0):
        outward = rings[0].mean(axis=0) - [2, 1.5, 3]
        assert module._newell(rings[0]) @ outward > 0


def test_face_with_hole_keeps_the_hole_open():
    surfaces = defaultdict(module._Surface)
    outer = np.array([[0, 3, 0], [0, 3, 10], [10, 3, 10], [10, 3, 0]], float)
    hole = np.array([[4, 3, 4], [6, 3, 4], [6, 3, 6], [4, 3, 6]], float)
    module._add_face(surfaces, [outer, hole], (1, 1, 1, 1), (1, 1, 1, 1), (1, 1, 1, 1))
    points, *_, triangles = surfaces["roof_flat"].merged()
    a, b, c = (points[triangles[:, i]] for i in range(3))
    assert np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() / 2 == pytest.approx(96)


@needs_tiles
def test_area_has_many_buildings_of_sane_height(town):
    assert town.count > 10000
    assert len(town.footprints) >= town.count
    homes = [h for h in town.heights if h > 5]
    assert 7 < np.median(homes) < 12
    assert max(town.heights) < 80


@needs_tiles
def test_mesh_values(town):
    for key in town.chunk_keys:
        for name, mesh in _meshes(town, key).items():
            assert name in {"facade", "roof_tile", "roof_flat"}
            points, normals, uv, uv2, color, triangles = mesh.arrays((0, 0))
            for array in (points, normals, uv, uv2, color):
                assert np.isfinite(array).all()
            assert triangles.min() >= 0 and triangles.max() < len(points)
            assert np.allclose(np.linalg.norm(normals, axis=1), 1, atol=1e-3)
            assert color.min() >= 0 and color.max() <= 1
            if name == "facade":
                assert set(np.unique(color[:, 3])) <= {0.0, 0.5, 1.0}
                assert (uv[:, 0] >= -1e-3).all() and (uv[:, 0] <= uv2[:, 0] + 1e-3).all()
                assert np.allclose(uv[:, 1], points[:, 1])


@needs_tiles
def test_walls_start_at_the_ground(town):
    lowest = []
    for key in town.chunk_keys:
        meshes = _meshes(town, key)
        if "facade" in meshes:
            lowest.append(meshes["facade"].arrays((0, 0))[0][:, 1].min())
    assert np.mean(np.isclose(lowest, module.WALL_FOOT, atol=0.01)) > 0.8
    assert min(lowest) > -5


@needs_tiles
def test_buildings_stay_near_their_chunk(town):
    for key in town.chunk_keys:
        for mesh in _meshes(town, key).values():
            points = mesh.arrays((key[0] * CHUNK_SIZE_M, key[1] * CHUNK_SIZE_M))[0]
            assert points[:, [0, 2]].mean() == pytest.approx(CHUNK_SIZE_M / 2, abs=CHUNK_SIZE_M)
