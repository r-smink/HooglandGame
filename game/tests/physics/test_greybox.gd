extends GutTest
## Drives over the hill and the stunt jump of the test level.

const TICKS: int = 60

var _car: RaycastVehicle


func before_each() -> void:
	var level: PackedScene = load("res://levels/greybox.tscn")
	add_child_autofree(level.instantiate())
	var scene: PackedScene = load("res://vehicles/hatchback.tscn")
	_car = scene.instantiate()


func _start_at(position: Vector3) -> void:
	_car.position = position
	add_child_autofree(_car)
	_car.has_driver = true
	await wait_physics_frames(30)
	_car.throttle = 1.0


func test_hill_can_be_climbed() -> void:
	await _start_at(Vector3(180, 0.1, -30))
	var highest := 0.0
	for i in 10 * TICKS:
		await get_tree().physics_frame
		highest = maxf(highest, _car.position.y)
		if _car.position.z < -105.0:
			break
	assert_lt(_car.position.z, -105.0)
	assert_between(highest, 4.8, 7.0)


func test_stunt_jump_lands_on_the_wheels() -> void:
	await _start_at(Vector3(0, 0.1, -130))
	var air_ticks := 0
	for i in 8 * TICKS:
		await get_tree().physics_frame
		if _car.position.z < -202.0 and _car.get_grounded_wheel_count() == 0:
			air_ticks += 1
			_car.throttle = 0.0
		if air_ticks > 0 and _car.get_grounded_wheel_count() == 4:
			break
	gut.p("Air time: %.2f s, landed at z %.0f" % [float(air_ticks) / TICKS, _car.position.z])
	assert_gt(air_ticks, 20)
	await wait_physics_frames(TICKS)
	assert_gt(_car.global_basis.y.dot(Vector3.UP), 0.9)
