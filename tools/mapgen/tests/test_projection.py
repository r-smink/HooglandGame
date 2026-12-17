import math

import pytest

from mapgen.config import BBOX, ORIGIN_LAT, ORIGIN_LON
from mapgen.projection import ORIGIN_RD, chunk_of, game_to_wgs, wgs_to_game


def test_origin_is_zero():
    assert wgs_to_game(ORIGIN_LAT, ORIGIN_LON) == pytest.approx((0.0, 0.0), abs=1e-6)


def test_rd_matches_known_reference_point():
    # The RD New origin, the Amersfoort church tower, is (155000, 463000).
    x, z = wgs_to_game(52.15517440, 5.38720621)
    assert ORIGIN_RD[0] + x == pytest.approx(155000, abs=1.0)
    assert ORIGIN_RD[1] - z == pytest.approx(463000, abs=1.0)


def test_axis_directions():
    assert wgs_to_game(ORIGIN_LAT, ORIGIN_LON + 0.01)[0] > 600
    assert wgs_to_game(ORIGIN_LAT + 0.01, ORIGIN_LON)[1] < -1000


def test_round_trip():
    lat, lon = game_to_wgs(*wgs_to_game(52.2, 5.35))
    assert (lat, lon) == pytest.approx((52.2, 5.35), abs=1e-7)


def test_bbox_size_in_meters():
    south, west, north, east = BBOX
    x0, z0 = wgs_to_game(south, west)
    x1, z1 = wgs_to_game(north, east)
    assert math.isclose(x1 - x0, 4790, rel_tol=0.02)
    assert math.isclose(z0 - z1, 4117, rel_tol=0.02)


def test_chunk_index_handles_negative_positions():
    assert chunk_of(0.0, 0.0) == (0, 0)
    assert chunk_of(255.9, 256.0) == (0, 1)
    assert chunk_of(-0.1, -256.1) == (-1, -2)
