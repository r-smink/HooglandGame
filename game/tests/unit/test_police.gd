extends GutTest
## The wanted level, witnesses, the bill of an arrest, the route search and the texts of Robert.

const SCENE: PackedScene = preload("res://police/police.tscn")

var _player: Player
var _police: Police
var _levels: Array[int] = []


func before_each() -> void:
	GameState.reset()
	_levels.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_police = SCENE.instantiate()
	_police.player = _player
	add_child_autofree(_police)
	EventBus.wanted_changed.connect(_on_wanted_changed)
	await wait_physics_frames(3)


func after_each() -> void:
	EventBus.wanted_changed.disconnect(_on_wanted_changed)
	GameState.reset()


func _on_wanted_changed(level: int) -> void:
	_levels.append(level)


func _get_data() -> PoliceData:
	return load("res://police/police_data.tres")


func test_heat_becomes_stars() -> void:
	var wanted := WantedLevel.new(_get_data())
	assert_true(wanted.add_crime(&"reckless"))
	assert_eq(wanted.level, 0, "One bump is no star")
	assert_false(wanted.add_crime(&"reckless"), "The same crash does not count twice")
	wanted.update(2.0)
	assert_true(wanted.add_crime(&"assault"))
	assert_eq(wanted.level, 1)
	wanted.update(2.0)
	assert_true(wanted.add_crime(&"robbery"))
	assert_eq(wanted.level, 3)
	for i in 5:
		wanted.update(2.0)
		wanted.add_crime(&"robbery")
	assert_eq(wanted.level, WantedLevel.MAX_LEVEL)
	assert_false(wanted.add_crime(&"jaywalking"))
	wanted.clear()
	assert_eq(wanted.level, 0)
	assert_eq(wanted.heat, 0.0)


func test_small_things_are_forgotten_but_stars_are_not() -> void:
	var wanted := WantedLevel.new(_get_data())
	wanted.add_crime(&"reckless")
	wanted.update(120.0)
	assert_eq(wanted.heat, 0.0)
	wanted.add_crime(&"assault")
	wanted.update(600.0)
	assert_eq(wanted.level, 1)


func test_bill_is_never_more_than_the_player_has() -> void:
	var data := _get_data()
	assert_eq(WantedLevel.settle(1, 500.0, 0.0, data), {"loot": 0.0, "fine": 40.0})
	assert_eq(WantedLevel.settle(2, 500.0, 0.0, data), {"loot": 0.0, "fine": 120.0})
	assert_eq(WantedLevel.settle(3, 500.0, 80.0, data), {"loot": 80.0, "fine": 300.0})
	assert_eq(WantedLevel.settle(3, 100.0, 80.0, data), {"loot": 80.0, "fine": 20.0})
	assert_eq(WantedLevel.settle(2, 12.34, 0.0, data), {"loot": 0.0, "fine": 12.34})
	assert_eq(WantedLevel.settle(1, 0.0, 50.0, data), {"loot": 0.0, "fine": 0.0})


func test_crime_without_witness_does_not_count() -> void:
	EventBus.crime_committed.emit(&"assault", Vector3(3, 0, 0))
	assert_eq(_police.get_level(), 0)
	assert_eq(_levels, [] as Array[int])


func test_robbery_is_always_seen_and_gives_two_stars() -> void:
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 300, 0))
	assert_eq(_police.get_level(), 2)
	assert_eq(_levels, [2] as Array[int])


func test_resident_is_a_witness() -> void:
	var street := Witnesses.new()
	street.add_to_group(Police.WITNESS_GROUP)
	add_child_autofree(street)
	EventBus.crime_committed.emit(&"assault", Vector3(3, 0, 0))
	assert_eq(_police.get_level(), 0, "Nobody looks")
	street.sees = true
	EventBus.crime_committed.emit(&"assault", Vector3(3, 0, 0))
	assert_eq(_police.get_level(), 1)
	assert_almost_eq(street.asked_distance, _get_data().witness_distance, 0.01)


func test_excused_crime_does_not_count() -> void:
	_police.is_excused = func(kind: StringName) -> bool: return kind == &"robbery"
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	assert_eq(_police.get_level(), 0)


func test_stars_fade_when_nobody_comes() -> void:
	_police.data = _police.data.duplicate()
	_police.wanted.data = _police.data
	_police.data.respond_seconds = 1.0
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	assert_eq(_police.get_level(), 2)
	await wait_seconds(1.8)
	assert_eq(_police.get_level(), 0)
	assert_eq(_levels, [2, 0] as Array[int])


func test_passing_out_clears_the_stars() -> void:
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	_player.passed_out.emit()
	assert_eq(_police.get_level(), 0)


func test_stolen_car_is_a_crime_once() -> void:
	var seen: Array[StringName] = []
	var listen := func(kind: StringName, _at: Vector3) -> void: seen.append(kind)
	EventBus.crime_committed.connect(listen)
	var type: CarType = load("res://traffic/cars/kievit.tres")
	var taken: StreetCar = preload("res://vehicles/street_car.tscn").instantiate()
	taken.setup(type, Color.RED)
	taken.position = Vector3(4, 0.5, 0)
	add_child_autofree(taken)
	_player.enter_vehicle(taken)
	_player.exit_vehicle()
	await wait_physics_frames(2)
	_player.enter_vehicle(taken)
	_player.exit_vehicle()
	EventBus.crime_committed.disconnect(listen)
	assert_eq(seen, [&"car_theft"] as Array[StringName])
	assert_eq(_police.get_level(), 0, "Nobody saw it")


func test_arrest_takes_loot_and_fine_and_brings_home() -> void:
	var trips: Array[Vector3] = []
	_police.travel = func(place: Transform3D) -> void:
		trips.append(place.origin)
		_player.teleport(place.origin, 0.0)
	var results: Array = []
	_police.arrested.connect(func(level: int, fine: float) -> void: results.append([level, fine]))
	GameState.earn(150.0, "test")
	GameState.earn(90.0, "kassa")
	EventBus.crime_committed.emit(&"robbery", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), 2)
	var type: CarType = load("res://traffic/cars/kievit.tres")
	var taken: StreetCar = preload("res://vehicles/street_car.tscn").instantiate()
	taken.setup(type, Color.RED)
	taken.position = Vector3(4, 0.5, 0)
	add_child_autofree(taken)
	_police.vehicles.append(taken)
	_player.enter_vehicle(taken)
	_police._arrest(false)
	assert_true(_police.is_arresting())
	assert_false(_player.is_driving(), "Steps out for the talk")
	await wait_until(func() -> bool: return not _police.is_arresting(), 60.0)
	assert_false(_police.is_arresting())
	assert_eq(_police.get_level(), 0)
	# 50 at the start, 150 earned, the loot of 90 back and a fine of 120.
	assert_almost_eq(GameState.get_euros(), 80.0, 0.001)
	assert_eq(results, [[2, 120.0]])
	assert_false(is_instance_valid(taken) and not taken.is_queued_for_deletion(), "The car goes back")
	assert_eq(_police.vehicles.size(), 0)
	assert_true(_player.is_physics_processing())
	assert_gt(trips.size(), 0)
	var home := HomeManager.get_home_start(GameState.hero).origin
	assert_eq(trips[0], home)
	assert_lt(Vector2(_player.global_position.x - home.x, _player.global_position.z - home.z).length(), 1.0)
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	assert_eq(_police.get_level(), 0, "No new stars right after an arrest")


func test_arrest_without_money_is_a_warning() -> void:
	GameState.pay(GameState.get_euros(), "test")
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	var results: Array = []
	_police.arrested.connect(func(level: int, fine: float) -> void: results.append([level, fine]))
	_police._arrest(false)
	await wait_until(func() -> bool: return not _police.is_arresting(), 60.0)
	assert_eq(results, [[2, 0.0]])
	assert_eq(GameState.get_euros(), 0.0)


func test_no_arrest_during_a_dialogue() -> void:
	_police.is_busy = func() -> bool: return true
	assert_false(_police._can_arrest())
	_police.is_busy = Callable()
	assert_true(_police._can_arrest())


func test_route_search_finds_the_fastest_way() -> void:
	# A slow straight road of 300 m, and a fast way around it.
	var graph := LaneGraph.from_dictionary({
		"lanes": [
			[5, 30, 0, [0, 1], 0, 0, 10000, 0],
			[5, 10, 0, [2], 10600, 0, 30000, 0],
			[3, 80, 0, [3], 10300, 300, 0, 20000, 30000, 0, 0, -19700],
			[5, 30, 0, [], 41200, 0, 10000, 0],
		],
		"links": [
			[0, 1, [], [], 10000, 0, 600, 0],
			[0, 2, [], [], 10000, 0, 300, 300],
			[1, 3, [], [], 40600, 0, 600, 0],
			[2, 3, [], [], 40300, 600, 900, -600],
		]})
	var route := LaneRoute.new(graph)
	route.start({0: 1.0}, 3)
	var steps := 0
	while not route.step(2):
		steps += 1
		assert_lt(steps, 50)
	assert_true(route.is_found)
	var ids: Array[int] = []
	for way in route.path:
		ids.append(way.id)
	assert_eq(ids, [0, 5, 2, 7, 3] as Array[int])
	route.start({3: 1.0}, 0)
	while not route.step(10):
		pass
	assert_false(route.is_found, "Nothing leads back")


func test_stars_have_five_points() -> void:
	var points := WantedStars.get_star(Vector2(10, 10), 5.0)
	assert_eq(points.size(), 10)
	assert_almost_eq(points[0], Vector2(10, 5), Vector2(0.01, 0.01))


func test_texts_of_robert() -> void:
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Police.FILE))
	assert_eq(texts["officer"]["id"], "robert")
	assert_eq(texts["officer"]["name"], "Robert")
	assert_false(PeopleManager.load_people().has(&"robert"), "The people manager does not place him")
	for level: String in ["1", "2", "3"]:
		assert_gt((texts["arrest"][level] as Array).size(), 1)
	for key: String in ["chatter", "punched", "punched_again", "shouts", "fine", "broke"]:
		assert_gt((texts[key] as Array).size(), 1, key)
	for line: String in texts["fine"]:
		assert_string_contains(line, "%s")
	assert_string_contains(texts["loot"], "%s")
	var all := JSON.stringify(texts)
	assert_false(all.contains("\u2014") or all.contains("\u2013"), "No long dashes")
	for key: String in ["PROMPT_GREET_ROBERT", "POLICE_SEEN", "POLICE_LOST", "POLICE_HOME", "POLICE_FINE", "POLICE_LOOT"]:
		assert_ne(tr(key), key)


func test_siren_is_a_loop() -> void:
	var sound := PatrolCar.get_siren_sound()
	assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_almost_eq(sound.get_length(), 1.24, 0.02)


class Witnesses extends Node:
	var sees: bool = false
	var asked_distance: float = 0.0

	func has_witness(_at: Vector3, distance: float) -> bool:
		asked_distance = distance
		return sees


func test_respray_shakes_robert_off_when_he_does_not_watch() -> void:
	var car: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	car.position = Vector3(4, 0.5, 0)
	car.freeze = true
	add_child_autofree(car)
	assert_false(_police.respray(car), "Nobody is looking for anything")
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	assert_eq(_police.get_level(), 2)
	assert_false(_police.is_watching(), "Robert is not on the road in this test")
	assert_true(_police.respray(car))
	assert_eq(_police.get_level(), 0)
	assert_eq(_levels, [2, 0] as Array[int])


func test_respray_in_front_of_robert_changes_nothing() -> void:
	var car: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	car.position = Vector3(4, 0.5, 0)
	car.freeze = true
	add_child_autofree(car)
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	_police._sees = true
	assert_true(_police.is_watching())
	assert_false(_police.respray(car))
	assert_eq(_police.get_level(), 2)
	assert_eq(_police._known_vehicle, car, "He follows the car in its new colour")
	# He looked away, but only just.
	_police._sees = false
	_police._since_seen = Police.RESPRAY_MEMORY - 1.0
	assert_false(_police.respray(car))
	_police._since_seen = Police.RESPRAY_MEMORY + 0.1
	assert_true(_police.respray(car))
	assert_eq(_police.get_level(), 0)
	assert_false(_police.is_watching(), "Nothing left to watch")


func test_burglary_counts_like_a_robbery() -> void:
	var data := _get_data()
	assert_eq(data.heat[&"burglary"], data.heat[&"robbery"])
	EventBus.crime_committed.emit(&"burglary", Vector3(3, 300, 0))
	assert_eq(_police.get_level(), 2, "The alarm is the witness")


func test_wanted_level_can_be_lowered_but_not_ended() -> void:
	var wanted := WantedLevel.new(_get_data())
	assert_false(wanted.lower_to(1), "Nothing to lower")
	wanted.add_crime(&"robbery")
	wanted.update(2.0)
	wanted.add_crime(&"assault")
	assert_eq(wanted.level, 3)
	assert_false(wanted.lower_to(3))
	assert_true(wanted.lower_to(1))
	assert_eq(wanted.level, 1)
	assert_eq(wanted.heat, 1.0)
	wanted.update(600.0)
	assert_eq(wanted.level, 1, "A star is still not forgotten")
	EventBus.crime_committed.emit(&"robbery", Vector3.ZERO)
	assert_false(_police.lower_wanted(0), "Never to zero, that is clear_wanted")
	assert_false(_police.lower_wanted(2))
	assert_true(_police.lower_wanted(1))
	assert_eq(_police.get_level(), 1)
	assert_eq(_levels, [2, 1] as Array[int])


func test_radio_events_tell_what_happens() -> void:
	var events: Array = []
	var listen := func(event: StringName, info: Dictionary) -> void:
		if String(event).begins_with("police_"):
			events.append([event, info])
	EventBus.game_event.connect(listen)
	EventBus.crime_committed.emit(&"robbery", Vector3(3, 300, 7))
	assert_eq(events.size(), 2)
	assert_eq(events[0][0], Police.EVENT_CRIME)
	assert_eq(events[0][1], {"kind": "robbery", "x": 3.0, "z": 7.0, "witness": "always", "from": 0, "level": 2})
	assert_eq(events[1][0], Police.EVENT_RESPONDING)
	assert_eq(events[1][1], {"x": 3.0, "z": 7.0, "level": 2})
	events.clear()
	_police.lower_wanted(1, &"hack")
	assert_eq(events, [[Police.EVENT_LOWERED, {"from": 2, "level": 1, "reason": "hack"}]])
	events.clear()
	_police._lose()
	assert_eq(events, [[Police.EVENT_CLEARED, {"from": 1, "reason": "lost"}]])
	events.clear()
	_police.clear_wanted()
	assert_eq(events.size(), 0, "Nothing to clear, nothing to tell")
	EventBus.game_event.disconnect(listen)
