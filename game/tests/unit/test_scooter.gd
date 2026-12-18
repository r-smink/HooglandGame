extends GutTest
## The scooter with a player on flat ground: getting on and off, owning it, the delivery scooter, saving.

const TICKS: int = 60
const HERO: StringName = &"jorrit"

var _player: Player
var _owner: ScooterOwner
var _vehicles: Array[RaycastVehicle] = []
var _entered: Array[StringName] = []
var _messages: Array[String] = []
var _blips: Dictionary[StringName, Vector3] = {}


func before_each() -> void:
	GameState.reset()
	# The farm lies outside the ground of this test, the Sportlaan does not.
	GameState.hero = HERO
	_entered.clear()
	_messages.clear()
	_blips.clear()
	_vehicles = []
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = Vector3(0, 0.1, 900)
	add_child_autofree(_player)
	_owner = _add_owner()
	EventBus.game_event.connect(_on_game_event)
	EventBus.message_requested.connect(_on_message)
	EventBus.blip_changed.connect(_on_blip)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.message_requested.disconnect(_on_message)
	EventBus.blip_changed.disconnect(_on_blip)
	Input.action_release("vehicle_accelerate")
	Input.action_release("vehicle_brake")
	Input.action_release("refuel")
	GameState.reset()


func _add_owner() -> ScooterOwner:
	var made: ScooterOwner = (load("res://scooter/scooter_owner.tscn") as PackedScene).instantiate()
	made.player = _player
	made.vehicles = _vehicles
	add_child_autofree(made)
	return made


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"vehicle_entered":
		_entered.append(data["vehicle"])


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_blip(id: StringName, at: Vector3, _color: Color) -> void:
	_blips[id] = at


func _get_flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


func test_data_is_a_small_petrol_scooter() -> void:
	var data: VehicleData = load("res://vehicles/data/scooter.tres")
	assert_eq(data.type_id, &"scooter")
	assert_eq(data.fuel_type, &"petrol")
	assert_between(data.fuel_capacity, 4.0, 12.0)
	assert_lt(data.mass, 250.0)
	assert_eq(FuelSale.choose_fuel(data, false), &"petrol")


func test_meshes_are_built_once() -> void:
	var plain := ScooterBuilder.build(Color.RED, false)
	var boxed := ScooterBuilder.build(Color.RED, true)
	for part: String in ["body", "fork", "wheel"]:
		var mesh: ArrayMesh = plain[part]
		assert_gt(mesh.get_faces().size(), 30, part)
	var size: Vector3 = (plain["body"] as ArrayMesh).get_aabb().size
	assert_lt(size.x, 0.6, "A scooter is narrow")
	assert_gt((boxed["body"] as ArrayMesh).get_aabb().size.y, size.y + 0.2, "The box sticks out above the saddle")
	assert_same(ScooterBuilder.build(Color.RED, false)["body"], plain["body"])


func test_no_scooter_before_the_reward() -> void:
	assert_false(_owner.has_scooter())
	assert_eq(_vehicles.size(), 0)
	assert_false(GameState.extra.has(ScooterOwner.SAVE_KEY))


func test_the_flag_puts_a_scooter_at_home() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(2.0)
	assert_true(_owner.has_scooter())
	assert_true(_vehicles.has(_owner.scooter), "Missions and traffic know the scooter")
	var home := HomeManager.get_home_start(HERO).origin
	var car := HomeManager.get_home_parking(HERO).origin
	var at := _owner.scooter.global_position
	assert_lt(_get_flat_distance(at, home), 10.0, "Near the front door")
	assert_gt(_get_flat_distance(at, home), 2.0, "Not on the doormat")
	assert_gt(_get_flat_distance(at, car), 3.0, "Not on the car")
	assert_false(_owner.scooter.freeze)
	assert_eq(_owner.scooter.get_grounded_wheel_count(), 4)
	assert_lt(_blips[ScooterOwner.OWN_BLIP].distance_to(at), 0.5, "On the minimap")
	assert_false(_owner.scooter.has_box)


func test_getting_on_shows_the_hero_and_getting_off_hides_him() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var scooter := _owner.scooter
	_player.global_position = scooter.global_position + scooter.global_basis.x * -1.2
	await wait_physics_frames(5)
	assert_eq(_player._current_prompt, "PROMPT_ENTER_SCOOTER")
	_player._current_interactable.interact(_player)
	assert_eq(_player.vehicle, scooter)
	assert_true(scooter.has_rider(), "The hero sits on the scooter")
	assert_true(scooter.get_node("%Lean").get_child(-1) is PersonVisual, "With the body of the hero")
	assert_eq(_entered, [&"scooter"] as Array[StringName])
	await wait_process_frames(2)
	assert_eq(_blips[ScooterOwner.OWN_BLIP], Vector3.INF, "No blip while riding")
	Input.action_press("vehicle_accelerate")
	await _wait_seconds(1.5)
	Input.action_release("vehicle_accelerate")
	assert_gt(scooter.get_speed_kmh(), 15.0)
	Input.action_press("vehicle_brake")
	await _wait_seconds(1.0)
	Input.action_release("vehicle_brake")
	await _wait_seconds(1.0)
	assert_true(_player.exit_vehicle())
	assert_false(scooter.has_rider())
	assert_null(_player.vehicle)
	assert_between(_get_flat_distance(_player.global_position, scooter.global_position), 0.5, 2.0)
	await _wait_seconds(1.0)
	assert_true(_player.is_on_floor())
	assert_lt(scooter.linear_velocity.length(), 0.3, "The parked scooter stays put")


func test_boone_rides_as_himself() -> void:
	var scooter: Scooter = (load("res://vehicles/scooter.tscn") as PackedScene).instantiate()
	scooter.position = Vector3(30, 0.3, 900)
	add_child_autofree(scooter)
	scooter.seat_rider(Cast.BOONE, {})
	var rider: Node = scooter.get_node("%Lean").get_child(-1)
	assert_true(rider is Boone and not rider is PersonVisual)
	await wait_physics_frames(10)
	var feet: Node3D = rider.get_node("Hips/ThighRight/ShinRight/FootRight")
	var hips: Node3D = rider.get_node("Hips")
	assert_gt(hips.global_position.y, 0.7, "Sits on the saddle")
	assert_between(feet.global_position.y, 0.3, 0.6, "Right foot on the floor of the scooter")
	scooter.remove_rider()
	assert_false(scooter.has_rider())


func test_a_scooter_far_away_can_be_called_home() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var zone: Interactable = _owner.get_node("%ReturnZone")
	assert_false(zone.enabled, "Nothing to bring back when it is at home")
	var home := _owner.scooter.global_position
	_owner.scooter.teleport(Transform3D(Basis.IDENTITY, Vector3(300, 0.3, 300)))
	await _wait_seconds(1.0)
	assert_true(zone.enabled)
	assert_lt(_get_flat_distance(zone.global_position, home), 1.0)
	_player.global_position = zone.global_position + Vector3(0.5, -0.9, 0.5)
	await wait_physics_frames(5)
	assert_eq(_player._current_prompt, "PROMPT_SCOOTER_RETURN")
	_player._current_interactable.interact(_player)
	await _wait_seconds(1.5)
	assert_lt(_get_flat_distance(_owner.scooter.global_position, home), 1.0)
	assert_false(zone.enabled)
	assert_has(_messages, tr("SCOOTER_RETURNED"))


func test_a_scooter_that_fell_out_of_the_world_comes_home() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var home := _owner.scooter.global_position
	_owner.scooter.teleport(Transform3D(Basis.IDENTITY, Vector3(100, -30, 100)))
	await _wait_seconds(1.5)
	assert_lt(_get_flat_distance(_owner.scooter.global_position, home), 1.0)
	assert_gt(_owner.scooter.global_position.y, -0.5)


func test_a_scooter_waits_in_the_air_until_the_ground_is_loaded() -> void:
	# The home of Colin in Nieuwland lies outside the ground of this test (Jolt keeps a world boundary finite).
	GameState.hero = &"colin"
	_owner.free()
	_vehicles.clear()
	_owner = _add_owner()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(2.0)
	var scooter := _owner.scooter
	var home := HomeManager.get_home_start(&"colin").origin
	assert_true(scooter.freeze)
	assert_lt(_get_flat_distance(scooter.global_position, home), 10.0)
	assert_almost_eq(scooter.global_position.y, 0.25, 0.01, "It does not fall")
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(home.x, -0.5, home.z)
	add_child_autofree(ground)
	await _wait_seconds(2.0)
	assert_false(scooter.freeze)
	assert_eq(scooter.get_grounded_wheel_count(), 4)
	assert_almost_eq(scooter.global_position.y, 0.0, 0.05)


func test_saving_and_loading_keeps_place_and_petrol() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	_owner.scooter.teleport(Transform3D(Basis(Vector3.UP, 1.2), Vector3(120, 0.3, 640)))
	_owner.scooter.fuel_liters = 3.4
	await _wait_seconds(1.0)
	# Through text, like a real saved game.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_owner.free()
	assert_eq(_vehicles.size(), 1)
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	_owner = _add_owner()
	await _wait_seconds(1.0)
	assert_true(_owner.has_scooter())
	assert_lt(_get_flat_distance(_owner.scooter.global_position, Vector3(120, 0, 640)), 0.5)
	assert_almost_eq(_owner.scooter.global_rotation.y, 1.2, 0.05)
	assert_almost_eq(_owner.scooter.fuel_liters, 3.4, 0.02)
	assert_null(_player.vehicle)


func test_a_game_saved_on_the_scooter_goes_on_in_the_saddle() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	_owner.scooter.teleport(Transform3D(Basis.IDENTITY, Vector3(-40, 0.3, 500)))
	_player.global_position = Vector3(-41, 0.1, 500)
	await _wait_seconds(0.6)
	_player.enter_vehicle(_owner.scooter)
	await _wait_seconds(1.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_player.leave_vehicle()
	_owner.free()
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	_player.global_position = Vector3(-40, 0.2, 500)
	_owner = _add_owner()
	await _wait_seconds(1.0)
	assert_eq(_player.vehicle, _owner.scooter)
	assert_true(_owner.scooter.has_rider())


func test_a_damaged_save_gives_a_scooter_at_home() -> void:
	GameState.set_flag(ScooterOwner.FLAG)
	GameState.extra[ScooterOwner.SAVE_KEY] = {"position": [1, "x"], "yaw": "north"}
	_owner.free()
	_vehicles.clear()
	_owner = _add_owner()
	await _wait_seconds(1.0)
	assert_lt(_get_flat_distance(_owner.scooter.global_position, HomeManager.get_home_start(HERO).origin), 10.0)


func test_delivery_scooter_comes_with_the_mission_and_leaves_after_it() -> void:
	EventBus.mission_started.emit(&"side_01")
	assert_null(_owner.delivery)
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	var delivery := _owner.delivery
	assert_not_null(delivery)
	assert_true(delivery.has_box)
	assert_true(_vehicles.has(delivery), "The mission can point at it")
	var spot := Vector3(_owner.delivery_position.x, 0, _owner.delivery_position.y)
	assert_lt(_get_flat_distance(delivery.global_position, spot), 0.5)
	assert_lt(_get_flat_distance(spot, WorldPoints.resolve("door_toetje").origin), 12.0, "In front of the cafetaria")
	assert_eq(delivery.fuel_liters, delivery.data.fuel_capacity)
	assert_false(_owner.has_scooter())
	_player.global_position = delivery.global_position + Vector3(1.2, 0, 0)
	await wait_physics_frames(5)
	_player.enter_vehicle(delivery)
	assert_eq(_entered, [&"scooter"] as Array[StringName])
	# The reward comes with the end of the mission, while the player still sits on it.
	GameState.set_flag(ScooterOwner.FLAG)
	EventBus.mission_finished.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	assert_null(_owner.delivery)
	assert_null(_player.vehicle, "The player is put on his feet")
	assert_eq(_vehicles, [_owner.scooter] as Array[RaycastVehicle])
	assert_false(is_instance_valid(delivery))
	assert_eq(_blips[ScooterOwner.DELIVERY_BLIP], Vector3.INF)


func test_a_lost_delivery_scooter_is_put_back_at_the_cafetaria() -> void:
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	var spot := _owner.delivery.global_position
	_owner.delivery.fuel_liters = 0.0
	_owner.delivery.teleport(Transform3D(Basis.IDENTITY, Vector3(400, 0.3, 400)))
	_player.global_position = Vector3(380, 0.1, 400)
	await _wait_seconds(1.0)
	assert_gt(_get_flat_distance(_owner.delivery.global_position, spot), 100.0, "Stays where it was left")
	_player.global_position = spot + Vector3(3, 0.1, 3)
	await _wait_seconds(1.5)
	assert_lt(_get_flat_distance(_owner.delivery.global_position, spot), 0.5)
	assert_eq(_owner.delivery.fuel_liters, _owner.delivery.data.fuel_capacity)
	assert_has(_messages, tr("SCOOTER_DELIVERY_BACK"))


func test_a_failed_delivery_starts_again_with_a_scooter_at_the_door() -> void:
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	var spot := _owner.delivery.global_position
	_owner.delivery.teleport(Transform3D(Basis.IDENTITY, spot + Vector3(60, 0.3, 0)))
	EventBus.mission_failed.emit(ScooterOwner.MISSION, "MISSION_TOO_LATE")
	_player.global_position = spot + Vector3(2, 0.1, 2)
	await _wait_seconds(1.0)
	assert_not_null(_owner.delivery, "Still there, close enough to see")
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	assert_lt(_get_flat_distance(_owner.delivery.global_position, spot), 0.5)
	# Left behind after a failure, it is cleaned up when the player is far away.
	EventBus.mission_failed.emit(ScooterOwner.MISSION, "MISSION_CANCELLED")
	_player.global_position = spot + Vector3(300, 0.1, 0)
	await _wait_seconds(1.0)
	assert_null(_owner.delivery)
	assert_eq(_vehicles.size(), 0)


func test_the_delivery_mission_is_valid_and_never_needs_an_item() -> void:
	var book := MissionBook.load_all()
	assert_true(book.by_id.has(ScooterOwner.MISSION))
	var mission := book.by_id[ScooterOwner.MISSION]
	assert_eq(Array(MissionBook.find_mistakes(mission)), [])
	assert_eq(str(mission["chain"]), "story")
	assert_eq(int(mission["order"]), 3)
	assert_eq(mission["requires"], ["story_bike"])
	# Ali gives the broken scooter; the working one comes after the tuning (chain scooter).
	assert_eq(mission["reward"]["flags"], [String(ScooterOwner.WRECK_FLAG)])
	assert_gt(float(mission["seconds"]), 300.0, "A relaxed time limit")
	assert_true(PeopleManager.load_people().has(&"ali"))
	var steps: Array = mission["steps"]
	for step: Dictionary in steps:
		assert_does_not_have(["collect", "deliver", "pay", "race"], str(step["type"]), "Nothing that can be lost or dropped")
		assert_does_not_have(["car", "tractor"], str(step.get("vehicle", "any")))
		if step.has("at") and step["at"] is Array:
			assert_lt(Vector2(step["at"][0], step["at"][1]).length(), 700.0, "Close enough to stay warm")
	assert_eq(steps[0]["match"], {"vehicle": "scooter"})


func test_getting_on_the_scooter_finishes_the_scooter_step() -> void:
	var book := MissionBook.load_all()
	var run := MissionRun.new(book.by_id[ScooterOwner.MISSION])
	run.next_step()
	EventBus.game_event.connect(run.report_event)
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(0.6)
	var car: RaycastVehicle = (load("res://vehicles/hatchback.tscn") as PackedScene).instantiate()
	car.position = Vector3(40, 0.3, 880)
	add_child_autofree(car)
	_player.enter_vehicle(car)
	assert_eq(run.step_index, 0, "A car is not a scooter")
	_player.leave_vehicle()
	_player.enter_vehicle(_owner.delivery)
	assert_eq(run.step_index, 1)
	EventBus.game_event.disconnect(run.report_event)


func test_filling_up_at_the_pump_from_the_saddle() -> void:
	var economy: Economy = (load("res://economy/economy.tscn") as PackedScene).instantiate()
	economy.player = _player
	add_child_autofree(economy)
	var bought: Array[Dictionary] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == &"fuel_bought":
			bought.append(data)
	EventBus.game_event.connect(listen)
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var scooter := _owner.scooter
	scooter.teleport(economy.station.global_transform * Transform3D(Basis.IDENTITY, Vector3(-2.2, 0.3, 0.0)))
	scooter.fuel_liters = 1.0
	await _wait_seconds(1.0)
	_player.global_position = scooter.global_position + Vector3(0, 0.1, 1.5)
	_player.enter_vehicle(scooter)
	Input.action_press("refuel")
	await _wait_seconds(1.0)
	assert_true(economy.station.is_filling())
	await _wait_seconds(8.0)
	Input.action_release("refuel")
	await wait_physics_frames(5)
	EventBus.game_event.disconnect(listen)
	assert_almost_eq(scooter.fuel_liters, scooter.data.fuel_capacity, 0.1, "A small tank is full quickly")
	assert_eq(bought.size(), 1)
	if bought.size() == 1:
		assert_eq(bought[0]["fuel"], &"petrol")
		assert_eq(bought[0]["vehicle"], &"scooter")
		assert_almost_eq(float(bought[0]["liters"]), 7.0, 0.2)
	assert_lt(GameState.get_euros(), 50.0)
