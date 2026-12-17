from collections import defaultdict

import numpy as np
import pytest
import shapely
from shapely.geometry import Point, box

from mapgen import landcover, osm
from mapgen.geometry import Mesh
from mapgen.projection import wgs_to_game
from mapgen.roads import build_roads, footprint

SIZE = 256


@pytest.fixture(scope="module")
def data():
    return osm.load()


@pytest.fixture(scope="module")
def roads(data):
    return build_roads(data)


@pytest.fixture(scope="module")
def water(data, roads):
    return landcover.Water(data, roads)


def chunk(source, cx, cz):
    meshes = defaultdict(Mesh)
    source.add_chunk(box(cx * SIZE, cz * SIZE, (cx + 1) * SIZE, (cz + 1) * SIZE), meshes)
    return meshes


def points_of(mesh):
    return np.vstack([part[0] for part in mesh.parts])


def named_line(data, name):
    return shapely.union_all([f.shape for f in data.lines if f.tags.get("name") == name])


def test_eem_is_water(data, water):
    river = named_line(data, "Eem").intersection(box(-2300, 700, 400, 2400))
    covered = river.intersection(water.shape).length / river.length
    assert river.length > 2000 and covered > 0.95


def test_male_wetering_is_water(data, water):
    stream = named_line(data, "Male Wetering").intersection(box(-2000, -800, 600, 900))
    assert stream.length > 1000
    assert stream.intersection(water.shape.buffer(1)).length / stream.length > 0.8


def test_treatment_plant_has_round_basins(water):
    x, z = wgs_to_game(52.1742, 5.3483)
    assert water.shape.intersection(Point(x, z).buffer(350)).area > 10000


def test_banks_can_be_climbed(water):
    steep = total = 0.0
    for cx, cz in ((-6, 3), (-3, -1), (-8, 5), (1, -6), (0, 0)):
        mesh = chunk(water, cx, cz)["dirt"]
        if not mesh.parts:
            continue
        points, normals, *_, triangles = mesh.arrays((cx * SIZE, cz * SIZE))
        a, b, c = (points[triangles[:, i]] for i in range(3))
        area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
        slope = np.degrees(np.arccos(np.clip(normals[triangles[:, 0], 1], -1, 1)))
        total += area.sum()
        steep += area[slope > 50].sum()
    assert total > 1000
    assert steep / total < 0.01


def test_heights_stay_between_bed_and_ground(water):
    heights = points_of(chunk(water, -7, 4)["dirt"])[:, 1]
    assert heights.min() == pytest.approx(landcover.BED_LEVEL, abs=1e-6)
    assert heights.max() <= 1e-6


def test_neighbouring_chunks_agree_at_the_border(water):
    checked = 0
    for cx in range(-9, 4):
        for cz in (3, 4, 5):
            border = (cx + 1) * SIZE
            sides = []
            for index in (cx, cx + 1):
                mesh = chunk(water, index, cz).get("dirt")
                points = points_of(mesh) if mesh and mesh.parts else np.empty((0, 3))
                points = points[np.abs(points[:, 0] - border) < 1e-6]
                # Points at ground level cannot open a gap.
                sides.append(points[points[:, 1] < -0.02][:, 1:])
            for these, others in (sides, sides[::-1]):
                for point in these:
                    assert len(others) and np.abs(others - point).max(axis=1).min() < 0.02
            checked += len(sides[0])
    assert checked > 50


def test_roads_without_bridge_are_dry(roads, water):
    wet = [r.id for r in roads if not r.is_bridge and water.shape.intersection(footprint(r)).area > 0.5]
    assert wet == []


def test_gates_and_roads_open_barriers(data, roads):
    barriers = landcover.Barriers(data, roads)
    shapes = shapely.STRtree([s for strips in barriers._strips for s in strips.shapes])
    assert len(shapes.geometries) > 2000
    for road in roads[::20]:
        assert len(shapes.query(road.line, predicate="intersects")) == 0


def test_layers_cover_hoogland_and_polder(data):
    layers = landcover.build_layers(data)
    areas = defaultdict(float)
    for layer in layers:
        areas[layer.material] += layer.shape.area
    assert areas["meadow"] > 3e6 and areas["garden"] > 3e6
    assert areas["forest_floor"] > 3e5 and areas["turf"] > 1e5
    assert landcover.urban_area(data).contains(Point(0, 0))
