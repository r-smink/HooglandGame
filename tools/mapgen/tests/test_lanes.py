"""Checks the committed lane graph and parking spots against the map and the missions."""

import json
import math
from collections import defaultdict

import numpy as np
import pytest
import shapely

from mapgen import osm, roads
from mapgen.config import CACHE_DIR
from mapgen.lanes import (BODY, CAR_LENGTH, CAR_WIDTH, EXIT, KINDS, OUTPUT, ROUNDABOUT, SAME_AXIS, SIGNAL_REACH, WALK,
                          _is_near_edge, _outline, named_positions, unpack)
from mapgen.locate import ground

needs_map = pytest.mark.skipif(not (CACHE_DIR / "addresses.json").exists(), reason="map data is not downloaded")


@pytest.fixture(scope="module")
def data() -> dict:
    return json.loads(OUTPUT.read_text(encoding="utf8"))


@pytest.fixture(scope="module")
def lanes(data) -> list[np.ndarray]:
    return [unpack(lane[4:]) for lane in data["lanes"]]


@pytest.fixture(scope="module")
def links(data) -> list[np.ndarray]:
    return [unpack(link[4:]) for link in data["links"]]


@pytest.fixture(scope="module")
def road_list():
    return roads.build_roads(osm.load())


@pytest.fixture(scope="module")
def spots(data) -> list:
    result = []
    for x, z, yaw, _ in np.asarray(data["spots"]).reshape(-1, 4):
        heading = np.array([-math.sin(yaw / 1000), -math.cos(yaw / 1000)])
        result.append(_outline(np.array([x / 100, z / 100]), heading))
    return result


def test_size(data):
    assert len(data["lanes"]) > 3000
    assert len(data["spots"]) / 4 > 5000
    assert {lane[0] for lane in data["lanes"]} <= set(range(len(KINDS)))
    assert OUTPUT.stat().st_size < 2_000_000


def test_every_lane_goes_on(data, lanes):
    """No dead ends: a lane has a next one, or leaves the map at its edge."""
    for lane, points in zip(data["lanes"], lanes):
        assert lane[3] or lane[2] & EXIT
        if not lane[3]:
            assert _is_near_edge(points[-1])


def test_links_join_the_lanes(data, lanes, links):
    for index, (link, points) in enumerate(zip(data["links"], links)):
        source, target = link[:2]
        assert index in data["lanes"][source][3]
        assert np.linalg.norm(points[0] - lanes[source][-1]) < 0.1
        assert np.linalg.norm(points[-1] - lanes[target][0]) < 0.1
        for other in link[2] + link[3]:
            assert data["links"][other][0] != source
            assert index in data["links"][other][2] + data["links"][other][3]


def test_never_two_that_wait_for_each_other(data):
    for index, link in enumerate(data["links"]):
        assert not [other for other in link[2] if index in data["links"][other][2]]


def test_network_is_connected(data):
    """From nearly every lane a car can get to the rest of the map."""
    onward, back = defaultdict(list), defaultdict(list)
    for link in data["links"]:
        onward[link[0]].append(link[1])
        back[link[1]].append(link[0])

    def reach(start: int, steps: dict) -> set[int]:
        seen, todo = {start}, [start]
        while todo:
            for lane in steps[todo.pop()]:
                if lane not in seen:
                    seen.add(lane)
                    todo.append(lane)
        return seen

    largest = max((len(reach(start, onward) & reach(start, back)) for start in range(0, len(data["lanes"]), 500)))
    assert largest > 0.85 * len(data["lanes"])


@needs_map
def test_nothing_drives_through_buildings_or_water(lanes, links):
    g = ground()
    for points in [*lanes, *links]:
        line = shapely.LineString(points)
        assert not len(g.wall_tree.query(line, predicate="dwithin", distance=BODY - 0.1)), points[0]
        assert not len(g.water_tree.query(line, predicate="dwithin", distance=BODY - 0.1)), points[0]


def test_lanes_keep_to_the_right(lanes, data, road_list):
    """The middle of the road is on the left hand side, also in a one-way street it is never on the right."""
    cars = [r for r in road_list if r.is_car]
    tree = shapely.STRtree([r.line for r in cars])
    wrong = checked = 0
    for lane, points in zip(data["lanes"], lanes):
        line = shapely.LineString(points)
        if line.length < 25 or lane[2] & ROUNDABOUT:
            continue
        at = np.asarray(line.interpolate(0.5, normalized=True).coords[0])
        ahead = np.asarray(line.interpolate(line.length / 2 + 0.5).coords[0]) - at
        road = cars[tree.query_nearest(shapely.Point(at))[0]]
        spot = np.asarray(road.line.interpolate(road.line.project(shapely.Point(at))).coords[0])
        to_middle = spot - at
        checked += 1
        if np.linalg.norm(to_middle) > 0.4 and float(to_middle @ np.array([-ahead[1], ahead[0]])) > 0:
            wrong += 1
        assert np.linalg.norm(to_middle) < road.width / 2, at
    assert wrong <= 0.005 * checked


def test_one_way_roads_have_one_direction(data, lanes, road_list):
    one_way = [r for r in road_list if r.is_car and r.oneway]
    tree = shapely.STRtree([r.line for r in one_way])
    both = shapely.STRtree([r.line for r in road_list if r.is_car and not r.oneway])
    for points in lanes:
        line = shapely.LineString(points)
        if line.length < 15:
            continue
        middle = line.interpolate(0.5, normalized=True)
        if len(both.query(middle, predicate="dwithin", distance=6.0)):
            continue
        near = tree.query(middle, predicate="dwithin", distance=2.0)
        if len(near) != 1:
            continue
        road = one_way[near[0]].line
        ahead = line.interpolate(line.length / 2 + 1.0)
        assert road.project(ahead) > road.project(middle), middle


def test_roundabouts_turn_to_the_left(data, lanes):
    """Right-hand traffic goes counterclockwise, which is a negative turn with z to the south."""
    turns = []
    for lane, points in zip(data["lanes"], lanes):
        if lane[2] & ROUNDABOUT and len(points) > 2:
            a, b = points[1] - points[0], points[-1] - points[-2]
            turns.append(a[0] * b[1] - a[1] * b[0])
    assert len(turns) > 40
    assert np.mean(np.array(turns) < 0) > 0.85


def test_the_roundabout_goes_first(data):
    for index, link in enumerate(data["links"]):
        on_ring = data["lanes"][link[0]][2] & ROUNDABOUT
        for other in link[2]:
            assert not on_ring or data["lanes"][data["links"][other][0]][2] & ROUNDABOUT


@needs_map
def test_spots_are_free(spots, lanes, links):
    g = ground()
    solid = shapely.STRtree([*g.walls, *g.water])
    corridor = shapely.STRtree([shapely.LineString(p).buffer(BODY) for p in [*lanes, *links]])
    assert not len(solid.query(spots, predicate="intersects")[0])
    assert len(corridor.query(spots, predicate="intersects")[0]) <= 0.001 * len(spots)
    pairs = shapely.STRtree(spots).query(spots, predicate="intersects")
    assert pairs.shape[1] == len(spots), "Cars stand in each other"
    assert spots[0].area == pytest.approx(CAR_LENGTH * CAR_WIDTH)


def test_spots_keep_away_from_missions_and_the_pump(spots):
    """When this fails after a change in the missions, run python -m mapgen.lanes again."""
    tree = shapely.STRtree(spots)
    close = [(x, z) for x, z, distance in named_positions()
             if len(tree.query(shapely.Point(x, z), predicate="dwithin", distance=distance - 0.1))]
    assert not close


def test_spots_keep_away_from_junctions(spots, road_list):
    open_roads = [r for r in road_list if r.is_car and r.kind != "service"]
    centers = [shapely.Point(j.at) for j in roads.find_junctions(open_roads).values() if len(j.arms) >= 3
               and len({id(r) for _, r in j.arms}) >= 2 and all(r.is_car for _, r in j.arms)]
    assert not len(shapely.STRtree(spots).query(centers, predicate="dwithin", distance=8.0)[0])


# --- Traffic lights ---------------------------------------------------------------------------

def _heads(signal: list) -> list[list[int]]:
    return [signal[3][i:i + 7] for i in range(0, len(signal[3]), 7)]


def _pose_at(points: np.ndarray, distance: float) -> tuple[np.ndarray, np.ndarray]:
    line = shapely.LineString(points)
    a, b = (np.asarray(line.interpolate(min(max(distance + step, 0.0), line.length)).coords[0]) for step in (-0.5, 0.5))
    return np.asarray(line.interpolate(distance).coords[0]), (b - a) / np.linalg.norm(b - a)


def _paths(data: dict, lanes: list[np.ndarray], lane: int, guarded: set[int]) -> set[int]:
    """Links that a car can take from a stop line before it has left the junction."""
    found, todo = set(), [(lane, 0)]
    while todo:
        current, depth = todo.pop()
        for link in data["lanes"][current][3]:
            found.add(link)
            target = data["links"][link][1]
            short = shapely.LineString(lanes[target]).length < SIGNAL_REACH
            if depth < 3 and short and target not in guarded:
                todo.append((target, depth + 1))
    return found


def test_there_are_traffic_lights(data):
    assert len(data["signals"]) >= 15
    seen = [head[0] for signal in data["signals"] for head in _heads(signal)]
    assert len(seen) == len(set(seen)), "A lane has one stop line"
    assert len(seen) >= 50


def test_every_light_has_a_stop_line_before_the_junction(data, lanes):
    for signal in data["signals"]:
        for lane, stop, _, x, z, yaw, _ in _heads(signal):
            points = lanes[lane]
            length = shapely.LineString(points).length
            assert not data["lanes"][lane][2] & ROUNDABOUT
            assert 2.0 <= stop / 100 < length, lane
            at, ahead = _pose_at(points, stop / 100)
            # The pole stands beside the line on the right hand side and its lamps face the driver.
            offset = np.array([x, z]) / 100 - at
            assert 1.0 < float(offset @ np.array([-ahead[1], ahead[0]])) < 14.0, lane
            assert abs(float(offset @ ahead)) < 9.5, lane
            front = np.array([-math.sin(yaw / 1000), -math.cos(yaw / 1000)])
            assert float(front @ ahead) < -0.95, lane


def test_every_light_gets_green_and_people_get_time(data):
    for signal in data["signals"]:
        phases = signal[2]
        used = {head[2] for head in _heads(signal)}
        driving = {index for index, kind in enumerate(phases) if kind != WALK}
        assert used == driving, signal[:2]
        assert len(phases) >= 2, "A light that never turns red is no light"
        assert 0 in phases


def test_crossing_directions_are_never_green_together(data, lanes):
    """Lights of one phase only meet cars from the same or from the opposite direction."""
    checked = 0
    for signal in data["signals"]:
        heads = _heads(signal)
        guarded = {head[0] for head in heads}
        paths = {head[0]: _paths(data, lanes, head[0], guarded) for head in heads}
        ahead = {head[0]: _pose_at(lanes[head[0]], head[1] / 100)[1] for head in heads}
        for a in heads:
            for b in heads:
                if a[0] >= b[0]:
                    continue
                in_the_way = {other for link in paths[a[0]] for other in data["links"][link][2] + data["links"][link][3]}
                if not in_the_way & paths[b[0]]:
                    continue
                checked += 1
                along = abs(float(ahead[a[0]] @ ahead[b[0]]))
                if a[2] == b[2]:
                    assert along > SAME_AXIS - 0.01, (signal[:2], a[0], b[0])
    assert checked > 20


def test_lights_of_two_junctions_do_not_share_a_lane(data, lanes):
    """A car that got green does not meet a second stop line of the same junction."""
    for signal in data["signals"]:
        guarded = {head[0] for head in _heads(signal)}
        for lane in guarded:
            for link in data["lanes"][lane][3]:
                assert data["links"][link][1] not in guarded, lane
