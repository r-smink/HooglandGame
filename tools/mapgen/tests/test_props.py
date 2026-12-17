"""Props on small made up maps, so the tests stay fast and exact."""

from dataclasses import dataclass, field

import numpy as np
import pytest
from shapely.geometry import LineString, MultiPolygon, Point, box

from mapgen.osm import Feature, OsmData
from mapgen.props import SCATTER_CAP, build_props


@dataclass
class FakeRoad:
    line: LineString
    kind: str = "residential"
    width: float = 5.0
    refs: tuple = ()
    tags: dict = field(default_factory=dict)
    is_bridge: bool = False
    is_car: bool = True


def build(nodes=(), lines=(), areas=(), roads=(), urban=None):
    roads = list(roads)
    blocked = MultiPolygon([r.line.buffer(r.width / 2, cap_style="flat") for r in roads])
    result = build_props(OsmData(list(nodes), list(lines), list(areas)), roads, blocked, urban or box(-500, -500, 500, 500))
    merged = {}
    for props in result.values():
        for name, items in props.items():
            merged.setdefault(name, []).extend(items)
    return merged, blocked, result


# Travels north, so the right hand side is east (+x).
NORTH = FakeRoad(LineString([(10, 200), (10, 100), (10, 0)]), refs=(1, 2, 3))


def front(item) -> np.ndarray:
    return np.array([-np.sin(item[3]), -np.cos(item[3])])


def test_lamps_stand_beside_the_road_and_face_it():
    props, blocked, _ = build(roads=[NORTH])
    lamps = props["street_lamp"]
    assert 6 <= len(lamps) <= 7
    for lamp in lamps:
        assert blocked.distance(Point(lamp[0], lamp[2])) > 0.2
        assert front(lamp)[0] * (10 - lamp[0]) > 0
    assert len({np.sign(lamp[0] - 10) for lamp in lamps}) == 2, "Both sides are used"


def test_no_lamps_in_the_polder():
    props, _, _ = build(roads=[NORTH], urban=box(1000, 1000, 1100, 1100))
    assert "street_lamp" not in props


def test_traffic_light_is_on_the_right_and_faces_the_driver():
    node = Feature(2, {"highway": "traffic_signals"}, Point(10, 100))
    props, _, _ = build([node], roads=[NORTH])
    light = props["traffic_light"][0]
    assert light[0] > 12.5
    assert front(light) == pytest.approx([0, 1], abs=1e-2)


def test_scatter_avoids_blocked_ground_and_respects_cap():
    forest = Feature(7, {"landuse": "forest"}, MultiPolygon([box(0, 0, 250, 250)]))
    scrub = Feature(8, {"natural": "scrub"}, MultiPolygon([box(0, 0, 250, 250)]))
    props, blocked, result = build(areas=[forest, scrub], roads=[NORTH])
    items = [i for name in ("tree_a", "tree_b", "tree_c", "shrub") for i in props.get(name, [])]
    assert len(items) == SCATTER_CAP
    assert all(blocked.distance(Point(i[0], i[2])) > 0.5 for i in items)
    assert set(result) == {(0, 0)}


def test_result_is_deterministic():
    forest = Feature(7, {"landuse": "forest"}, MultiPolygon([box(0, 0, 90, 90)]))
    assert build(areas=[forest])[0] == build(areas=[forest])[0]


def test_bus_stop_mapped_on_the_road_moves_to_the_right_verge():
    node = Feature(9, {"highway": "bus_stop"}, Point(10, 50))
    props, _, _ = build([node], roads=[NORTH])
    stop = props["bus_stop"][0]
    assert stop[0] > 13
    assert front(stop) == pytest.approx([-1, 0], abs=1e-2)


def test_props_outside_the_map_are_dropped():
    node = Feature(1, {"natural": "tree"}, Point(9000, 0))
    assert build([node])[0] == {}
