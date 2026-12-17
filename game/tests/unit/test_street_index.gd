extends GutTest

const DATA: Dictionary = {
	"streets": [
		{"name": "Hamseweg", "kind": "tertiary", "points": [[0, 0], [200, 0]]},
		{"name": "Engweg", "kind": "residential", "points": [[100, 0], [100, 150]]},
		{"name": "", "kind": "service", "points": [[0, 40], [60, 40]]},
	],
	"districts": [
		{"name": "Groot", "rings": [[[-500, -500], [500, -500], [500, 500], [-500, 500]]]},
		{"name": "Klein", "rings": [
			[[0, 0], [100, 0], [100, 100], [0, 100]],
			[[40, 40], [60, 40], [60, 60], [40, 60]],
		]},
	],
}

var _index: StreetIndex


func before_each() -> void:
	_index = StreetIndex.new()
	_index.setup(DATA)


func test_finds_nearest_street() -> void:
	assert_eq(_index.get_street(Vector3(20, 0, 5)), "Hamseweg")
	assert_eq(_index.get_street(Vector3(103, 0, 120)), "Engweg")


func test_no_street_far_away() -> void:
	assert_eq(_index.get_street(Vector3(20, 0, 5)), "Hamseweg")
	assert_eq(_index.get_street(Vector3(20, 0, 60)), "")
	assert_eq(_index.get_street(Vector3(-4000, 0, 4000)), "")


func test_keeps_street_until_another_is_clearly_closer() -> void:
	assert_eq(_index.get_street(Vector3(90, 0, 4)), "Hamseweg")
	assert_eq(_index.get_street(Vector3(95, 0, 7)), "Hamseweg", "Only 2 m closer to the Engweg")
	assert_eq(_index.get_street(Vector3(100, 0, 12)), "Engweg")


func test_smallest_district_wins() -> void:
	assert_eq(_index.get_district(Vector3(10, 0, 10)), "Klein")
	assert_eq(_index.get_district(Vector3(-200, 0, 10)), "Groot")
	assert_eq(_index.get_district(Vector3(50, 0, 50)), "Groot", "Holes do not count")
	assert_eq(_index.get_district(Vector3(900, 0, 0)), "")
