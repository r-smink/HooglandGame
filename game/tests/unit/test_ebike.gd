extends GutTest
## The electric bike: what Willem builds on, its name, and how the owner of the bike keeps it over a saved game.

const TICKS: int = 60
const HERO: StringName = &"jorrit"
const DATA_PATH: String = "res://vehicles/data/bicycle.tres"

var _player: Player
var _owner: BikeOwner
var _vehicles: Array[RaycastVehicle] = []
var _messages: Array[String] = []
var _events: Array[StringName] = []


func before_each() -> void:
	GameState.reset()
	GameState.hero = HERO
	_messages.clear()
	_events.clear()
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
	EventBus.message_requested.connect(_on_message)
	EventBus.game_event.connect(_on_game_event)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	EventBus.game_event.disconnect(_on_game_event)
	GameState.reset()


func _add_owner() -> BikeOwner:
	var made: BikeOwner = (load("res://bike/bike_owner.tscn") as PackedScene).instantiate()
	made.player = _player
	made.vehicles = _vehicles
	add_child_autofree(made)
	return made


## Saves the game as text, like a real save, and loads it into a new owner. change can damage the saved bike.
func _reload(change: Callable = Callable()) -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	if _player.vehicle != null:
		_player.leave_vehicle()
	_owner.free()
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	if change.is_valid():
		change.call()
	_messages.clear()
	_owner = _add_owner()
	await _wait_seconds(1.0)


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	_events.append(event)


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


func _is_shown(bike: Bicycle, part: String) -> bool:
	return (bike.get_node(part) as MeshInstance3D).is_visible_in_tree()


func test_the_electric_values_are_faster_and_lighter_than_the_normal_ones() -> void:
	var data: BicycleData = load(DATA_PATH)
	assert_eq(data.display_name, "Stadsfiets")
	assert_eq(data.calm_speed_kmh, 18.5, "The normal bike is as it was")
	assert_eq(data.sprint_speed_kmh, 30.5)
	assert_eq(data.tired_speed_kmh, 9.0)
	assert_eq(data.calm_force, 240.0)
	assert_eq(data.sprint_force, 430.0)
	assert_eq(data.electric_display_name, "Elektrische fiets")
	assert_between(data.electric_calm_speed_kmh, 23.0, 27.0)
	assert_between(data.electric_sprint_speed_kmh, 33.0, 40.0)
	assert_gt(data.electric_tired_speed_kmh, data.tired_speed_kmh + 3.0)
	assert_lt(data.electric_tired_speed_kmh, data.calm_speed_kmh, "Empty legs are still felt")
	assert_gt(data.electric_calm_force, data.calm_force * 1.2)
	assert_gt(data.electric_sprint_force, data.sprint_force * 1.2)
	assert_between(data.electric_effort_share, 0.3, 0.7)


func test_the_extra_parts_have_a_mesh() -> void:
	var meshes := BicycleBuilder.build(Color.BLUE)
	var electric: ArrayMesh = meshes["electric"]
	var display: ArrayMesh = meshes["display"]
	assert_gt(electric.get_faces().size(), 30)
	assert_gt(display.get_faces().size(), 30)
	var box := electric.get_aabb()
	assert_lt(box.size.x, 0.3, "As narrow as the bike")
	assert_gt(box.end.y, BicycleBuilder.CARRIER_HEIGHT + 0.04, "The battery lies on the carrier")
	assert_lt(box.end.y, BicycleBuilder.SADDLE.y - 0.05, "Below the saddle")
	assert_lt(box.position.y, BicycleBuilder.REAR_AXLE.y, "The motor sits in the rear wheel")
	assert_gt(box.position.y, 0.2, "Clear of the ground")
	assert_lt(display.get_aabb().size.length(), 0.2, "A small display")


func test_the_extra_parts_are_seen_only_on_an_electric_bike() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	assert_false(bike.is_electric, "A normal bike at the start")
	assert_false(_owner.is_electric())
	for part: String in ["%ElectricParts", "%ElectricDisplay"]:
		assert_false(_is_shown(bike, part), part)
		assert_not_null((bike.get_node(part) as MeshInstance3D).mesh, part)
	bike.is_electric = true
	for part: String in ["%ElectricParts", "%ElectricDisplay"]:
		assert_true(_is_shown(bike, part), part)
	bike.is_electric = false
	for part: String in ["%ElectricParts", "%ElectricDisplay"]:
		assert_false(_is_shown(bike, part), part)
	# The parts survive a new coat of paint.
	bike.is_electric = true
	bike.set_paint_color(Color.RED)
	assert_true(_is_shown(bike, "%ElectricParts"))
	assert_not_null((bike.get_node("%ElectricParts") as MeshInstance3D).mesh)


func test_the_name_changes_without_touching_other_bikes() -> void:
	await _wait_seconds(1.0)
	var shared: BicycleData = load(DATA_PATH)
	var other: Bicycle = (load("res://vehicles/bicycle.tscn") as PackedScene).instantiate()
	other.position = Vector3(40, 0.3, 900)
	add_child_autofree(other)
	assert_eq(_owner.bike.data.display_name, "Stadsfiets")
	_owner.make_electric()
	assert_eq(_owner.bike.data.display_name, "Elektrische fiets")
	assert_eq(_owner.bike.data.type_id, &"bike", "Still a bike for the missions")
	assert_gt(_owner.bike.data.top_speed_kmh, shared.top_speed_kmh)
	assert_eq(other.data.display_name, "Stadsfiets", "Another bike keeps its name")
	assert_eq(shared.display_name, "Stadsfiets", "And so does the shared data")
	assert_eq(shared.top_speed_kmh, 30.5)
	assert_false(other.is_electric)
	assert_gt(_owner.bike.get_pace_kmh(), other.get_pace_kmh())
	# The repair still reads its prices.
	_owner.bike.add_fault(Bicycle.TYRE)
	assert_eq(BikeRepair.get_price(_owner.bike), shared.repair_checkup + shared.repair_tyre)
	_owner.bike.is_electric = false
	assert_same(_owner.bike.data, shared)


func test_the_owner_is_found_through_its_group() -> void:
	assert_true(_owner.is_in_group(BikeOwner.GROUP))
	assert_same(get_tree().get_first_node_in_group(BikeOwner.GROUP), _owner)
	assert_true(_owner.has_method("make_electric"))
	assert_true(_owner.has_method("is_electric"))


func test_make_electric_works_on_a_parked_bike_and_is_saved() -> void:
	# Right away, while the bike still waits for its place at home.
	assert_null(_player.vehicle)
	_owner.make_electric()
	assert_true(_owner.is_electric())
	assert_true(_owner.bike.is_electric)
	assert_eq((GameState.extra[BikeOwner.SAVE_KEY] as Dictionary).get("electric"), true, "Saved at once")
	assert_eq(_events.size(), 0, "The shop tells the rest of the game")
	assert_eq(_messages.size(), 0)
	assert_false(WillemBuddy.has_electric_bike(), "The flag belongs to the shop")
	await _wait_seconds(1.5)
	assert_false(_owner.bike.freeze)
	assert_eq(_owner.bike.get_grounded_wheel_count(), 4, "It stands as before")
	assert_false(_owner.bike.is_damaged())
	_owner.make_electric()
	assert_true(_owner.is_electric(), "A second time changes nothing")


func test_make_electric_works_while_riding() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	_player.enter_vehicle(bike)
	assert_has(_messages, tr("BIKE_HINT"))
	_owner.make_electric()
	assert_eq(_player.vehicle, bike, "The rider stays in the saddle")
	assert_true(bike.has_rider())
	assert_true(bike.is_electric)
	Input.action_press("vehicle_accelerate")
	await _wait_seconds(8.0)
	Input.action_release("vehicle_accelerate")
	gut.p("Just rebuilt, with the player: %.1f km/h" % bike.get_speed_kmh())
	assert_gt(bike.get_speed_kmh(), 21.0, "Faster than a normal bike can go calmly")
	_player.leave_vehicle()


func test_the_first_ride_tells_what_changed_once() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	_player.enter_vehicle(bike)
	assert_eq(_messages, [tr("BIKE_HINT")] as Array[String], "A normal bike says nothing about a motor")
	_player.leave_vehicle()
	_owner.make_electric()
	_messages.clear()
	_player.enter_vehicle(bike)
	assert_eq(_messages, [tr("EBIKE_HINT")] as Array[String])
	_player.leave_vehicle()
	_messages.clear()
	_player.enter_vehicle(bike)
	assert_eq(_messages.size(), 0, "Once")
	_player.leave_vehicle()
	await _wait_seconds(0.6)
	await _reload()
	assert_true(_owner.is_electric())
	_player.global_position = _owner.bike.global_position + _owner.bike.global_basis.x * -1.2
	_player.enter_vehicle(_owner.bike)
	assert_eq(_messages.size(), 0, "And not again after loading")
	assert_string_contains(tr("EBIKE_HINT"), "Elektrische fiets")
	assert_false(tr("EBIKE_HINT").contains("\u2013") or tr("EBIKE_HINT").contains("\u2014"))


func test_saving_and_loading_keeps_the_motor() -> void:
	await _wait_seconds(1.0)
	_owner.bike.teleport(Transform3D(Basis(Vector3.UP, 0.4), Vector3(120, 0.3, 640)))
	_owner.make_electric()
	_owner.bike.damage(25.0)
	await _wait_seconds(1.0)
	await _reload()
	var bike := _owner.bike
	assert_true(bike.is_electric)
	assert_true(_owner.is_electric())
	assert_true(_is_shown(bike, "%ElectricParts"))
	assert_eq(bike.data.display_name, "Elektrische fiets")
	assert_eq(bike.faults, [Bicycle.MUDGUARD] as Array[StringName], "With its damage")
	assert_lt(bike.global_position.distance_to(Vector3(120, 0, 640)), 1.0)
	assert_eq(_messages.size(), 0, "Loading tells nothing")
	# A normal bike stays normal.
	bike.is_electric = false
	await _wait_seconds(1.0)
	await _reload()
	assert_false(_owner.is_electric())
	assert_false(_is_shown(_owner.bike, "%ElectricParts"))


func test_a_damaged_value_in_the_save_gives_a_normal_bike() -> void:
	await _wait_seconds(1.0)
	_owner.make_electric()
	for wrong: Variant in ["yes", 1, 1.0, null, [true], {"on": true}]:
		await _reload(func() -> void:
			var saved: Dictionary = GameState.extra[BikeOwner.SAVE_KEY]
			saved["electric"] = wrong
			saved["electric_hint"] = wrong
			saved["riding"] = wrong)
		assert_false(_owner.is_electric(), str(wrong))
		assert_false(_owner.bike.is_damaged(), str(wrong))
		_owner.make_electric()
		await _wait_seconds(0.6)
	# A save from before the electric bike has no such value at all.
	await _reload(func() -> void:
		(GameState.extra[BikeOwner.SAVE_KEY] as Dictionary).erase("electric")
		(GameState.extra[BikeOwner.SAVE_KEY] as Dictionary).erase("electric_hint"))
	assert_false(_owner.is_electric())
	assert_lt(_owner.bike.global_position.distance_to(HomeManager.get_home_start(HERO).origin), 12.0)


func test_the_flag_of_the_rebuild_makes_a_loaded_bike_electric() -> void:
	await _wait_seconds(1.0)
	assert_false(_owner.is_electric())
	# The flag is set, the bike in the save is not electric.
	await _reload(func() -> void: GameState.set_flag(WillemBuddy.FLAG_EBIKE))
	assert_true(WillemBuddy.has_electric_bike())
	assert_true(_owner.is_electric())
	assert_true(_is_shown(_owner.bike, "%ElectricParts"))
	await _wait_seconds(0.6)
	assert_eq((GameState.extra[BikeOwner.SAVE_KEY] as Dictionary).get("electric"), true, "And the save follows")
	# Also without any saved bike.
	await _reload(func() -> void: GameState.extra.erase(BikeOwner.SAVE_KEY))
	assert_true(_owner.is_electric())
	# And with a saved bike that is damaged beyond use.
	await _reload(func() -> void: GameState.extra[BikeOwner.SAVE_KEY] = {"position": "gone", "electric": false})
	assert_true(_owner.is_electric())
	assert_false(_owner.bike.is_damaged())
