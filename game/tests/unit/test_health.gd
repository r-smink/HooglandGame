extends GutTest
## Health, stamina and waking up, on a flat floor.

const HOME := Vector3(40, 0, 10)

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
	_player = autofree(load("res://player/player.tscn").instantiate())


func after_each() -> void:
	for action: String in ["move_forward", "interact"]:
		Input.action_release(action)
	GameState.reset()


func _add_player() -> void:
	_root.add_child(_player)
	await wait_physics_frames(10)


func _add_pass_out() -> PassOut:
	var pass_out: PassOut = load("res://player/pass_out.tscn").instantiate()
	pass_out.player = _player
	pass_out.get_home = func() -> Transform3D: return Transform3D(Basis(Vector3.UP, 1.0), HOME)
	_root.add_child(pass_out)
	return pass_out


func _hurt(amount: float) -> void:
	EventBus.player_hurt.emit(amount, &"test")


func _is_awake() -> bool:
	return not _player.is_down


func test_health_recovers_slowly_up_to_half() -> void:
	var data := PlayerData.new()
	var health := Health.new(data)
	health.hurt(90.0)
	health.update(data.health_recovery_delay * 0.5)
	assert_almost_eq(health.current, 10.0, 0.001, "Waits first")
	for i in 600:
		health.update(0.1)
	assert_almost_eq(health.get_ratio(), data.health_recovery_limit, 0.001)
	health.heal(30.0)
	health.update(10.0)
	assert_almost_eq(health.current, 80.0, 0.001, "Food is not lost")
	health.heal(100.0)
	assert_eq(health.get_ratio(), 1.0)
	health.hurt(-5.0)
	assert_eq(health.get_ratio(), 1.0)
	health.hurt(500.0)
	assert_true(health.is_empty())


func test_data_file_has_the_agreed_numbers() -> void:
	var data: PlayerData = load("res://player/data/player_default.tres")
	assert_eq(data.health_capacity, 100.0)
	assert_eq(PassOut.get_costs(50.0, data), 5.0)
	assert_eq(PassOut.get_costs(12.34, data), 1.23)
	assert_eq(PassOut.get_costs(99999.0, data), 50.0)
	assert_eq(PassOut.get_costs(0.0, data), 0.0)


func test_hard_work_makes_tired_but_never_stops() -> void:
	await _add_player()
	assert_eq(_player.get_work_pace(), 1.0)
	EventBus.effort_spent.emit(30.0)
	assert_almost_eq(_player.stamina.current, 70.0, 0.01)
	EventBus.effort_spent.emit(500.0)
	assert_eq(_player.stamina.current, 0.0)
	assert_between(_player.get_work_pace(), 0.3, 0.9)
	Input.action_press("move_forward")
	await wait_physics_frames(20)
	assert_almost_eq(_player.velocity.length(), _player.data.walk_speed * _player.data.tired_walk_factor, 0.1)
	# Goes on working, and still gets better.
	for i in 150:
		EventBus.effort_spent.emit(0.1)
		await get_tree().physics_frame
	assert_false(_player.stamina.is_exhausted)
	assert_almost_eq(_player.velocity.length(), _player.data.walk_speed, 0.1)


func test_only_a_deep_fall_hurts() -> void:
	await _add_player()
	_player.teleport(Vector3(0, 2.5, 0), 0.0)
	await wait_physics_frames(60)
	assert_true(_player.is_on_floor())
	assert_eq(_player.health.current, 100.0)
	_player.teleport(Vector3(0, 6.0, 0), 0.0)
	await wait_physics_frames(60)
	assert_almost_eq(_player.health.current, 100.0 - 3.0 * _player.data.fall_damage_per_meter, 4.0)
	assert_false(_player.is_down)


func test_wakes_up_at_home_and_pays_the_doctor() -> void:
	await _add_player()
	var pass_out := _add_pass_out()
	var messages: Array[String] = []
	var listener := func(text: String) -> void: messages.append(text)
	EventBus.message_requested.connect(listener)
	watch_signals(_player)
	_hurt(60.0)
	_hurt(60.0)
	_hurt(60.0)
	assert_true(_player.is_down)
	assert_signal_emit_count(_player, "passed_out", 1)
	Input.action_press("move_forward")
	await wait_physics_frames(45)
	assert_almost_eq(_player.velocity.length(), 0.0, 0.01, "Lies still")
	await wait_until(_is_awake, 10.0)
	EventBus.message_requested.disconnect(listener)
	assert_true(_is_awake())
	assert_lt(_player.global_position.distance_to(HOME), 1.0)
	assert_eq(_player.health.get_ratio(), 1.0)
	assert_eq(_player.stamina.get_ratio(), 1.0)
	assert_eq(GameState.get_euros(), 45.0)
	assert_eq(messages.size(), 1)
	_hurt(99.0)
	assert_eq(_player.health.get_ratio(), 1.0, "Safe for a moment")
	await wait_seconds(1.5)
	assert_true(_player.can_act())
	assert_gt(_player.velocity.length(), 1.0, "Walks again")
	assert_false(pass_out.visible)


func test_wakes_up_after_a_crash_and_the_car_stays() -> void:
	await _add_player()
	_add_pass_out()
	var car: RaycastVehicle = load("res://vehicles/hatchback.tscn").instantiate()
	_root.add_child(car)
	car.global_position = Vector3(5, 0.6, 0)
	# Nowhere to step out.
	for side: Vector3 in [Vector3(1.6, 1, 0), Vector3(-1.6, 1, 0), Vector3(0, 1, 2.9), Vector3(0, 1, -2.9), Vector3(0, 3.2, 0)]:
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 2, 1)
		shape.shape = box
		wall.add_child(shape)
		_root.add_child(wall)
		wall.position = Vector3(5, 0, 0) + side
	await wait_physics_frames(20)
	_player.enter_vehicle(car)
	assert_true(_player.is_driving())
	_hurt(100.0)
	assert_true(_player.is_down)
	await wait_until(_is_awake, 10.0)
	assert_false(_player.is_driving())
	assert_false(car.has_driver)
	assert_lt(_player.global_position.distance_to(HOME), 1.0)
	assert_lt(car.global_position.distance_to(Vector3(5, 0, 0)), 2.0)
	assert_false((_player.get_node("Shape") as CollisionShape3D).disabled)


func test_nothing_hurts_while_loading() -> void:
	await _add_player()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_hurt(100.0)
	assert_false(_player.is_down)
	assert_eq(_player.health.get_ratio(), 1.0)


func test_wakes_up_without_help() -> void:
	await _add_player()
	_hurt(100.0)
	await wait_physics_frames(int(Player.MAX_DOWN_SECONDS * 60.0) + 90)
	assert_true(_player.can_act())


func test_health_and_stamina_are_saved() -> void:
	GameState.extra["health"] = 0.4
	GameState.extra["stamina"] = 0.5
	await _add_player()
	assert_almost_eq(_player.health.get_ratio(), 0.4, 0.001)
	assert_lt(_player.stamina.get_ratio(), 0.6)
	_hurt(20.0)
	assert_almost_eq(float(GameState.extra["health"]), 0.2, 0.001)


func test_old_and_empty_saves_start_full() -> void:
	GameState.extra["health"] = 0.0
	GameState.extra["stamina"] = "broken"
	await _add_player()
	assert_eq(_player.health.get_ratio(), 1.0)
	assert_eq(_player.stamina.get_ratio(), 1.0)


func test_food_heals() -> void:
	await _add_player()
	var economy: Economy = load("res://economy/economy.tscn").instantiate()
	economy.player = _player
	_root.add_child(economy)
	_hurt(50.0)
	EventBus.effort_spent.emit(80.0)
	assert_false(economy.eat(), "No food")
	assert_eq(_player.health.current, 50.0)
	GameState.add_item(&"bread")
	assert_true(economy.eat())
	assert_eq(_player.health.current, 50.0 + _player.data.food_health)
	EventBus.effort_spent.emit(80.0)
	await wait_physics_frames(2)
	assert_eq(_player.stamina.get_ratio(), 1.0, "Endless for a minute")


func test_hud_shows_both_bars() -> void:
	var hud: Hud = load("res://ui/hud.tscn").instantiate()
	_root.add_child(hud)
	await _add_player()
	var edge: ColorRect = hud.get_node("Root/HurtEdge")
	var bar: ProgressBar = hud.get_node("%HealthBar")
	assert_true(bar.is_visible_in_tree())
	assert_true((hud.get_node("%StaminaBar") as ProgressBar).is_visible_in_tree())
	assert_false(edge.visible)
	_hurt(40.0)
	await wait_process_frames(3)
	assert_true(edge.visible, "Flash")
	assert_almost_eq(bar.value, 0.6, 0.01)
	await wait_seconds(1.0)
	assert_false(edge.visible)
	_hurt(45.0)
	await wait_seconds(1.0)
	assert_true(edge.visible, "Stays with low health")
