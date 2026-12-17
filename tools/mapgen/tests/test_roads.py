from collections import defaultdict

import pytest
import shapely
from shapely.geometry import Point, box

from mapgen import osm as osm_module
from mapgen import roads as r
from mapgen.geometry import union


@pytest.fixture(scope="module")
def osm():
    return osm_module.load()


@pytest.fixture(scope="module")
def roads(osm):
    return r.build_roads(osm)


@pytest.fixture(scope="module")
def junctions(roads):
    return r.find_junctions(roads)


@pytest.fixture(scope="module")
def blocked(roads):
    return union([r.footprint(road) for road in roads if road.is_car or road.kind == "cycleway"])


@pytest.fixture(scope="module")
def signs(roads, junctions, blocked):
    return r.build_name_signs(roads, junctions, blocked)


@pytest.mark.parametrize("name, shortest", [
    ("Bunschoterstraat", 2500), ("Rondweg Noord", 1500), ("Hamseweg", 1000),
    ("Zevenhuizerstraat", 700), ("Bieshaarlaan", 400), ("Waterdreef", 400)])
def test_main_streets_exist(roads, name, shortest):
    length = sum(road.line.length for road in roads if road.name == name and road.is_car)
    assert shortest < length < 20000


def test_road_values_are_sane(roads):
    assert len(roads) > 4000
    for road in roads:
        assert 1.0 <= road.width <= 18.0, road.id
        assert road.lanes >= 1


def test_every_street_has_a_sign(roads, signs):
    named = {road.name for road in roads if r._can_have_sign(road)}
    signed = {board["text"] for sign in signs for board in sign["boards"]}
    missing = named - signed
    print("streets without sign:", sorted(missing))
    assert len(missing) <= 0.01 * len(named)


def test_sign_posts_stand_beside_the_road(signs, blocked):
    shapely.prepare(blocked)
    assert not [s for s in signs if blocked.intersects(Point(s["x"], s["z"]))]


def test_car_network_is_connected(roads):
    parent: dict[int, int] = {}

    def find(a):
        while parent.setdefault(a, a) != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    cars = [road for road in roads if road.is_car]
    for road in cars:
        for a, b in zip(road.refs, road.refs[1:]):
            parent[find(a)] = find(b)
    sizes = defaultdict(float)
    for road in cars:
        sizes[find(road.refs[0])] += road.line.length
    assert max(sizes.values()) > 0.9 * sum(sizes.values())


def test_layers_and_markings(roads, junctions, osm):
    urban = box(-400, -400, 400, 400)
    layers = r.build_layers(roads, urban)
    assert layers[0].material == "asphalt"
    assert {"klinker", "cycle_red", "tiles"} <= {layer.material for layer in layers}
    assert all(layer.height == r.SIDEWALK_HEIGHT for layer in layers if layer.material == "tiles")
    white, red = r.build_markings(roads, junctions, osm)
    assert len(white) > 2000
    assert red
    # Markings must lie on pavement.
    paved = union([layer.shape for layer in layers]).buffer(0.1)
    shapely.prepare(paved)
    outside = [p for p in white + red if not paved.covers(p)]
    assert len(outside) < 0.02 * len(white + red)


def test_streets_for_the_game(roads, osm):
    data = r.build_streets(roads, osm)
    assert any(s["name"] == "Hamseweg" for s in data["streets"])
    assert {"Hoogland", "Nieuwland"} <= {d["name"] for d in data["districts"]}


@pytest.mark.parametrize("end", [(0, 0), (0, 6)])
def test_sidewalk_does_not_fill_a_loop(end):
    line = shapely.LineString([(0, 0), (60, 0), (60, 60), (0, 60), end])
    for side in (1, -1):
        assert r._side_strip(line, side * 4.0, 4).area < 1200
