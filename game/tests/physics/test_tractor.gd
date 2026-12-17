extends GutTest
## Drives the real tractor on a flat plane, and checks that vehicles cannot hurt animals.

const TICKS: int = 60

var _tractor: RaycastVehicle


func before_each() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_tractor = (load("res://vehicles/tractor.tscn") as PackedScene).instantiate()
	_tractor.position = Vector3(0, 0.2, 0)
	add_child_autofree(_tractor)
	_tractor.has_driver = true
	await wait_physics_frames(2 * TICKS)


func _get_up() -> float:
	return _tractor.global_basis.y.dot(Vector3.UP)


func test_rests_on_its_wheels() -> void:
	assert_eq(_tractor.get_grounded_wheel_count(), 4)
	assert_almost_eq(_tractor.position.y, 0.0, 0.08)
	assert_gt(_get_up(), 0.998, "Stands level on wheels of two sizes")


func test_accelerates_and_brakes() -> void:
	_tractor.throttle = 1.0
	await wait_physics_frames(4 * TICKS)
	gut.p("After 4 s: %.0f km/h" % _tractor.get_speed_kmh())
	assert_gt(_tractor.get_speed_kmh(), 20.0)
	await wait_physics_frames(14 * TICKS)
	gut.p("Top speed: %.0f km/h" % _tractor.get_speed_kmh())
	assert_between(_tractor.get_speed_kmh(), 40.0, 50.0)
	var start := _tractor.position
	_tractor.throttle = 0.0
	_tractor.brake = 1.0
	var ticks := 0
	while _tractor.get_forward_speed() > 0.5 and ticks < 10 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	var distance := start.distance_to(_tractor.position)
	gut.p("Braking distance: %.0f m" % distance)
	assert_between(distance, 4.0, 25.0)


func test_stays_upright_in_sharp_turns() -> void:
	_tractor.throttle = 1.0
	await wait_physics_frames(10 * TICKS)
	var lowest := 1.0
	for side: float in [1.0, -1.0, 1.0]:
		_tractor.steer = side
		for i in 2 * TICKS:
			await get_tree().physics_frame
			lowest = minf(lowest, _get_up())
	gut.p("Largest lean: %.0f degrees" % rad_to_deg(acos(lowest)))
	assert_gt(lowest, 0.97)


func test_turns_tightly_at_walking_pace() -> void:
	_tractor.steer = 1.0
	_tractor.throttle = 0.25
	await wait_physics_frames(2 * TICKS)
	var start := _tractor.rotation.y
	await wait_physics_frames(2 * TICKS)
	assert_gt(absf(rad_to_deg(angle_difference(start, _tractor.rotation.y))), 25.0)


func test_drives_over_a_slope_without_tipping() -> void:
	var slope := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	slope.add_child(shape)
	slope.position = Vector3(100, 10, 0)
	slope.rotation.z = deg_to_rad(20.0)
	add_child_autofree(slope)
	_tractor.global_transform = Transform3D(slope.basis, slope.position + slope.basis.y * 0.7 + Vector3(0, 0, 20))
	_tractor.throttle = 0.6
	var lowest := 1.0
	for i in 3 * TICKS:
		await get_tree().physics_frame
		lowest = minf(lowest, _tractor.global_basis.y.dot(slope.basis.y))
	assert_gt(lowest, 0.95)


## Drives at the cows as fast as possible, with the throttle down all the time.
func _drive_at_cows(vehicle: RaycastVehicle) -> float:
	var settings: FarmData = load("res://farm/data/farm.tres")
	var herd := Herd.create({"name": "test", "kind": "cow", "own": false, "breed": 0,
		"animals": [[0.0, -120.0, 2.5], [1.0, -190.0, 9.0], [-3.0, -240.0, 6.0]]}, settings)
	add_child_autofree(herd)
	vehicle.global_position = Vector3(0, 0.3, 0)
	var nearest := INF
	for i in 20 * TICKS:
		vehicle.throttle = 1.0
		herd.update(vehicle.global_position, vehicle, 1.0 / TICKS)
		await get_tree().physics_frame
		for index in herd.animals.size():
			var offset := vehicle.global_transform.affine_inverse() * herd.get_animal_position(index)
			var half := vehicle.data.body_size * 0.5
			var gap := Vector2(maxf(absf(offset.x) - half.x, 0.0), maxf(absf(offset.z) - half.z, 0.0)).length()
			nearest = minf(nearest, gap)
	gut.p("Nearest to a cow: %.2f m, travelled %.0f m" % [nearest, -vehicle.global_position.z])
	return nearest


func test_tractor_cannot_hurt_a_cow() -> void:
	assert_gt(await _drive_at_cows(_tractor), 0.5)


func test_car_cannot_hurt_a_cow() -> void:
	_tractor.position.x = 400.0
	var car: RaycastVehicle = (load("res://vehicles/hatchback.tscn") as PackedScene).instantiate()
	car.position = Vector3(0, 0.3, 0)
	add_child_autofree(car)
	car.has_driver = true
	await wait_physics_frames(10)
	assert_gt(await _drive_at_cows(car), 0.5)
