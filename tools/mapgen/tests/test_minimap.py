import math
from types import SimpleNamespace

import numpy as np
import pytest
from PIL import Image
from shapely.geometry import LineString, Point, box

from mapgen import minimap, osm, places
from mapgen.geometry import Layer


def test_render_puts_layers_in_the_right_place_and_order(tmp_path):
    bounds = (-100, -50, 100, 50)
    layers = [
        Layer("asphalt", box(-100, -3, 100, 3)),
        Layer("forest_floor", box(0, 10, 50, 40)),
        Layer("meadow", box(-100, -50, 100, 50)),
    ]
    water = box(-60, -50, -40, 50)
    ring = Point(70, -30).buffer(12).difference(Point(70, -30).buffer(6))
    path = tmp_path / "map.png"
    assert minimap.render(layers, water, [ring], path, bounds) == {"bounds": list(bounds)}

    image = Image.open(path)
    assert image.size == (200, 100)

    def at(x, z):
        return image.getpixel((x + 100, z + 50))

    assert at(0, 0) == minimap.COLORS["asphalt"]
    assert at(-50, 0) == minimap.COLORS["asphalt"], "Roads are drawn over water"
    assert at(-50, 30) == minimap.WATER
    assert at(25, 25) == minimap.COLORS["forest_floor"], "Earlier layers are on top"
    assert at(80, 45) == minimap.COLORS["meadow"]
    assert at(79, -30) == minimap.BUILDING
    assert at(70, -30) == minimap.COLORS["meadow"], "Holes stay open"


def test_bounds_contain_the_origin():
    x0, z0, x1, z1 = minimap.get_bounds()
    assert x0 < -2000 < 2000 < x1
    assert z0 < -1900 < 2000 < z1


@pytest.fixture(scope="module")
def found():
    roads_module = pytest.importorskip("mapgen.roads")
    data = osm.load()
    roads = roads_module.build_roads(data)
    return roads, places.find_places(data, roads)


def test_places_lie_on_roads_inside_the_map(found):
    roads, result = found
    assert len(result) == 12
    assert result[0]["name"] == "Hoogland centrum"
    x0, z0, x1, z1 = minimap.get_bounds()
    for place in result:
        at = Point(place["x"], place["z"])
        assert x0 < at.x < x1 and z0 < at.y < z1
        nearest = min((r for r in roads if r.is_car), key=lambda r: r.line.distance(at))
        assert nearest.line.distance(at) <= nearest.width / 2, place["name"]


def test_places_face_along_the_road_in_the_right_lane():
    road = SimpleNamespace(kind="residential", name="Hamseweg", is_bridge=False, is_roundabout=False,
                           oneway=False, width=6.0, line=LineString([(0, 500), (0, -500)]))
    data = SimpleNamespace(areas=[])
    wanted = places.WANTED
    try:
        places.WANTED = [("Hamseweg", "Hamseweg", (52.1872, 5.3762), 180)]
        place = places.find_places(data, [road])[0]
    finally:
        places.WANTED = wanted
    # Driving south, the right hand lane is on the west side.
    assert abs(place["yaw"]) == pytest.approx(math.pi, abs=1e-3)
    assert place["x"] == pytest.approx(-1.5)
    assert np.isclose(place["z"], 0, atol=1)
