"""Writes and reads chunk files, see docs/WORLD_FORMAT.md."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np

from .config import CHUNK_SIZE_M
from .geometry import Mesh

# Name and values per vertex, in file order.
VERTEX_FIELDS = (("points", 3), ("normals", 3), ("uv", 2), ("uv2", 2), ("color", 4))


def chunk_name(key: tuple[int, int]) -> str:
    return f"chunk_{key[0]}_{key[1]}"


def chunk_origin(key: tuple[int, int]) -> tuple[float, float]:
    return key[0] * CHUNK_SIZE_M, key[1] * CHUNK_SIZE_M


def write_chunk(
    folder: Path,
    key: tuple[int, int],
    meshes: dict[str, Mesh],
    props: dict[str, list[list[float]]],
    signs: list[dict],
) -> None:
    """Write one chunk. All input is in world coordinates, the files are relative to the chunk."""
    folder.mkdir(parents=True, exist_ok=True)
    x0, z0 = chunk_origin(key)
    surfaces, blocks, offset = {}, [], 0
    for material in sorted(meshes):
        if meshes[material].count == 0:
            continue
        arrays = meshes[material].arrays((x0, z0))
        surfaces[material] = {"vertices": len(arrays[0]), "indices": int(arrays[-1].size), "offset": offset}
        for array in arrays:
            blocks.append(array.tobytes())
            offset += len(blocks[-1])
    header = {
        "surfaces": surfaces,
        "props": {
            name: [[round(float(x) - x0, 3), round(float(y), 3), round(float(z) - z0, 3),
                    round(float(yaw), 4), round(float(scale), 3)] for x, y, z, yaw, scale in items]
            for name, items in sorted(props.items()) if items
        },
        "signs": [{**sign, "x": round(sign["x"] - x0, 3), "z": round(sign["z"] - z0, 3)} for sign in signs],
    }
    name = chunk_name(key)
    (folder / f"{name}.bin").write_bytes(b"".join(blocks))
    (folder / f"{name}.json").write_text(
        json.dumps(header, ensure_ascii=False, separators=(",", ":")), encoding="utf8")


def read_chunk(folder: Path, key: tuple[int, int]) -> tuple[dict, dict[str, dict[str, np.ndarray]]]:
    """Return the header and the arrays per material, for tests and checks."""
    name = chunk_name(key)
    header = json.loads((folder / f"{name}.json").read_text(encoding="utf8"))
    data = (folder / f"{name}.bin").read_bytes()
    result = {}
    for material, info in header["surfaces"].items():
        offset, arrays = info["offset"], {}
        for field, width in VERTEX_FIELDS:
            count = info["vertices"] * width
            arrays[field] = np.frombuffer(data, "<f4", count, offset).reshape(-1, width)
            offset += count * 4
        arrays["triangles"] = np.frombuffer(data, "<i4", info["indices"], offset).reshape(-1, 3)
        result[material] = arrays
    return header, result
