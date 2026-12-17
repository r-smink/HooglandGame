extends GutTest
## Fuel use of the real car, and the pump with a player next to it.

const TICKS: int = 60
const SAVE_FILE: String = "user://test_saves/fuel.json"

var _economy: Economy
var _player: Player
var _car: RaycastVehicle
var _tractor: RaycastVehicle
var _pump: Interactable
var _bought: Array[Dictionary] = []
var _entered: Array[StringName] = []
var _messages: Array[String] = []


func before_each() -> void:
	GameState.reset()
	_bought.clear()
	_entered.clear()
	_messages.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	var car_scene: PackedScene = load("res://vehicles/hatchback.tscn")
	_car = car_scene.instantiate()
	_car.position = Vector3(0, 0.3, 900)
	add_child_autofree(_car)
	# The real tractor belongs to the farm, a car with other data is enough here.
	_tractor = car_scene.instantiate()
	_tractor.name = "Tractor"
	_tractor.data = _car.data.duplicate()
	_tractor.data.type_id = &"tractor"
	_tractor.data.fuel_type = &"diesel"
	_tractor.data.fuel_capacity = 80.0
	_tractor.data.start_fuel = 8.0
	_tractor.position = Vector3(20, 0.3, 900)
	add_child_autofree(_tractor)
	var player_scene: PackedScene = load("res://player/player.tscn")
	_player = player_scene.instantiate()
	_player.position = Vector3(-10, 0.1, 890)
	add_child_autofree(_player)
	var scene: PackedScene = load("res://economy/economy.tscn")
	_economy = scene.instantiate()
	_economy.player = _player
	_economy.vehicles = [_car, _tractor]
	add_child_autofree(_economy)
	_pump = _economy.station.get_node("%PumpNorth")
	EventBus.game_event.connect(_on_game_event)
	EventBus.message_requested.connect(_on_message)
	await wait_physics_frames(TICKS)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.message_requested.disconnect(_on_message)
	Input.action_release("interact")
	Input.action_release("refuel")
	SaveGame.delete(SAVE_FILE)
	DirAccess.remove_absolute(SAVE_FILE.get_base_dir())
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"fuel_bought":
		_bought.append(data)
	elif event == &"vehicle_entered":
		_entered.append(data["vehicle"])


func _on_message(text: String) -> void:
	_messages.append(text)


func _at_station(offset: Vector3) -> Vector3:
	return _economy.station.global_transform * offset


func _park(vehicle: RaycastVehicle) -> void:
	vehicle.teleport(_economy.station.global_transform * Transform3D(Basis.IDENTITY, Vector3(-2.6, 0.1, 0.0)))


## Stands beside the pump and holds the key.
func _hold_pump(seconds: float) -> void:
	_player.teleport(_at_station(Vector3(-1.1, 0.1, -1.6)), 0.0)
	await wait_physics_frames(5)
	Input.action_press("interact")
	_pump.interact(_player)
	await wait_physics_frames(roundi(seconds * TICKS))


func test_car_uses_fuel_over_distance() -> void:
	_car.has_driver = true
	var start := _car.position
	_car.throttle = 1.0
	await wait_physics_frames(40 * TICKS)
	var kilometers := start.distance_to(_car.position) / 1000.0
	gut.p("Used %.2f l over %.2f km" % [14.0 - _car.fuel_liters, kilometers])
	assert_gt(kilometers, 1.0)
	assert_almost_eq(14.0 - _car.fuel_liters, kilometers * _car.data.fuel_per_km, 0.02)


func test_parked_vehicle_uses_nothing() -> void:
	_car.linear_velocity = Vector3(0, 0, -5)
	await wait_physics_frames(TICKS)
	assert_eq(_car.fuel_liters, 14.0)


func test_empty_car_drives_at_walking_pace() -> void:
	_player.enter_vehicle(_car)
	_car.fuel_liters = 0.0
	assert_has(_messages, tr("FUEL_EMPTY"))
	Input.action_press("vehicle_accelerate")
	await wait_physics_frames(10 * TICKS)
	assert_between(_car.get_speed_kmh(), 6.0, 8.5)
	Input.action_release("vehicle_accelerate")
	Input.action_press("vehicle_brake")
	await wait_physics_frames(10 * TICKS)
	Input.action_release("vehicle_brake")
	assert_between(_car.get_speed_kmh(), 6.0, 8.5)
	assert_lt(_car.get_forward_speed(), 0.0)


func test_running_empty_at_speed_slows_down() -> void:
	_car.has_driver = true
	_car.throttle = 1.0
	_car.linear_velocity = Vector3(0, 0, -10)
	_car.fuel_liters = 0.0
	await wait_physics_frames(15 * TICKS)
	assert_between(_car.get_speed_kmh(), 6.0, 9.0)


func test_entering_is_reported() -> void:
	_player.enter_vehicle(_tractor)
	assert_eq(_entered, [&"tractor"] as Array[StringName])


func test_add_fuel_never_overfills() -> void:
	assert_almost_eq(_car.add_fuel(100.0), 31.0, 0.0001)
	assert_eq(_car.fuel_liters, 45.0)
	assert_eq(_car.add_fuel(1.0), 0.0)
	assert_eq(_car.add_fuel(-5.0), 0.0)


func test_filling_on_foot_stops_on_release() -> void:
	_park(_car)
	await _hold_pump(2.0)
	assert_true(_economy.station.is_filling())
	assert_eq(_bought.size(), 0, "Reported when the filling stops")
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_eq(_bought.size(), 1)
	var sale := _bought[0]
	assert_eq(sale["fuel"], &"petrol")
	assert_eq(sale["vehicle"], &"car")
	assert_almost_eq(float(sale["liters"]), 8.0, 0.3)
	assert_almost_eq(_car.fuel_liters, 14.0 + float(sale["liters"]), 0.001)
	assert_almost_eq(GameState.get_euros(), 50.0 - float(sale["euros"]), 0.0001)
	assert_almost_eq(float(sale["euros"]), snappedf(float(sale["liters"]) * 2.09, 0.01), 0.0001)


func test_filling_stops_at_a_full_tank() -> void:
	_car.fuel_liters = 42.0
	_park(_car)
	await _hold_pump(3.0)
	assert_false(_economy.station.is_filling())
	assert_almost_eq(_car.fuel_liters, 45.0, 0.02)
	assert_eq(_bought.size(), 1)
	assert_almost_eq(GameState.get_euros(), 50.0 - 6.27, 0.0001)


func test_filling_stops_when_broke() -> void:
	GameState.pay(45.82)
	_park(_car)
	await _hold_pump(3.0)
	assert_false(_economy.station.is_filling())
	assert_eq(GameState.get_euros(), 0.0)
	assert_almost_eq(_car.fuel_liters, 16.0, 0.02)
	assert_has(_messages, tr("PUMP_NO_MONEY"))


func test_pump_without_a_vehicle_only_explains() -> void:
	await _hold_pump(1.0)
	assert_eq(_bought.size(), 0)
	assert_has(_messages, tr("PUMP_NO_VEHICLE"))


func test_filling_from_the_seat() -> void:
	_park(_car)
	await wait_physics_frames(TICKS)
	_player.enter_vehicle(_car)
	Input.action_press("refuel")
	await wait_physics_frames(TICKS)
	assert_true(_economy.station.is_filling())
	_car.linear_velocity = Vector3(0, 0, 4).rotated(Vector3.UP, _car.rotation.y)
	await wait_physics_frames(5)
	assert_eq(_bought.size(), 1, "Driving away stops the pump")


func test_seat_key_does_nothing_away_from_the_pump() -> void:
	_player.enter_vehicle(_car)
	Input.action_press("refuel")
	await wait_physics_frames(TICKS)
	assert_almost_eq(_car.fuel_liters, 14.0, 0.001)


func test_tractor_gets_red_diesel_after_the_flag() -> void:
	_park(_tractor)
	await _hold_pump(1.0)
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_eq(_bought[0]["fuel"], &"diesel")
	assert_eq(_messages.count(tr("PUMP_RED_HINT")), 1)
	GameState.set_flag(&"red_diesel")
	await _hold_pump(1.0)
	assert_string_contains(_pump.prompt_key, tr("FUEL_RED_DIESEL"))
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_eq(_bought[1]["fuel"], &"red_diesel")
	assert_almost_eq(float(_bought[1]["euros"]), snappedf(float(_bought[1]["liters"]) * 1.09, 0.01), 0.0001)
	assert_eq(_messages.count(tr("PUMP_RED_HINT")), 1)


func test_jerrycan_brings_diesel_to_the_tractor() -> void:
	GameState.add_item(&"jerrycan")
	_park(_car)
	await _hold_pump(0.5)
	Input.action_release("interact")
	assert_eq(_bought.size(), 1)
	assert_eq(_bought[0]["vehicle"], &"jerrycan")
	assert_eq(_bought[0]["liters"], 10.0)
	assert_almost_eq(GameState.get_euros(), 50.0 - 17.9, 0.0001)
	assert_eq(_car.fuel_liters, 14.0)
	var spout: JerrycanSpout = _tractor.get_node("JerrycanSpout")
	assert_true(spout.enabled)
	_player.teleport(_tractor.global_position + Vector3(1.9, 0.1, 1.5), 0.0)
	await wait_physics_frames(5)
	assert_eq(_player.get("_current_interactable"), spout)
	spout.interact(_player)
	assert_eq(_tractor.fuel_liters, 18.0)
	assert_eq(GameState.count_item(&"diesel_can"), 0.0)
	assert_eq(GameState.count_item(&"jerrycan"), 1.0)
	assert_false(spout.enabled)


func test_jerrycan_needs_enough_money() -> void:
	GameState.add_item(&"jerrycan")
	GameState.pay(40.0)
	await _hold_pump(0.2)
	assert_eq(GameState.get_euros(), 10.0)
	assert_eq(GameState.count_item(&"diesel_can"), 0.0)


func test_both_lanes_are_free() -> void:
	for lane: float in [-3.4, 2.6]:
		_car.teleport(_economy.station.global_transform * Transform3D(Basis.IDENTITY, Vector3(lane, 0.1, 12.0)))
		_car.has_driver = true
		_car.throttle = 0.4
		var ticks := 0
		while (_economy.station.global_transform.affine_inverse() * _car.global_position).z > -9.0 and ticks < 15 * TICKS:
			await get_tree().physics_frame
			ticks += 1
		var local := _economy.station.global_transform.affine_inverse() * _car.global_position
		assert_lt(local.z, -8.9, "Drove through lane %.1f" % lane)
		assert_almost_eq(local.x, lane, 0.3)


func test_food_gives_energy() -> void:
	GameState.add_item(&"coffee")
	_player.stamina.current = 1.0
	assert_true(_economy.eat())
	await wait_physics_frames(5)
	assert_gt(_player.stamina.get_ratio(), 0.98)
	assert_eq(GameState.count_item(&"coffee"), 0.0)
	assert_false(_economy.eat())


func test_supermarket_counter_follows_its_point() -> void:
	WorldPoints.register(&"home_supermarket_counter", Transform3D(Basis.IDENTITY, Vector3(-10, 300, 880)))
	await wait_seconds(1.5)
	var shop: Shop = _economy.get("_supermarket")
	assert_not_null(shop)
	if shop != null:
		assert_eq(shop.global_position, Vector3(-10, 300, 880))


func test_save_and_load_round_trip() -> void:
	var save_game := _economy.save_game
	assert_false(save_game.enabled, "Off in tests")
	assert_false(save_game.save())
	save_game.path = SAVE_FILE
	save_game.enabled = true
	await wait_physics_frames(5)
	GameState.earn(25.0)
	_car.fuel_liters = 3.25
	_player.enter_vehicle(_car)
	await wait_physics_frames(5)
	EventBus.mission_finished.emit(&"story_01")
	await wait_physics_frames(2)
	assert_true(SaveGame.has_save(SAVE_FILE))
	var saved_at := _car.global_position
	_player.exit_vehicle()
	GameState.reset()
	_car.fuel_liters = 40.0
	_car.teleport(Transform3D(Basis.IDENTITY, Vector3(50, 0.3, 800)))
	assert_true(save_game.load_state())
	assert_eq(GameState.get_euros(), 75.0)
	assert_almost_eq(_car.fuel_liters, 3.25, 0.0001)
	assert_lt(save_game.get_player_start().origin.distance_to(saved_at), 0.5)
	save_game.place_vehicles(null)
	assert_lt(_car.global_position.distance_to(saved_at), 0.5)
	assert_eq(_player.vehicle, _car)


func test_place_indoors_is_not_saved() -> void:
	var save_game := _economy.save_game
	save_game.path = SAVE_FILE
	save_game.enabled = true
	await wait_physics_frames(5)
	var outdoors := _player.global_position
	_player.teleport(Vector3(0, 300, 850), 0.0)
	await wait_physics_frames(5)
	assert_true(save_game.save())
	save_game.load_state()
	assert_lt(save_game.get_player_start().origin.distance_to(outdoors), 0.5)
