extends GutTest
## Drives the traffic over a flat plane with the real lanes, and on one small road for crashes and theft.

const TICKS: int = 60
## Streets in the center of Hoogland.
const CENTER := Vector3(0.0, 0.1, 0.0)

var _player: Player
var _traffic: Traffic


func before_each() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	_player.position = CENTER
	add_child_autofree(_player)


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
		"spots": [2000, 450, -1571, 0],
	})


func _add_traffic(graph: LaneGraph, car_count: int, parked_share: float = 1.0) -> void:
	_traffic = preload("res://traffic/traffic.tscn").instantiate()
	_traffic.player = _player
	_traffic.graph = graph
	_traffic.settings = _traffic.settings.duplicate()
	_traffic.settings.max_cars = car_count
	_traffic.settings.parked_share = parked_share
	add_child_autofree(_traffic)
	# The first step fills the streets and removes cars that were there.
	await wait_physics_frames(3)


func _add_car(distance: float, lane: int = 0) -> TrafficCar:
	var type := _traffic.settings.types[1]
	var car := _traffic.create_car(type, type.colors[0])
	car.start_driving(_traffic.graph.get_way(lane), distance)
	_traffic.cars.append(car)
	return car


func test_drives_through_the_village_without_jams() -> void:
	await _add_traffic(null, 24)
	_traffic.random.seed = 5
	await wait_physics_frames(3 * TICKS)
	assert_gt(_traffic.cars.size(), 14)
	var still: Dictionary[TrafficCar, int] = {}
	var longest := 0
	var overlaps := 0
	var moving := 0
	var looks := 0
	for second in 120:
		await wait_physics_frames(TICKS)
		for car in _traffic.cars:
			looks += 1
			moving += 1 if car.speed > 1.0 else 0
			still[car] = still.get(car, 0) + 1 if car.speed < 0.3 else 0
			longest = maxi(longest, still[car])
			for other in _traffic.cars:
				if other != car and Traffic.are_touching(car, TrafficCar.get_half_size(car), other,
						TrafficCar.get_half_size(other), -0.1):
					overlaps += 1
	gut.p("Longest stop %d s, moving %.0f%%, overlaps %.2f%%" % [
		longest, 100.0 * moving / looks, 100.0 * overlaps / looks])
	assert_lt(longest, 40)
	assert_gt(float(moving) / looks, 0.7)
	assert_lt(float(overlaps) / looks, 0.02)


func test_script_time_stays_small() -> void:
	await _add_traffic(null, 24)
	await wait_physics_frames(4 * TICKS)
	_traffic.set_physics_process(false)
	var total := 0
	var worst := 0
	for step in 600:
		await get_tree().physics_frame
		var start := Time.get_ticks_usec()
		_traffic._physics_process(1.0 / TICKS)
		var used := Time.get_ticks_usec() - start
		total += used
		worst = maxi(worst, used)
	gut.p("%d cars, %d parked: mean %.2f ms, worst %.2f ms" % [
		_traffic.cars.size(), _traffic.parked.get_car_count(), total / 600000.0, worst / 1000.0])
	assert_lt(total / 600000.0, 1.5)


func test_stops_for_the_player_and_honks_then_drives_on() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	_player.position = Vector3(0.0, 0.1, 1.75)
	var car := _add_car(150.0)
	watch_signals(EventBus)
	await wait_physics_frames(10 * TICKS)
	assert_lt(car.speed, 0.1)
	assert_between(car.global_position.x, -9.0, -2.5)
	assert_signal_not_emitted(EventBus, "player_hurt")
	# Passes the player that stays on the road.
	await wait_physics_frames(15 * TICKS)
	assert_gt(car.global_position.x, 5.0)
	assert_signal_not_emitted(EventBus, "player_hurt")


func test_stops_for_friends_and_animals() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	for layer: int in [PhysicsLayers.CHARACTERS, PhysicsLayers.PROPS]:
		var body := AnimatableBody3D.new()
		body.collision_layer = layer
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.3
		shape.shape = capsule
		shape.position.y = 1.0
		body.add_child(shape)
		body.position = Vector3(0.0, 0.0, 1.75)
		add_child(body)
		var car := _add_car(160.0)
		await wait_physics_frames(7 * TICKS)
		assert_lt(car.speed, 0.1)
		assert_between(car.global_position.x, -9.0, -2.5)
		body.free()
		_traffic.cars.erase(car)
		_traffic.recycle(car)


func test_drives_around_an_empty_car() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	var own: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	own.position = Vector3(0.0, 0.3, 1.9)
	own.rotation.y = -PI / 2.0
	add_child_autofree(own)
	_traffic.vehicles.append(own)
	_player.position = Vector3(0.0, 0.1, 8.0)
	var car := _add_car(150.0)
	await wait_physics_frames(18 * TICKS)
	assert_gt(car.global_position.x, 10.0)
	assert_almost_eq(car.global_position.z, 1.75, 0.3, "Back on its lane")
	assert_lt(own.global_position.distance_to(Vector3(0.0, 0.0, 1.9)), 0.3, "Not touched")


func test_keeps_distance_to_a_slow_car() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	var behind := _add_car(60.0)
	var front := _add_car(80.0)
	front.stop_for(6.0)
	await wait_physics_frames(5 * TICKS)
	assert_lt(behind.speed, 0.2)
	assert_between(front.global_position.x - behind.global_position.x, 4.5, 9.0)
	await wait_physics_frames(6 * TICKS)
	assert_gt(behind.speed, 3.0)


func test_hits_a_player_who_jumps_in_front() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	var car := _add_car(150.0)
	await wait_physics_frames(TICKS)
	assert_gt(car.speed, 4.0)
	watch_signals(EventBus)
	_player.teleport(car.global_position + Vector3(4.5, 0.1, 0.0), 0.0)
	await wait_physics_frames(TICKS)
	assert_signal_emit_count(EventBus, "player_hurt", 1)
	var hurt: Array = get_signal_parameters(EventBus, "player_hurt")
	assert_gt(float(hurt[0]), 8.0)
	assert_eq(hurt[1], &"car")
	# The car needs a moment to stand still after the hit.
	await wait_physics_frames(30)
	assert_lt(car.speed, 1.0)


func test_crash_pushes_the_other_car_and_hurts() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	var car := _add_car(200.0)
	car.stop_for(30.0)
	car.speed = 0.0
	var own: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	own.position = Vector3(-25.0, 0.3, 1.75)
	own.rotation.y = -PI / 2.0
	add_child_autofree(own)
	_traffic.vehicles.append(own)
	own.has_driver = true
	await wait_physics_frames(TICKS)
	watch_signals(EventBus)
	own.linear_velocity = Vector3(15.0, 0.0, 0.0)
	var start := car.global_position
	await wait_physics_frames(4 * TICKS)
	assert_signal_emitted(EventBus, "player_hurt")
	if get_signal_emit_count(EventBus, "player_hurt") > 0:
		assert_eq(get_signal_parameters(EventBus, "player_hurt", 0)[1], &"crash")
	gut.p("Pushed %.1f m" % start.distance_to(car.global_position))
	assert_between(start.distance_to(car.global_position), 1.0, 25.0)
	assert_lt(absf(car.global_position.y), 0.4)


func test_pushes_a_parked_car_from_standstill() -> void:
	await _add_traffic(_create_road(), 0)
	var own: RaycastVehicle = preload("res://vehicles/hatchback.tscn").instantiate()
	var spot := _traffic.parked.get_spot(0)
	own.transform = spot.translated_local(Vector3(0.0, 0.3, 4.9))
	_player.position = Vector3(20.0, 0.1, 9.0)
	add_child_autofree(own)
	_traffic.vehicles.append(own)
	own.has_driver = true
	await wait_physics_frames(TICKS)
	assert_eq(_traffic.parked.bodies.size(), 1)
	own.throttle = 1.0
	var start := own.global_position
	await wait_physics_frames(5 * TICKS)
	gut.p("Pushed along %.1f m" % start.distance_to(own.global_position))
	assert_gt(start.distance_to(own.global_position), 2.5)
	assert_eq(_traffic.parked.get_car_count(), 0)


func test_takes_a_driving_car() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	var car := _add_car(199.0)
	car.speed = 3.0
	_player.position = Vector3(1.0, 0.1, 3.6)
	watch_signals(EventBus)
	await wait_physics_frames(2)
	var at := car.global_position
	var taken := _traffic.steal(car)
	assert_signal_emit_count(EventBus, "driver_left", 1)
	assert_true(_player.is_driving())
	assert_eq(_player.vehicle, taken)
	assert_eq(taken.data.type_id, &"car")
	assert_lt(taken.global_position.distance_to(at), 0.1)
	assert_gt(taken.linear_velocity.x, 2.0)
	assert_has(_traffic.vehicles, taken)
	assert_gt(taken.fuel_liters, 0.0)
	await wait_physics_frames(2 * TICKS)
	assert_eq(taken.get_grounded_wheel_count(), 4)
	assert_lt(absf(taken.global_position.y), 0.12)


func test_takes_a_parked_car_with_the_door() -> void:
	await _add_traffic(_create_road(), 0)
	_player.position = Vector3(20.0, 0.1, 6.3)
	watch_signals(EventBus)
	await wait_physics_frames(TICKS)
	assert_eq(_traffic.parked.get_car_count(), 1)
	assert_eq(_traffic.parked.bodies.size(), 1)
	var door: Interactable = _traffic.get_node("%Door")
	assert_true(door.enabled)
	assert_eq(door.prompt_key, "PROMPT_STEAL_CAR")
	door.interacted.emit(_player)
	await wait_physics_frames(30)
	assert_true(_player.is_driving())
	assert_eq(_traffic.parked.get_car_count(), 0)
	assert_signal_not_emitted(EventBus, "driver_left")


func test_every_type_drives_after_theft() -> void:
	await _add_traffic(_create_road(), 0, 0.0)
	for type in _traffic.settings.types:
		_player.teleport(Vector3(0.0, 0.1, 4.5), 0.0)
		var car := _traffic.create_car(type, type.colors[0])
		car.start_driving(_traffic.graph.get_way(0), 200.0)
		_traffic.cars.append(car)
		var taken := _traffic.steal(car)
		taken.linear_velocity = Vector3.ZERO
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		await wait_physics_frames(TICKS)
		assert_eq(taken.get_grounded_wheel_count(), 4, type.id)
		gut.p("%s rests at %.3f m" % [type.id, taken.global_position.y])
		assert_almost_eq(taken.global_position.y, 0.0, 0.09, type.id)
		taken.throttle = 1.0
		await wait_physics_frames(6 * TICKS)
		gut.p("%s: %.0f km/h after 6 s" % [type.id, taken.get_speed_kmh()])
		assert_gt(taken.get_speed_kmh(), 35.0, type.id)
		assert_gt(taken.global_basis.y.y, 0.95, type.id)
		taken.linear_velocity = Vector3.ZERO
		taken.release_controls()
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		_player.exit_vehicle()
		# Out of the way of the next one.
		taken.teleport(taken.global_transform.translated(Vector3(0.0, 0.3, -30.0 - 6.0 * _traffic.stolen.size())))
		await wait_physics_frames(5)
	assert_lte(_traffic.stolen.size(), _traffic.settings.max_stolen)
	assert_eq(_traffic.vehicles.size(), _traffic.stolen.size())


func _add_block(at: Vector3, size: Vector3, tilt: float = 0.0) -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	block.position = at
	block.rotation.x = tilt
	add_child_autofree(block)


func test_kerbs_and_jumps_do_not_hurt_but_a_wall_does() -> void:
	_player.position = Vector3(50.0, 0.1, 50.0)
	_add_block(Vector3(0.0, 0.04, 80.0), Vector3(8.0, 0.08, 4.0))
	_add_block(Vector3(0.0, 0.0, 60.0), Vector3(8.0, 0.12, 0.4))
	_add_block(Vector3(0.0, 0.0, 30.0), Vector3(8.0, 0.4, 12.0), 0.22)
	_add_block(Vector3(0.0, 1.5, -110.0), Vector3(12.0, 3.0, 1.0))
	for scene: PackedScene in [preload("res://vehicles/hatchback.tscn"), preload("res://vehicles/tractor.tscn")]:
		var vehicle: RaycastVehicle = scene.instantiate()
		vehicle.position = Vector3(0.0, 0.4, 100.0)
		add_child_autofree(vehicle)
		vehicle.has_driver = true
		await wait_physics_frames(TICKS)
		watch_signals(EventBus)
		vehicle.linear_velocity = Vector3(0.0, 0.0, -minf(19.0, vehicle.data.top_speed_kmh / 3.6))
		vehicle.throttle = 0.4
		var highest := 0.0
		var ticks := 0
		while vehicle.global_position.z > -60.0 and ticks < 40 * TICKS:
			await get_tree().physics_frame
			highest = maxf(highest, vehicle.global_position.y)
			ticks += 1
		gut.p("%s jumped %.1f m high, %.0f km/h" % [vehicle.name, highest, vehicle.get_speed_kmh()])
		assert_lt(vehicle.global_position.z, -59.0)
		assert_signal_not_emitted(EventBus, "player_hurt")
		if vehicle.get_speed_kmh() > 40.0:
			await wait_physics_frames(5 * TICKS)
			assert_signal_emitted(EventBus, "player_hurt")
		vehicle.position.x = 100.0
		vehicle.has_driver = false
		clear_signal_watcher()
