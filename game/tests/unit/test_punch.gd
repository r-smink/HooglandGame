extends GutTest
## Punching: who is hit, who is not, and when it is allowed.

const PERSON: PackedScene = preload("res://people/person.tscn")


class Dummy extends AnimatableBody3D:
	var hits: Array[float] = []
	var hit_from := Vector3.INF

	func take_hit(from: Vector3, strength: float) -> void:
		hits.append(strength)
		hit_from = from


var _root: Node3D
var _player: Player


func before_each() -> void:
	GameState.reset()
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	_player = load("res://player/player.tscn").instantiate()
	_root.add_child(_player)
	await wait_physics_frames(5)


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()


func _add_dummy(at: Vector3) -> Dummy:
	var dummy := Dummy.new()
	dummy.collision_layer = PhysicsLayers.CHARACTERS
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	dummy.add_child(shape)
	dummy.position = at
	_root.add_child(dummy)
	return dummy


func _add_person(kind: String, at: Vector3) -> Person:
	var person: Person = PERSON.instantiate()
	person.player = _player
	person.setup({"id": "test", "kind": kind, "look": {}}, Transform3D(Basis.IDENTITY, at), "Test")
	_root.add_child(person)
	return person


func _punch() -> void:
	var event := InputEventAction.new()
	event.action = "attack"
	event.pressed = true
	_player._unhandled_input(event)


func _get_effort() -> float:
	return _player.stamina.capacity - _player.stamina.current


func test_hits_the_nearest_in_front() -> void:
	var near := _add_dummy(Vector3(0.2, 0, -1.0))
	var far := _add_dummy(Vector3(-0.2, 0, -1.35))
	var behind := _add_dummy(Vector3(0, 0, 0.9))
	await wait_physics_frames(3)
	_punch()
	assert_eq(near.hits.size(), 0, "The arm is still on its way")
	assert_almost_eq(_get_effort(), _player.data.punch_effort, 0.01)
	_punch()
	await wait_seconds(0.3)
	assert_eq(near.hits, [1.0] as Array[float], "One hit for two quick clicks")
	assert_almost_eq(near.hit_from.x, _player.global_position.x, 0.01)
	assert_eq(far.hits.size() + behind.hits.size(), 0)
	await wait_seconds(0.3)
	EventBus.effort_spent.emit(500.0)
	_punch()
	await wait_seconds(0.3)
	assert_eq(near.hits.size(), 2, "Also when tired")
	assert_lt(near.hits[1], 1.0)


func test_misses_out_of_reach_and_through_a_wall() -> void:
	var far := _add_dummy(Vector3(0, 0, -2.6))
	var hidden := _add_dummy(Vector3(0, 0, -1.3))
	var wall := StaticBody3D.new()
	wall.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 3, 0.1)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 1.5, -0.7)
	_root.add_child(wall)
	await wait_physics_frames(3)
	_punch()
	await wait_seconds(0.5)
	assert_eq(far.hits.size() + hidden.hits.size(), 0)


func test_friends_step_back_and_are_not_hit() -> void:
	var friend := _add_person("adult", Vector3(0, 0, -1.1))
	assert_false(friend.has_method("take_hit"))
	if not friend.has_method("shy_away"):
		pending("Person.shy_away() is not merged yet")
		return
	watch_signals(EventBus)
	await wait_physics_frames(3)
	_punch()
	await wait_seconds(0.5)
	assert_signal_emitted(EventBus, "message_requested")
	assert_lt(friend.global_position.z, -1.5)
	await wait_seconds(3.0)
	assert_almost_eq(friend.global_position.z, -1.1, 0.1, "Comes back")


func test_never_near_a_child() -> void:
	for kind: String in ["child", "baby"]:
		var child := _add_person(kind, Vector3(2, 0, 2))
		var dummy := _add_dummy(Vector3(0, 0, -1.0))
		await wait_physics_frames(3)
		_punch()
		await wait_seconds(0.4)
		assert_eq(dummy.hits.size(), 0, kind)
		assert_eq(_get_effort(), 0.0)
		child.free()
		dummy.free()


func test_not_while_something_else_uses_the_button() -> void:
	_player.can_punch = func() -> bool: return false
	_punch()
	assert_eq(_get_effort(), 0.0, "The air rifle or a dialogue")
	_player.can_punch = Callable()
	var click := InputEventMouseButton.new()
	click.device = -1
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player._unhandled_input(click)
	assert_eq(_get_effort(), 0.0, "This click only captures the mouse")
	_player.is_down = true
	_punch()
	assert_eq(_get_effort(), 0.0)


func test_arms_in_turn_for_every_body() -> void:
	# The plain body of the scene, and the body of a friend.
	for look: Dictionary in [{}, {"height": 1.84}]:
		var hero := "plain" if look.is_empty() else "jorrit"
		_player.set_hero(&"jorrit", look)
		await wait_physics_frames(40)
		var arms: Array[Node3D] = []
		for side: String in ["Right", "Left"]:
			arms.append(_player.get_node("%Visual").find_child("Arm" + side, true, false) as Node3D)
		var used: Array[int] = []
		for i in 2:
			_punch()
			await wait_physics_frames(roundi(_player.data.punch_hit_seconds * 60.0) + 1)
			used.append(0 if arms[0].rotation.x > arms[1].rotation.x else 1)
			assert_gt(maxf(arms[0].rotation.x, arms[1].rotation.x), 1.2, "%s stretches an arm" % hero)
			await wait_physics_frames(40)
			assert_lt(maxf(arms[0].rotation.x, arms[1].rotation.x), 0.3, "%s lowers it again" % hero)
		assert_ne(used[0], used[1], "Left and right")


func test_sound_is_soft_and_ends_quiet() -> void:
	var sound := Punch.get_sound()
	var loudest := 0
	for i in range(0, sound.data.size(), 2):
		loudest = maxi(loudest, absi(sound.data.decode_s16(i)))
	assert_between(loudest, 8000, 32000)
	assert_lt(absi(sound.data.decode_s16(sound.data.size() - 2)), 300)
