"""Checks the walking network in the game against the map: nobody walks through a wall, a hedge or the water."""

import json
from collections import defaultdict

import numpy as np
import pytest
import shapely

from mapgen import landcover, osm, roads
from mapgen.farm_fields import POINTS
from mapgen.locate import ground
from mapgen.walkways import MAX_LINK, OUTPUT


class Network:
    def __init__(self) -> None:
        data = json.loads(OUTPUT.read_text(encoding="utf8"))
        self.points = np.array(data["points"]).reshape(-1, 2) / 10
        self.links = np.array(data["links"]).reshape(-1, 2)
        self.activity = np.array([int(v) for v in data["activity"]])
        self.is_crossing = np.zeros(len(self.links), bool)
        self.is_crossing[data["crossings"]] = True
        self.ends = self.points[self.links]
        self.lengths = np.linalg.norm(self.ends[:, 0] - self.ends[:, 1], axis=1)
        self.lines = shapely.linestrings(self.ends)


@pytest.fixture(scope="module")
def net() -> Network:
    return Network()


@pytest.fixture(scope="module")
def land():
    data = osm.load()
    return data, roads.build_roads(data)


def test_links_are_sound(net):
    assert len(net.activity) == len(net.points)
    assert net.links.min() == 0 and net.links.max() == len(net.points) - 1
    assert (net.links[:, 0] < net.links[:, 1]).all()
    assert len(np.unique(net.links, axis=0)) == len(net.links)
    assert 0.0 < net.lengths.min() and net.lengths.max() < MAX_LINK + 0.5


def test_no_link_goes_through_a_building(net):
    tree = shapely.STRtree(ground().walls)
    assert tree.query(net.lines, predicate="dwithin", distance=0.4).shape[1] == 0


def test_no_link_goes_through_water(net, land):
    bridges = shapely.union_all([roads.footprint(r) for r in land[1] if r.is_bridge])
    tree = shapely.STRtree(ground().water)
    wet = np.unique(tree.query(net.lines, predicate="dwithin", distance=0.3)[0])
    # Over a bridge there may be water below.
    assert all(bridges.intersects(net.lines[i]) for i in wet)
    dry = shapely.difference(net.lines[wet], bridges)
    assert tree.query(dry, predicate="intersects").shape[1] == 0


def test_no_link_goes_through_a_hedge_or_fence(net, land):
    barriers = [s for strips in landcover.Barriers(*land)._strips for s in strips.shapes]
    assert shapely.STRtree(barriers).query(net.lines, predicate="dwithin", distance=0.25).shape[1] == 0


def test_only_crossings_are_on_a_car_road(net, land):
    streets = [roads.footprint(r).buffer(-0.3) for r in land[1] if r.is_car and r.kind != "living_street"]
    middles = shapely.line_interpolate_point(net.lines, 0.5, normalized=True)
    hits = np.unique(shapely.STRtree(streets).query(middles, predicate="within")[0])
    assert net.is_crossing[hits].mean() > 0.97
    assert 3000 < net.is_crossing.sum() < 0.25 * len(net.links)


def test_most_of_the_network_is_connected(net):
    links = defaultdict(list)
    for (a, b), length in zip(net.links.tolist(), net.lengths):
        links[a].append((b, length))
        links[b].append((a, length))
    seen: set[int] = set()
    largest = 0.0
    for start in links:
        if start in seen:
            continue
        seen.add(start)
        todo, total = [start], 0.0
        while todo:
            for other, length in links[todo.pop()]:
                total += length / 2
                if other not in seen:
                    seen.add(other)
                    todo.append(other)
        largest = max(largest, total)
    assert largest > 0.8 * net.lengths.sum()


def test_village_is_busy_and_fields_are_quiet(net):
    points = json.loads(POINTS.read_text(encoding="utf8"))

    def nearby(name: str) -> np.ndarray:
        return np.linalg.norm(net.points - points[name][:2], axis=1) < 110

    for name in ("centrum", "supermarket_door", "door_rodel", "door_smink_koop", "door_smink_bik", "door_vanleeuwen"):
        near = nearby(name)
        assert near.sum() > 80, name
        assert net.activity[near].mean() > 2.0, name
    for name in ("farm_yard", "field_maize", "coop"):
        near = nearby(name)
        assert near.sum() < 60 or net.activity[near].mean() < 1.0, name
