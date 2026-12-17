extends GutTest
## Plays the real main scene through simulated input.

const TICKS: int = 60
const ACTIONS: Array[String] = ["move_forward", "sprint", "vehicle_accelerate"]

var _main: Node
var _player: Player
var _car: RaycastVehicle


func before_each() -> void:
	var scene: PackedScene = load("res://core/main.tscn")
	_main = scene.instantiate()
	_main.set("test_level", load("res://levels/greybox.tscn"))
	add_child_autofree(_main)
	_player = _main.get_node("%Player")
	_car = _main.get_node("%Hatchback")
	await wait_physics_frames(30)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_player._unhandled_input(event)


func test_stands_on_the_ground() -> void:
	assert_true(_player.is_on_floor())


func test_walks_and_sprints() -> void:
	Input.action_press("move_forward")
	await wait_physics_frames(30)
	assert_almost_eq(_player.velocity.length(), _player.data.walk_speed, 0.1)
	assert_lt(_player.velocity.z, 0.0, "Forward is away from the camera")
	Input.action_press("sprint")
	await wait_physics_frames(30)
	assert_almost_eq(_player.velocity.length(), _player.data.sprint_speed, 0.1)
	assert_lt(_player.stamina.get_ratio(), 1.0)


func test_jump_height() -> void:
	var ground := _player.position.y
	var highest := ground
	_tap("jump")
	for i in TICKS:
		await get_tree().physics_frame
		highest = maxf(highest, _player.position.y)
	assert_almost_eq(highest - ground, _player.data.jump_height, 0.2)
	assert_true(_player.is_on_floor())


func test_walks_up_a_curb() -> void:
	# The south west pavement ends at z 93 and is 0.1 m high. Houses end before z 85.
	_player.position = Vector3(-50, 0.05, 95)
	Input.action_press("move_forward")
	await wait_physics_frames(TICKS)
	assert_lt(_player.position.z, 92.5)
	assert_almost_eq(_player.position.y, 0.1, 0.03)


func test_enter_drive_and_exit() -> void:
	_tap("interact")
	assert_false(_player.is_driving(), "The car is out of reach")
	_player.global_position = _car.global_position + Vector3(-1.6, 0.05, 0)
	await wait_physics_frames(5)
	_tap("interact")
	assert_true(_player.is_driving())
	assert_true(_car.has_driver)

	var start := _car.global_position
	Input.action_press("vehicle_accelerate")
	await wait_physics_frames(2 * TICKS)
	Input.action_release("vehicle_accelerate")
	assert_gt(start.distance_to(_car.global_position), 5.0)

	_tap("interact")
	assert_false(_player.is_driving())
	assert_false(_car.has_driver)
	await wait_physics_frames(3 * TICKS)
	assert_lt(_car.linear_velocity.length(), 0.1, "The empty car stops")
	assert_almost_eq(_player.position.y, 0.0, 0.1)


func test_exit_uses_the_free_side() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 3, 8)
	shape.shape = box
	wall.add_child(shape)
	_main.add_child(wall)
	wall.global_position = _car.global_position + Vector3(-1.5, 1.5, 0)
	await wait_physics_frames(3)
	_player.enter_vehicle(_car)
	await wait_physics_frames(3)
	assert_true(_player.exit_vehicle())
	assert_gt(_player.global_position.x, _car.global_position.x)
