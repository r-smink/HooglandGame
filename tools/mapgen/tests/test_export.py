import numpy as np
from shapely.geometry import box

from mapgen.export import read_chunk, write_chunk
from mapgen.geometry import Mesh


def _flat(shape, height=0.0, color=None):
    mesh = Mesh()
    mesh.add_flat(shape, height, color)
    return mesh


def test_round_trip_is_relative_to_chunk(tmp_path):
    meshes = {"grass": _flat(box(-256, 256, -10, 512)), "asphalt": _flat(box(-10, 256, 0, 512), 0.5), "water": Mesh()}
    props = {"tree_a": [[-200.0, 0.0, 300.0, 1.5, 1.1]], "bench": []}
    signs = [{"x": -100.0, "z": 260.0, "boards": [{"text": "Café-straat", "yaw": 0.5}]}]
    write_chunk(tmp_path, (-1, 1), meshes, props, signs)
    header, arrays = read_chunk(tmp_path, (-1, 1))

    assert set(header["surfaces"]) == {"grass", "asphalt"}
    assert header["props"] == {"tree_a": [[56.0, 0.0, 44.0, 1.5, 1.1]]}
    assert header["signs"] == [{"x": 156.0, "z": 4.0, "boards": [{"text": "Café-straat", "yaw": 0.5}]}]
    points = arrays["asphalt"]["points"]
    np.testing.assert_allclose([points.min(0), points.max(0)], [[246, 0.5, 0], [256, 0.5, 256]], atol=1e-4)
    np.testing.assert_allclose(arrays["grass"]["normals"], [[0, 1, 0]] * 4)
    np.testing.assert_allclose(arrays["grass"]["color"], 1.0)
    assert arrays["grass"]["triangles"].max() == 3


def test_offsets_match_the_file_size(tmp_path):
    write_chunk(tmp_path, (0, 0), {"grass": _flat(box(0, 0, 1, 1)), "sand": _flat(box(1, 0, 2, 1))}, {}, [])
    header, _ = read_chunk(tmp_path, (0, 0))
    end = max(s["offset"] + s["vertices"] * 14 * 4 + s["indices"] * 4 for s in header["surfaces"].values())
    assert end == (tmp_path / "chunk_0_0.bin").stat().st_size
