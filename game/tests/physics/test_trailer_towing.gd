extends GutTest
## Tows the trailer behind the real car and the tractor on a flat plane: straight, through bends and backwards. The
## car must never tilt, lift or slow down much, and the trailer must stay on the ball without shaking.

const TICKS: int = 60

var _car: RaycastVehicle
var _trailer: Trailer


func before_each() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)


func _start(scene: String) -> void:
	_car = (load(scene) as PackedScene).instantiate()
	# Jolt limits a world boundary to 2 x 2 km, so start near the edge and drive to the middle.
	_car.position = Vector3(0, 0.3, 900)
	add_child_autofree(_car)
	_car.has_driver = true
	await wait_physics_frames(TICKS)
	_trailer = Trailer.new()
	var ball := _trailer.get_tow_ball(_car)
	_trailer.place(Transform3D(Basis.IDENTITY, Vector3(ball.x, 0, ball.z + _trailer.data.hitch_length)))
	add_child_autofree(_trailer)
	await wait_physics_frames(2)
	assert_true(_trailer.can_hitch(_car), "Ball at the coupling head")
	_trailer.hitch(_car)
	await wait_physics_frames(10)


func _tilt(node: Node3D) -> float:
	return rad_to_deg(acos(clampf(node.global_basis.y.dot(Vector3.UP), -1.0, 1.0)))


func _bend() -> float:
	var car := Vector3(-_car.global_basis.z.x, 0, -_car.global_basis.z.z).normalized()
	var trailer := Vector3(-_trailer.global_basis.z.x, 0, -_trailer.global_basis.z.z).normalized()
	return rad_to_deg(trailer.angle_to(car))


## Drives for a while and measures the worst values.
func _drive(seconds: float) -> Dictionary:
	var worst := {"car_tilt": 0.0, "trailer_tilt": 0.0, "gap": 0.0, "bend": 0.0, "speed": 0.0, "shake": 0.0,
			"bounce": 0.0, "car_lift": 0.0}
	var last_yaw := _trailer.global_rotation.y
	var last_turn := 0.0
	var last_height := _trailer.global_position.y
	for i in roundi(seconds * TICKS):
		await get_tree().physics_frame
		worst["car_tilt"] = maxf(worst["car_tilt"], _tilt(_car))
		worst["trailer_tilt"] = maxf(worst["trailer_tilt"], _tilt(_trailer))
		worst["gap"] = maxf(worst["gap"], _trailer.get_coupling().distance_to(_trailer.get_tow_ball(_car)))
		worst["bend"] = maxf(worst["bend"], _bend())
		worst["speed"] = maxf(worst["speed"], _car.get_speed_kmh())
		worst["car_lift"] = maxf(worst["car_lift"], absf(_car.global_position.y))
		# Shaking is a turn that changes direction from step to step.
		var yaw := _trailer.global_rotation.y
		var turn := angle_difference(last_yaw, yaw)
		if i > 0:
			worst["shake"] = maxf(worst["shake"], rad_to_deg(absf(turn - last_turn)))
		last_turn = turn
		last_yaw = yaw
		worst["bounce"] = maxf(worst["bounce"], absf(_trailer.global_position.y - last_height))
		last_height = _trailer.global_position.y
	return worst


func _report(label: String, worst: Dictionary) -> void:
	gut.p("%s: car tilt %.2f, trailer tilt %.2f degrees, gap %.3f m, bend %.0f degrees, top %.0f km/h, shake %.3f \
degrees per step, bounce %.4f m, car height %.3f m" % [label, worst["car_tilt"], worst["trailer_tilt"], worst["gap"],
			worst["bend"], worst["speed"], worst["shake"], worst["bounce"], worst["car_lift"]])


func test_straight_line_behind_the_car() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.throttle = 1.0
	var worst := await _drive(8.0)
	_report("Straight", worst)
	assert_lt(worst["car_tilt"], 3.0, "The car stays level")
	assert_lt(worst["trailer_tilt"], 3.0, "The trailer stays level")
	assert_lt(worst["gap"], 0.08, "The coupling stays on the ball")
	assert_lt(worst["bend"], 2.0, "Straight behind")
	assert_between(worst["speed"], 60.0, 165.0, "Speed stays sane")
	assert_lt(worst["shake"], 0.2)
	assert_lt(worst["bounce"], 0.02)
	assert_lt(worst["car_lift"], 0.1, "Never lifts the car")
	assert_almost_eq(_car.global_position.x, 0.0, 1.0, "Drives straight")
	assert_almost_eq(_trailer.global_position.y, 0.0, 0.05, "Wheels on the ground")


func test_the_trailer_costs_a_little_speed() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.throttle = 1.0
	await wait_physics_frames(6 * TICKS)
	var towing := _car.get_speed_kmh()
	_trailer.unhitch()
	# Another lane: the trailer stands in the first one now.
	_car.teleport(Transform3D(Basis.IDENTITY, Vector3(10, 0.3, 900)))
	_car.throttle = 0.0
	await wait_physics_frames(TICKS)
	_car.throttle = 1.0
	await wait_physics_frames(6 * TICKS)
	var alone := _car.get_speed_kmh()
	gut.p("After 6 s: %.0f km/h with the trailer, %.0f km/h without" % [towing, alone])
	assert_lt(towing, alone)
	assert_gt(towing, alone * 0.8, "Only a little")


func test_bends_without_flipping() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.throttle = 1.0
	await wait_physics_frames(3 * TICKS)
	_car.throttle = 0.5
	var worst := {}
	for side: float in [1.0, -1.0, 1.0]:
		_car.steer = side
		var part := await _drive(2.5)
		for key: String in part:
			worst[key] = maxf(worst.get(key, 0.0), part[key])
	_car.steer = 0.0
	await _drive(3.0)
	_report("Bends", worst)
	assert_lt(worst["car_tilt"], 4.0, "The car does not roll over")
	assert_lt(worst["trailer_tilt"], 4.0, "The trailer does not roll over")
	assert_lt(worst["gap"], 0.1)
	assert_gt(worst["bend"], 5.0, "It really bends")
	assert_lt(worst["bend"], _trailer.data.max_bend_degrees + 0.5)
	assert_lt(worst["shake"], 0.6)
	assert_lt(worst["car_lift"], 0.1)
	assert_lt(_bend(), 5.0, "Straight behind again")
	assert_eq(_car.get_grounded_wheel_count(), 4)


func test_full_turn_at_walking_pace() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.throttle = 0.3
	_car.steer = 1.0
	var worst := await _drive(10.0)
	_report("Tight circle", worst)
	assert_lt(worst["car_tilt"], 3.0)
	assert_lt(worst["gap"], 0.08)
	assert_lt(worst["bend"], _trailer.data.max_bend_degrees + 0.5)
	assert_lt(worst["shake"], 0.6)


func test_reversing_pushes_it_back() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.brake = 1.0
	_car.steer = 0.3
	var worst := await _drive(4.0)
	_report("Reversing", worst)
	assert_lt(_car.get_forward_speed(), -1.0, "It goes backwards")
	assert_lt(worst["car_tilt"], 3.0)
	assert_lt(worst["gap"], 0.08)
	assert_lt(worst["bend"], _trailer.data.max_bend_degrees + 0.5, "No jackknife")
	assert_gt(_trailer.global_position.z, 900.0, "Still behind the car")


func test_the_tractor_pulls_it_too() -> void:
	await _start("res://vehicles/tractor.tscn")
	_car.throttle = 1.0
	var worst := await _drive(6.0)
	_car.steer = 1.0
	var bend := await _drive(3.0)
	_report("Tractor", worst)
	_report("Tractor bend", bend)
	assert_lt(worst["gap"], 0.08)
	assert_lt(maxf(worst["car_tilt"], bend["car_tilt"]), 4.0)
	assert_lt(maxf(worst["trailer_tilt"], bend["trailer_tilt"]), 4.0)
	assert_between(worst["speed"], 25.0, 50.0)


func test_a_teleported_car_takes_the_trailer_along() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.teleport(Transform3D(Basis(Vector3.UP, 1.0), Vector3(40, 0.3, 800)))
	await wait_physics_frames(TICKS)
	assert_lt(_trailer.get_coupling().distance_to(_trailer.get_tow_ball(_car)), 0.08)
	assert_lt(_bend(), 2.0, "Straight behind")


func test_script_time_per_step_is_small() -> void:
	await _start("res://vehicles/hatchback.tscn")
	_car.throttle = 1.0
	await wait_physics_frames(TICKS)
	_trailer.set_physics_process(false)
	var start := Time.get_ticks_usec()
	for i in 600:
		_trailer._physics_process(1.0 / TICKS)
	var per_step := (Time.get_ticks_usec() - start) / 600.0
	gut.p("Script time of a towed trailer: %.0f microseconds per physics step" % per_step)
	assert_lt(per_step, 200.0)


func test_a_loaded_scooter_and_bike_ride_along() -> void:
	await _start("res://vehicles/hatchback.tscn")
	var scooter: Scooter = (load("res://vehicles/scooter.tscn") as PackedScene).instantiate()
	scooter.position = _trailer.global_position + Vector3(3, 0.3, 0)
	add_child_autofree(scooter)
	var bike: Bicycle = (load("res://vehicles/bicycle.tscn") as PackedScene).instantiate()
	bike.position = _trailer.global_position + Vector3(-3, 0.3, 0)
	add_child_autofree(bike)
	await wait_physics_frames(30)
	assert_true(_trailer.load_thing(scooter))
	assert_true(_trailer.load_thing(bike))
	_car.throttle = 1.0
	await wait_physics_frames(3 * TICKS)
	_car.throttle = 0.5
	var worst := 0.0
	for side: float in [1.0, -1.0]:
		_car.steer = side
		for i in 2 * TICKS:
			await get_tree().physics_frame
			for slot in 2:
				var thing := _trailer.cargo[slot]
				worst = maxf(worst, thing.global_position.distance_to(_trailer.get_slot_place(slot).origin))
	gut.p("Largest distance of a loaded thing from its place on the bed: %.4f m at %.0f km/h" % [
		worst, _car.get_speed_kmh()])
	assert_lt(worst, 0.01)
	assert_eq(_trailer.count_cargo(), 2, "Nothing fell off")
	assert_gt(scooter.global_basis.y.y, 0.99)
