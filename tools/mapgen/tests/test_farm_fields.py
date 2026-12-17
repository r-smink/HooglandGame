"""Checks the farm data in the game against the map: nothing grows or grazes in water, on roads or in buildings."""

import json
import math

import numpy as np
import pytest
import shapely

from mapgen.farm_fields import CELL, OUTPUT, OWN_FIELDS, POINTS, cell_centers
from mapgen.locate import ground


@pytest.fixture(scope="module")
def data() -> dict:
    return json.loads(OUTPUT.read_text(encoding="utf8"))


@pytest.fixture(scope="module")
def blocked() -> shapely.STRtree:
    g = ground()
    return shapely.STRtree([*g.walls, *g.water, *(line.buffer(width / 2) for _, width, line in g.roads)])


def test_cells_are_free(data, blocked):
    for field in data["fields"]:
        cells = cell_centers(field)
        assert len(cells) == field["cells"] > 300
        # A whole cell fits in this circle.
        hits = blocked.query(shapely.points(cells), predicate="dwithin", distance=CELL * math.sqrt(0.5))
        assert hits.size == 0, field["name"]


def test_fields_do_not_overlap(data):
    cells = np.vstack([cell_centers(field) for field in data["fields"]])
    pairs = shapely.STRtree(shapely.points(cells)).query(shapely.points(cells), predicate="dwithin", distance=CELL * 0.6)
    assert pairs.shape[1] == len(cells)


def test_own_fields_contain_their_point(data):
    points = json.loads(POINTS.read_text(encoding="utf8"))
    own = {field["name"]: field for field in data["fields"] if field["own"]}
    assert set(own) == {name for name, _ in OWN_FIELDS.values()}
    for name in ("field_grass", "field_maize", "field_grain"):
        distance = np.linalg.norm(cell_centers(own[name]) - points[name][:2], axis=1).min()
        assert distance < CELL, name


def test_animals_walk_on_free_ground(data, blocked):
    assert data["herds"][0]["name"] == "meadow_cows"
    for herd in data["herds"]:
        for x, z, roam in herd["animals"]:
            assert blocked.query(shapely.Point(x, z), predicate="dwithin", distance=roam).size == 0, herd["name"]


def test_stands_are_free(data, blocked):
    for x, z, _ in data["stands"].values():
        assert blocked.query(shapely.Point(x, z), predicate="dwithin", distance=1.5).size == 0
