extends GutTest
## Walks through the homes with the real player and camera.

const PLAYER_RADIUS: float = 0.35

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager
var _entered: Array[String] = []


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera
	_root.add_child(_player)
	_camera.follow_player(_player)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	_root.add_child(_homes)
	_entered.clear()
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	Input.action_release("move_forward")
	EventBus.game_event.disconnect(_on_game_event)


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"home_entered":
		_entered.append(data["home"])


func _enter(household: StringName) -> void:
	_player.teleport(_homes.get_entrance(household), 0.0)
	await _homes.enter(household)
	await wait_physics_frames(10)


func _get_local() -> Vector3:
	return _homes._get_interior_transform(_homes.get_current_home()).affine_inverse() * _player.global_position


## Walks straight to each point, in meters from the entrance door. Returns false when the player gets stuck.
func _walk(points: Array[Vector3]) -> bool:
	for point in points:
		var target := _homes._get_interior_transform(_homes.get_current_home()) * point
		var ticks := 0
		Input.action_press("move_forward")
		while Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z).length() > 0.2:
			var way := target - _player.global_position
			_camera.yaw = atan2(-way.x, -way.z)
			await get_tree().physics_frame
			ticks += 1
			if ticks > 600:
				Input.action_release("move_forward")
				gut.p("Stuck at %s on the way to %s" % [_get_local(), point])
				return false
		Input.action_release("move_forward")
		await wait_physics_frames(5)
		if absf(_get_local().y - point.y) > 0.15:
			gut.p("At %s instead of %s" % [_get_local(), point])
			return false
	return true


func test_every_spot_is_free_and_on_a_floor() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = 1.8
	var homes := HomeManager.load_homes()
	for household in homes:
		await _enter(household)
		assert_eq(_homes.get_current_home(), household)
		var space := _root.get_world_3d().direct_space_state
		for spot: String in homes[household]["spots"]:
			var at := WorldPoints.resolve("home_%s_%s" % [household, spot]).origin
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD)
			var hit := space.intersect_ray(ray)
			assert_false(hit.is_empty(), "Floor below %s %s" % [household, spot])
			if not hit.is_empty():
				assert_almost_eq(float(hit["position"].y), at.y, 0.02, "%s %s" % [household, spot])
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
			query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
			assert_true(space.intersect_shape(query, 1).is_empty(), "%s %s is free" % [household, spot])


func test_door_round_trip() -> void:
	for household: StringName in [&"rodel", &"supermarket", HomeManager.FARM]:
		await _enter(household)
		assert_true(_homes.is_inside())
		assert_true(_player.is_on_floor())
		assert_eq(_entered[-1], String(household))
		assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
		var distance := _camera.foot_distance
		await _homes.leave()
		assert_false(_homes.is_inside())
		assert_gt(_camera.foot_distance, distance, "The camera is back to normal")
		var door := _homes.get_entrance(household)
		assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
		assert_lt(_player.global_position.y, 5.0)


func test_doors_can_be_used_with_the_interact_button() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	_player.teleport(_homes.get_entrance(&"kenn"), 0.0)
	await wait_physics_frames(10)
	_player._unhandled_input(event)
	await wait_until(_homes.is_inside, 10.0)
	assert_eq(_homes.get_current_home(), &"kenn")
	await wait_seconds(0.5)
	assert_true(await _walk([Vector3(0, 0, -0.5)]))
	await wait_physics_frames(5)
	_player._unhandled_input(event)
	await wait_until(func() -> bool: return not _homes.is_inside(), 10.0)
	assert_false(_homes.is_inside())


func test_teleport_out_of_a_home_restores_everything() -> void:
	await _enter(&"kenn")
	_player.teleport(Vector3(400, 0, 400), 0.0)
	await wait_physics_frames(5)
	assert_false(_homes.is_inside())
	assert_true(_player.get_node("%Visual").visible)
	await wait_seconds(1.0)
	assert_null(_homes.get_node_or_null("Interior"), "The interior is gone when far away")


func test_loaded_game_inside_a_home() -> void:
	_player.teleport(_homes.get_spot(&"smink_bik", "living").origin, 0.0)
	await wait_physics_frames(20)
	assert_eq(_homes.get_current_home(), &"smink_bik")
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)


func test_walk_to_the_second_floor() -> void:
	var up: Array[Vector3] = []
	for level in 2:
		var y := 3.0 * level
		up.append_array([Vector3(0.78, y, -2.0), Vector3(0.78, y + 1.5, -5.1), Vector3(-0.78, y + 1.5, -5.1),
				Vector3(-0.78, y + 3.0, -1.4), Vector3(0.6, y + 3.0, -1.2)] as Array[Vector3])
	await _enter(&"degraaf")
	assert_eq(_entered.size(), 0, "The stairwell is not the apartment")
	var path := up.duplicate()
	path.append_array([Vector3(4.2, 6, -1.1), Vector3(4.2, 6, -5.6), Vector3(7.9, 6, -6.4)] as Array[Vector3])
	assert_true(await _walk(path), "Stairs and gallery of degraaf")
	assert_eq(_entered, ["degraaf"] as Array[String])

	await _enter(&"tolsma")
	path = up.duplicate()
	path.append_array([Vector3(2.5, 6, -1.2), Vector3(2.6, 6, -3.6), Vector3(5.2, 6, -3.9), Vector3(5.2, 6, 1.0)] as Array[Vector3])
	assert_true(await _walk(path), "Stairs, apartment and balcony of tolsma")
	assert_eq(_entered, ["degraaf", "tolsma"] as Array[String])


func test_walk_up_the_stairs_of_every_house() -> void:
	var paths: Dictionary[StringName, Array] = {
		&"rodel": [Vector3(-0.2, 0, -1.2), Vector3(-1.3, 0, -1.1), Vector3(-1.3, 3, -6.3), Vector3(0.3, 3, -6.3), Vector3(2.3, 3, -6.4), Vector3(4.1, 3, -7.0)],
		&"smink_koop": [Vector3(0.2, 0, -3.4), Vector3(-1.5, 0, -8.3), Vector3(3.8, 3, -8.3), Vector3(3.6, 3, -7.0), Vector3(2.2, 3, -7.0), Vector3(2.2, 3, -5.4)],
		&"vanleeuwen": [Vector3(-0.75, 0, -3.0), Vector3(-0.75, 0, -4.88), Vector3(4.6, 3, -4.88), Vector3(4.55, 3, -3.2), Vector3(1.8, 3, -2.0)],
		&"smink_bik": [Vector3(1.9, 0, -1.3), Vector3(1.9, 3, -6.6), Vector3(0.2, 3, -6.4), Vector3(0.2, 3, -3.0), Vector3(-2.2, 3, -3.0)],
		&"kenn": [Vector3(0, 0, -2.0), Vector3(0, 3, -7.4), Vector3(0, 3, -7.8), Vector3(-2.6, 3, -7.8)],
		&"vastenburg": [Vector3(-0.35, 0, -1.6), Vector3(-0.35, 0, -7.0), Vector3(1.14, 0, -6.9), Vector3(1.14, 3, -1.2), Vector3(-0.4, 3, -1.4), Vector3(-0.4, 3, -2.2), Vector3(-2.8, 3, -2.2), Vector3(-0.4, 3, -2.2), Vector3(-0.4, 3, -5.4), Vector3(-2.3, 3, -5.4), Vector3(-3.0, 3, -6.8), Vector3(-2.3, 3, -5.4), Vector3(-0.4, 3, -5.4), Vector3(-0.4, 3, -7.4)],
	}
	for household in paths:
		await _enter(household)
		var path: Array[Vector3] = []
		path.assign(paths[household])
		assert_true(await _walk(path), household)


func test_every_spot_on_the_ground_floor_can_be_reached() -> void:
	# From the front door through the doors of each house.
	var paths: Dictionary[StringName, Array] = {
		&"rodel": [Vector3(0.3, 0, -1.9), Vector3(2.2, 0, -1.9), Vector3(3.3, 0, -2.6), Vector3(3.0, 0, -5.0), Vector3(4.3, 0, -5.3), Vector3(4.3, 0, -6.5), Vector3(2.4, 0, -6.6), Vector3(-0.7, 0, -7.8)],
		&"smink_koop": [Vector3(0, 0, -1.3), Vector3(-2.2, 0, -1.3), Vector3(-3.5, 0, -2.5), Vector3(-1.6, 0, -4.4), Vector3(-1.6, 0, -6.2), Vector3(0.6, 0, -5.9)],
		&"vanleeuwen": [Vector3(0, 0, -2.0), Vector3(1.6, 0, -2.0), Vector3(0, 0, -2.0), Vector3(-0.75, 0, -3.5), Vector3(-0.75, 0, -6.4), Vector3(1.6, 0, -6.6)],
		&"smink_bik": [Vector3(0, 0, -5.8), Vector3(-1.6, 0, -6.4), Vector3(-2.7, 0, -6.0), Vector3(-2.7, 0, -4.4)],
		&"kenn": [Vector3(0, 0, -1.3), Vector3(-2.4, 0, -1.3), Vector3(-2.1, 0, -2.6), Vector3(-2.1, 0, -5.9), Vector3(-1.2, 0, -7.6), Vector3(0, 0, -7.8), Vector3(1.4, 0, -7.6)],
		&"vastenburg": [Vector3(-0.35, 0, -1.6), Vector3(-0.35, 0, -3.4), Vector3(-2.3, 0, -3.4), Vector3(-4.5, 0, -4.1), Vector3(-4.5, 0, -6.8), Vector3(-4.5, 0, -8.4), Vector3(-2.2, 0, -8.5), Vector3(-2.2, 0, -9.3), Vector3(-1.85, 0, -10.4), Vector3(-2.2, 0, -9.0), Vector3(-1.2, 0, -7.6), Vector3(-0.35, 0, -5.0)],
		&"supermarket": [Vector3(0.6, 0, -4.6), Vector3(4.6, 0, -4.2), Vector3(4.6, 0, -3.3), Vector3(0.6, 0, -4.6), Vector3(-1.25, 0, -8.6), Vector3(-1.25, 0, -13.2)],
		&"farm": [Vector3(0, 0, -2.0), Vector3(-1.9, 0, -2.0), Vector3(-1.9, 0, -4.8), Vector3(-4.2, 0, -5.0), Vector3(-4.2, 0, -5.75), Vector3(-1.9, 0, -4.8), Vector3(-1.9, 0, -2.0), Vector3(0, 0, -2.0), Vector3(0, 0, -5.3), Vector3(2.0, 0, -5.3), Vector3(3.1, 0, -3.2)],
	}
	for household in paths:
		await _enter(household)
		var path: Array[Vector3] = []
		path.assign(paths[household])
		assert_true(await _walk(path), household)
