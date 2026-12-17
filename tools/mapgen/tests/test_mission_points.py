"""Checks that every position in the mission and people data is usable."""

import json
from pathlib import Path

import pytest

from mapgen import locate
from mapgen.config import CACHE_DIR

GAME = Path(__file__).parents[3] / "game"
FILES = sorted([*GAME.glob("missions/data/*.json"), *GAME.glob("people/data/*.json"), GAME / "world/points.json"])


def _positions(value, path=""):
    if isinstance(value, dict):
        for key, item in value.items():
            yield from _positions(item, f"{path}/{item.get('id', key) if isinstance(item, dict) else key}")
    elif isinstance(value, list):
        if len(value) in (2, 3) and all(isinstance(v, (int, float)) for v in value):
            yield path, value
        else:
            for index, item in enumerate(value):
                name = item.get("id", index) if isinstance(item, dict) else index
                yield from _positions(item, f"{path}/{name}")


@pytest.mark.skipif(not (CACHE_DIR / "addresses.json").exists(), reason="map data is not downloaded")
@pytest.mark.parametrize("file", FILES, ids=lambda f: f.name)
def test_positions_are_free(file):
    ground = locate.ground()
    data = json.loads(file.read_text(encoding="utf8"))
    problems = [f"{path} {at}: {ground.problem(*at[:2])}" for path, at in _positions(data)
                if not path.endswith(("/look", "/color")) and ground.problem(*at[:2])]
    assert not problems, "\n".join(problems)
