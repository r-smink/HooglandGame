extends GutTest
## The player with the body of another hero, on a flat floor.

const TICKS: int = 60
const LOOK: Dictionary = {"hair_style": "ponytail", "top": "#d98a5b"}

var _root: Node3D
var _player: Player
var _camera: FollowCamera


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera


func after_each() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")


func _get_look(height: float) -> Dictionary:
	var look := LOOK.duplicate()
	look["height"] = height
	return look


func _get_body() -> Boone:
	var visual := _player.get_node("%Visual")
	assert_eq(visual.get_child_count(), 1, "One body")
	return visual.get_child(0)


func _get_capsule() -> CollisionShape3D:
	return _player.get_node("Shape")


func test_a_hero_without_a_look_keeps_the_plain_body() -> void:
	_root.add_child(_player)
	_player.set_hero(&"jorrit", {})
	assert_false(_get_body() is PersonVisual)
	assert_almost_eq((_get_capsule().shape as CapsuleShape3D).height, 1.8, 0.001)
	assert_almost_eq(_camera.foot_height, 1.65, 0.001)


func test_hero_before_and_after_entering_the_tree() -> void:
	_player.set_hero(&"rosan", _get_look(1.72))
	_root.add_child(_player)
	assert_true(_get_body() is PersonVisual)
	assert_almost_eq((_get_capsule().shape as CapsuleShape3D).height, 1.8 * 1.72 / 1.85, 0.01)
	_player.set_hero(&"rosan", {})
	assert_false(_get_body() is PersonVisual)
	assert_almost_eq(_camera.foot_height, 1.65, 0.001)
	_player.set_hero(&"jorrit", _get_look(1.84))
	assert_true(_get_body() is PersonVisual)


func test_small_and_tall_heroes_move_like_the_plain_body() -> void:
	_root.add_child(_player)
	for height: float in [1.3, 1.6, 2.0]:
		_player.set_hero(&"somebody", _get_look(height))
		_player.teleport(Vector3(0, 0.05, 0), 0.0)
		await wait_physics_frames(20)
		assert_true(_player.is_on_floor(), "%.1f m stands" % height)
		assert_almost_eq(_player.global_position.y, 0.0, 0.02)
		Input.action_press("move_forward")
		await wait_physics_frames(TICKS)
		assert_almost_eq(_player.velocity.length(), _player.data.walk_speed, 0.1)
		Input.action_press("sprint")
		await wait_physics_frames(TICKS)
		assert_almost_eq(_player.velocity.length(), _player.data.sprint_speed, 0.1)
		Input.action_release("sprint")
		Input.action_release("move_forward")
		var event := InputEventAction.new()
		event.action = "jump"
		event.pressed = true
		_player._unhandled_input(event)
		var highest := 0.0
		for i in TICKS:
			await get_tree().physics_frame
			highest = maxf(highest, _player.global_position.y)
		assert_almost_eq(highest, _player.data.jump_height, 0.2)
		assert_true(_player.is_on_floor())


func test_feet_stay_on_the_ground() -> void:
	_root.add_child(_player)
	for height: float in [1.3, 1.6, 2.0]:
		_player.set_hero(&"somebody", _get_look(height))
		_player.teleport(Vector3.ZERO, 0.0)
		for sprint in 2:
			Input.action_press("move_forward")
			if sprint == 1:
				Input.action_press("sprint")
			for i in TICKS:
				await get_tree().physics_frame
				var lowest := INF
				for side: String in ["Right", "Left"]:
					var foot := _get_body().find_child("Foot" + side, true, false) as Node3D
					for corner: Vector3 in [Vector3(0, -0.115, -0.085), Vector3(0, -0.115, 0.085)]:
						lowest = minf(lowest, (foot.global_transform * corner).y)
				assert_between(lowest - _player.global_position.y, -0.02, 0.15, "%.1f m" % height)
		Input.action_release("sprint")
		Input.action_release("move_forward")


func test_car_hides_and_shows_the_body() -> void:
	_player.set_hero(&"rosan", _get_look(1.72))
	_root.add_child(_player)
	var car: RaycastVehicle = load("res://vehicles/hatchback.tscn").instantiate()
	_root.add_child(car)
	car.global_position = Vector3(5, 0.6, 0)
	await wait_physics_frames(30)
	_player.enter_vehicle(car)
	assert_false(_get_body().is_visible_in_tree())
	assert_true(_get_capsule().disabled)
	await wait_physics_frames(5)
	assert_true(_player.exit_vehicle())
	assert_true(_get_body().is_visible_in_tree())
	assert_false(_get_capsule().disabled)
