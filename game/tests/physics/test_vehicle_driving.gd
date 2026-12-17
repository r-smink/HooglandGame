extends GutTest
## Drives the real car on a flat plane and checks that the handling stays in a sane range.

const TICKS: int = 60

var _car: RaycastVehicle


func before_each() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	var scene: PackedScene = load("res://vehicles/hatchback.tscn")
	_car = scene.instantiate()
	# Jolt limits a world boundary to 2 x 2 km, so start near the edge.
	_car.position = Vector3(0, 0.3, 900)
	add_child_autofree(_car)
	_car.has_driver = true
	await wait_physics_frames(2 * TICKS)


func _accelerate_to(speed_kmh: float) -> float:
	var ticks := 0
	_car.throttle = 1.0
	while _car.get_speed_kmh() < speed_kmh and ticks < 30 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	_car.throttle = 0.0
	return float(ticks) / TICKS


func _is_upright() -> bool:
	return _car.global_basis.y.dot(Vector3.UP) > 0.9


func test_rests_on_four_wheels() -> void:
	assert_eq(_car.get_grounded_wheel_count(), 4)
	assert_almost_eq(_car.position.y, 0.0, 0.08)
	assert_lt(_car.linear_velocity.length(), 0.05)


func test_acceleration_and_top_speed() -> void:
	var seconds := await _accelerate_to(100.0)
	gut.p("0-100 km/h: %.1f s" % seconds)
	assert_between(seconds, 4.0, 9.0)
	_car.throttle = 1.0
	await wait_physics_frames(30 * TICKS)
	assert_eq(_car.get_grounded_wheel_count(), 4)
	gut.p("Top speed: %.0f km/h" % _car.get_speed_kmh())
	assert_between(_car.get_speed_kmh(), 135.0, 170.0)
	assert_almost_eq(_car.position.x, 0.0, 2.0, "Drives straight")


func test_braking_distance() -> void:
	await _accelerate_to(100.0)
	var start := _car.position
	_car.brake = 1.0
	var ticks := 0
	while _car.get_forward_speed() > 1.0 and ticks < 20 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	var distance := start.distance_to(_car.position)
	gut.p("100-0 km/h: %.0f m" % distance)
	assert_between(distance, 20.0, 50.0)


func test_reverses_after_braking() -> void:
	_car.brake = 1.0
	await wait_physics_frames(3 * TICKS)
	assert_lt(_car.get_forward_speed(), -4.0)


func test_steers_right_without_rolling_over() -> void:
	await _accelerate_to(90.0)
	_car.throttle = 0.5
	_car.steer = 1.0
	var start_yaw := _car.rotation.y
	await wait_physics_frames(TICKS)
	var turned := rad_to_deg(angle_difference(start_yaw, _car.rotation.y))
	gut.p("After 1 s of full steering at 90 km/h: yaw %.0f, slip %.0f degrees" % [
		turned, rad_to_deg(_car.get_slip_angle())])
	assert_between(turned, -70.0, -15.0)
	await wait_physics_frames(2 * TICKS)
	assert_true(_is_upright())


func test_handbrake_slides_and_recovers() -> void:
	await _accelerate_to(70.0)
	_car.steer = 1.0
	await wait_physics_frames(15)
	_car.handbrake = true
	var largest := 0.0
	var start_yaw := _car.rotation.y
	for i in TICKS:
		await get_tree().physics_frame
		largest = maxf(largest, absf(rad_to_deg(_car.get_slip_angle())))
	gut.p("After 1 s of handbrake: largest slip %.0f, yaw %.0f degrees, %.0f km/h" % [
		largest, rad_to_deg(angle_difference(start_yaw, _car.rotation.y)), _car.get_speed_kmh()])
	assert_gt(largest, 15.0)
	_car.handbrake = false
	_car.steer = 0.0
	_car.throttle = 0.5
	await wait_physics_frames(2 * TICKS)
	gut.p("Slip 2 s later: %.0f degrees" % rad_to_deg(_car.get_slip_angle()))
	assert_lt(absf(rad_to_deg(_car.get_slip_angle())), 8.0)
	assert_true(_is_upright())


func test_parked_car_stays_put_on_a_slope() -> void:
	var slope := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 40)
	shape.shape = box
	slope.add_child(shape)
	slope.position = Vector3(100, 5, 0)
	slope.rotation.x = deg_to_rad(12.0)
	add_child_autofree(slope)
	_car.release_controls()
	_car.global_transform = Transform3D(slope.basis, slope.position + slope.basis.y * 0.7)
	await wait_physics_frames(2 * TICKS)
	var start := _car.position
	await wait_physics_frames(3 * TICKS)
	assert_gt(_car.position.y, 4.0, "The car is on the slope")
	assert_lt(start.distance_to(_car.position), 0.15)


func test_reset_puts_car_back_on_its_wheels() -> void:
	_car.rotation.z = PI
	_car.position.y = 2.0
	await wait_physics_frames(2 * TICKS)
	assert_false(_is_upright())
	_car.reset_upright()
	await wait_physics_frames(2 * TICKS)
	assert_true(_is_upright())
	assert_eq(_car.get_grounded_wheel_count(), 4)


func test_reset_from_a_ditch_returns_to_the_last_safe_place() -> void:
	var safe := _car.position
	_car.position += Vector3(5, -1.0, 0)
	_car.reset_upright()
	assert_lt(Vector2(_car.position.x - safe.x, _car.position.z - safe.z).length(), 0.5)
	assert_gt(_car.position.y, 0.5)
