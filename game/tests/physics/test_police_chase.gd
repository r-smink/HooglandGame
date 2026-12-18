extends GutTest
## Robert on one small road: patrol, the drive to a crime, the run, the arrest, losing him and what he costs per step.

const TICKS: int = 60

var _player: Player
var _traffic: Traffic
var _police: Police
var _messages: Array[String] = []
var _trips: Array[Vector3] = []


func before_each() -> void:
	GameState.reset()
	_messages.clear()
	_trips.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	_player.position = Vector3(0.0, 0.1, 8.0)
	add_child_autofree(_player)
	_traffic = preload("res://traffic/traffic.tscn").instantiate()
	_traffic.player = _player
	_traffic.graph = _create_road()
	_traffic.settings = _traffic.settings.duplicate()
	_traffic.settings.max_cars = 0
	_traffic.settings.parked_share = 0.0
	add_child_autofree(_traffic)
	_police = preload("res://police/police.tscn").instantiate()
	_police.player = _player
	_police.traffic = _traffic
	_police.vehicles = _traffic.vehicles
	_police.data = _police.data.duplicate()
	_police.travel = func(place: Transform3D) -> void:
		_trips.append(place.origin)
		_player.teleport(Vector3(0.0, 0.1, 30.0), 0.0)
	add_child_autofree(_police)
	_police.wanted.data = _police.data
	EventBus.message_requested.connect(_on_message)
	await wait_physics_frames(3)
	_police.car.police_data = _police.data


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()


func _on_message(text: String) -> void:
	_messages.append(text)


## One straight road of 400 m along the x axis, with a lane in both directions and a turn at both ends.
func _create_road() -> LaneGraph:
	return LaneGraph.from_dictionary({
		"lanes": [
			[5, 30, 0, [0], -20000, 175, 40000, 0],
			[5, 30, 0, [1], 20000, -175, -40000, 0],
		],
		"links": [
			[0, 1, [], [], 20000, 175, 600, 0, 0, -350, -600, 0],
			[1, 0, [], [], -20000, -175, -600, 0, 0, 350, 600, 0],
		],
	})


func _get_car() -> PatrolCar:
	return _police.car


func test_patrol_car_drives_around_without_lights() -> void:
	var car := _get_car()
	assert_not_null(car)
	assert_true(car.is_on_road())
	assert_eq(car.data.type_id, &"car")
	var from := car.global_position
	await wait_physics_frames(3 * TICKS)
	assert_gt(car.global_position.distance_to(from), 5.0)
	assert_false(car.has_alarm())
	assert_eq(car.hurry, 0)
	assert_false(_police.officer.is_out)
	assert_almost_eq(car.global_position.y, 0.0, 0.01)


func test_stands_beside_the_car_and_can_be_greeted() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(-30.0, 1.75), 20.0))
	car.go_to(_traffic.graph.get_way(0), 195.0)
	await wait_until(func() -> bool: return _police.officer.is_out, 30.0)
	assert_true(_police.officer.is_out)
	assert_eq(_police.mode, Police.Mode.STAND)
	assert_true(car.is_standing)
	assert_false(car.has_driver)
	assert_gt(car.global_position.z, 3.0, "Stands at the side of the road")
	_player.teleport(_police.officer.global_position + Vector3(0.0, 0.1, 1.5), 0.0)
	await wait_physics_frames(30)
	var greeting: Interactable = _police.officer.get_node("%Greeting")
	assert_true(greeting.enabled)
	greeting.interact(_player)
	var speech: Label3D = _police.officer.get_node("%Speech")
	assert_true(speech.visible)
	assert_gt(speech.text.length(), 10)
	# He gets in again and drives on.
	_player.teleport(Vector3(0.0, 0.1, 60.0), 0.0)
	_police._stand_left = 0.0
	await wait_until(func() -> bool: return car.is_on_road() and car.speed > 2.0, 30.0)
	assert_false(_police.officer.is_out)
	assert_true(car.has_driver)


func test_comes_to_the_crime_runs_and_arrests() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(-150.0, 1.75), 20.0))
	GameState.earn(200.0, "test")
	await wait_physics_frames(3)
	var results: Array = []
	_police.arrested.connect(func(level: int, fine: float) -> void: results.append([level, fine]))
	EventBus.crime_committed.emit(&"robbery", _player.global_position)
	assert_eq(_police.get_level(), 2)
	await wait_physics_frames(TICKS)
	assert_true(car.has_alarm())
	assert_eq(car.hurry, 2)
	await wait_until(func() -> bool: return _police.officer.is_out, 40.0)
	assert_true(_police.officer.is_out, "Gets out near the player")
	assert_lt(car.global_position.distance_to(_player.global_position), 40.0)
	await wait_until(func() -> bool: return _police.is_arresting(), 20.0)
	assert_true(_police.is_arresting())
	assert_false(_player.is_physics_processing(), "The player waits during the talk")
	await wait_until(func() -> bool: return not _police.is_arresting(), 90.0)
	assert_eq(_police.get_level(), 0)
	assert_eq(results, [[2, 120.0]])
	assert_almost_eq(GameState.get_euros(), 130.0, 0.001)
	assert_gt(_trips.size(), 0)
	assert_true(_player.is_physics_processing())
	assert_false(car.has_alarm())
	assert_false(_police.officer.is_out)
	assert_has(_messages, tr("POLICE_HOME"))


func test_turns_around_for_somebody_behind_him() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(100.0, 1.75), 20.0))
	assert_eq(car.route[0].id, 0)
	_player.teleport(Vector3(-100.0, 0.1, -9.0), 0.0)
	EventBus.crime_committed.emit(&"robbery", _player.global_position)
	await wait_until(func() -> bool: return car.is_on_road() and car.route[0].id == 1, 8.0)
	assert_eq(car.route[0].id, 1, "On the lane back, without the trip around")
	assert_gt(car.global_position.x, 40.0)


func test_loses_somebody_who_is_out_of_sight() -> void:
	var car := _get_car()
	_police.data.lose_seconds = PackedFloat32Array([3.0, 3.0, 3.0])
	assert_true(car.place_at(Vector2(-150.0, 1.75), 20.0))
	_player.teleport(Vector3(0.0, 0.1, 160.0), 0.0)
	EventBus.crime_committed.emit(&"robbery", Vector3(0.0, 0.0, 4.0))
	await wait_physics_frames(2 * TICKS)
	assert_eq(_police.get_level(), 2)
	assert_true(car.has_alarm())
	await wait_until(func() -> bool: return _police.get_level() == 0, 60.0)
	assert_eq(_police.get_level(), 0)
	assert_has(_messages, tr("POLICE_LOST"))
	await wait_physics_frames(TICKS)
	assert_false(car.has_alarm())
	assert_eq(_trips.size(), 0)


func test_other_vehicle_out_of_sight_is_a_disguise() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(-60.0, 1.75), 20.0))
	car.halt = true
	EventBus.crime_committed.emit(&"robbery", _player.global_position)
	_police._has_arrived = true
	var other: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	other.position = Vector3(2.0, 0.6, 12.0)
	add_child_autofree(other)
	await wait_physics_frames(10)
	_police._known_vehicle = null
	_player.enter_vehicle(other)
	assert_gt(car.global_position.distance_to(_player.global_position), _police.data.recognize_distance)
	assert_false(_police._sees_player(), "Not known in this car from this far")
	_player.exit_vehicle()
	assert_true(_police._sees_player())


func test_punch_gives_a_dry_line_and_a_star() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(0.0, 1.75), 20.0))
	car.stand(false)
	_police.mode = Police.Mode.STAND
	_police._stand_left = 100.0
	await wait_physics_frames(TICKS)
	var officer := _police.officer
	assert_true(officer.is_out)
	assert_eq(officer.collision_layer, PhysicsLayers.CHARACTERS)
	var before := officer.global_position
	officer.take_hit(_player.global_position, 1.0)
	assert_eq(_police.get_level(), 1)
	assert_almost_eq(officer.global_position, before, Vector3.ONE * 0.01)
	var speech: Label3D = officer.get_node("%Speech")
	assert_true(speech.visible)
	officer.take_hit(_player.global_position, 1.0)
	assert_eq(_police.get_level(), 1, "The same punch does not count twice")


func test_steps_aside_for_a_vehicle() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(0.0, 1.75), 20.0))
	car.stand(false)
	_police.mode = Police.Mode.STAND
	_police._stand_left = 100.0
	_player.teleport(Vector3(0.0, 0.1, 80.0), 0.0)
	await wait_physics_frames(TICKS)
	var officer := _police.officer
	assert_true(officer.is_out)
	var hatchback: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	hatchback.position = officer.global_position + Vector3(0.3, 0.5, 14.0)
	add_child_autofree(hatchback)
	_police.vehicles.append(hatchback)
	await wait_physics_frames(20)
	var nearest := INF
	for i in 150:
		hatchback.linear_velocity = Vector3(0.0, hatchback.linear_velocity.y, -9.0)
		await wait_physics_frames(1)
		var offset := officer.global_position - hatchback.global_position
		if absf(offset.z) < 2.0:
			nearest = minf(nearest, absf(offset.x))
	assert_gt(nearest, 1.1, "He was not under the car")
	assert_almost_eq(officer.global_position.y, 0.0, 0.2)


func test_costs_little_time_per_step() -> void:
	var car := _get_car()
	assert_true(car.place_at(Vector2(-150.0, 1.75), 20.0))
	_player.teleport(Vector3(60.0, 0.1, 30.0), 0.0)
	_police.set_physics_process(false)
	var total := 0
	var worst := 0
	var steps := 0
	for part in 2:
		if part == 1:
			EventBus.crime_committed.emit(&"robbery", _player.global_position)
		for i in 8 * TICKS:
			await wait_physics_frames(1)
			if _police.is_arresting():
				break
			var from := Time.get_ticks_usec()
			_police._physics_process(1.0 / TICKS)
			var spent := Time.get_ticks_usec() - from
			total += spent
			worst = maxi(worst, spent)
			steps += 1
	var average := float(total) / steps / 1000.0
	gut.p("Police script time: %.3f ms per step on average, %.3f ms at most, over %d steps" % [average, worst / 1000.0, steps])
	assert_lt(average, 0.5)
