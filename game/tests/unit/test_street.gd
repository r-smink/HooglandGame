extends GutTest
## Checks the walking network and the looks of the residents.

## A cross: point 0 in the middle, 4 is behind a crossing.
const CROSS: Dictionary = {
	"points": [0, 0, 100, 0, -100, 0, 0, 100, 0, -100], "activity": "43210",
	"links": [0, 1, 0, 2, 0, 3, 0, 4], "crossings": [3]}

static var _village: WalkNetwork = null


func _get_village() -> WalkNetwork:
	if _village == null:
		_village = WalkNetwork.load_from()
	return _village


func _get_random() -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	return random


func test_small_network() -> void:
	var network := WalkNetwork.from_dictionary(CROSS)
	assert_eq(network.points.size(), 5)
	assert_eq(network.get_position(1), Vector3(10, 0, 0))
	assert_eq(Array(network.get_neighbors(0)), [1, 2, 3, 4])
	assert_eq(Array(network.get_neighbors(3)), [0])
	assert_true(network.is_crossing(0, 4) and network.is_crossing(4, 0))
	assert_false(network.is_crossing(0, 3))
	assert_eq(network.get_points_near(Vector3(10, 5, 0), 5.0).size(), 1)
	assert_eq(network.get_nearest(Vector3(-8, 0, 1))[0], 2)
	assert_almost_eq(network.get_activity(PackedInt32Array([0, 4])), 2.0, 0.001)


func test_people_go_on_and_turn_in_a_dead_end() -> void:
	var network := WalkNetwork.from_dictionary(CROSS)
	var random := _get_random()
	var straight := 0
	for i in 200:
		var next := network.choose_next(0, 2, PackedInt32Array(), random)
		assert_ne(next, 2)
		straight += int(next == 1)
	assert_gt(straight, 80)
	assert_eq(network.choose_next(3, 0, PackedInt32Array(), random), 0)


func test_danger_is_left_behind() -> void:
	var network := WalkNetwork.from_dictionary(CROSS)
	for i in 10:
		assert_eq(network.choose_next(0, 1, PackedInt32Array(), _get_random(), Vector3(8, 0, 1)), 2)


func test_village_has_pavements_everywhere() -> void:
	var started := Time.get_ticks_msec()
	var network := _get_village()
	gut.p("Walking network loaded in %d ms" % (Time.get_ticks_msec() - started))
	assert_gt(network.points.size(), 20000)
	assert_eq(network.activity.size(), network.points.size())
	for place: String in ["centrum", "supermarket_door", "door_rodel", "door_smink_bik", "door_vanleeuwen"]:
		var at := WorldPoints.resolve(place).origin
		assert_gt(network.get_points_near(at, 100.0).size(), 60, place)
		assert_lt(network.get_position(network.get_nearest(at)[0]).distance_to(at), 25.0, place)


func test_looks_are_varied_and_repeatable() -> void:
	var seen: Dictionary[String, bool] = {}
	for i in 40:
		var look := ResidentLooks.create(i)
		assert_eq(look, ResidentLooks.create(i))
		seen[str(look)] = true
		assert_between(PersonVisual.get_height(look, "adult"), 1.55, 1.95)
	assert_eq(seen.size(), 40)


func test_all_lines_are_translated() -> void:
	var keys: Array[String] = ["PROMPT_GREET"]
	for lines: Array[String] in [Residents.GREET_LINES, Residents.DRIVER_LINES, Resident.ANGRY_LINES, Resident.FLEE_LINES,
			Resident.PUSH_LINES, Resident.DODGE_LINES]:
		keys.append_array(lines)
	for key in keys:
		assert_ne(tr(key), key)
