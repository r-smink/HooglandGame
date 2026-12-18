extends GutTest
## The trailer of Jorben on flat ground with the real scooter and bike owners: appearing with the flag, hitching,
## loading and unloading, and saving.

const TICKS: int = 60
const HERO: StringName = &"jorrit"

var _player: Player
var _scooters: ScooterOwner
var _bikes: BikeOwner
var _owner: TrailerOwner
var _vehicles: Array[RaycastVehicle] = []
var _messages: Array[String] = []
var _blips: Dictionary[StringName, Vector3] = {}


func before_each() -> void:
	GameState.reset()
	GameState.hero = HERO
	_messages.clear()
	_blips.clear()
	_vehicles = []
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = HomeManager.get_home_start(HERO).origin + Vector3(0, 0.1, 0)
	add_child_autofree(_player)
	_add_owners()
	EventBus.message_requested.connect(_on_message)
	EventBus.blip_changed.connect(_on_blip)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	EventBus.blip_changed.disconnect(_on_blip)
	GameState.reset()


func _add_owners() -> void:
	_scooters = (load("res://scooter/scooter_owner.tscn") as PackedScene).instantiate()
	_scooters.player = _player
	_scooters.vehicles = _vehicles
	add_child_autofree(_scooters)
	_bikes = (load("res://bike/bike_owner.tscn") as PackedScene).instantiate()
	_bikes.player = _player
	_bikes.vehicles = _vehicles
	add_child_autofree(_bikes)
	var parts: GameParts = autofree(GameParts.new())
	parts.player = _player
	parts.vehicles = _vehicles
	_owner = TrailerOwner.new()
	_owner.setup(parts)
	_owner.scooter_owner = _scooters
	add_child_autofree(_owner)


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_blip(id: StringName, at: Vector3, _color: Color) -> void:
	_blips[id] = at


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _give_trailer() -> Trailer:
	GameState.set_flag(TrailerOwner.FLAG)
	await _wait_seconds(1.0)
	return _owner.trailer


## A car whose tow ball is at the coupling head of the trailer.
func _add_car_at_hitch(trailer: Trailer) -> RaycastVehicle:
	var car: RaycastVehicle = (load("res://vehicles/hatchback.tscn") as PackedScene).instantiate()
	car.name = "Hatchback"
	add_child_autofree(car)
	_vehicles.append(car)
	var turn := Basis.looking_at(-trailer.global_basis.z.slide(Vector3.UP).normalized())
	var ball := Vector3(0, trailer.data.coupling_height, car.data.body_size.z * 0.5 + trailer.data.hitch_gap)
	var at := trailer.get_coupling() - turn * ball
	car.teleport(Transform3D(turn, Vector3(at.x, 0.3, at.z)))
	await _wait_seconds(1.0)
	return car


func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = &"interact"
	event.pressed = true
	get_tree().root.push_input(event)
	var release := InputEventAction.new()
	release.action = &"interact"
	release.pressed = false
	get_tree().root.push_input(release)


func _put_beside(vehicle: RaycastVehicle, trailer: Trailer, side: float) -> void:
	var at := trailer.global_transform * Vector3(side * 2.2, 0, trailer.data.bed_center_z)
	vehicle.teleport(Transform3D(trailer.global_basis.orthonormalized(), Vector3(at.x, 0.3, at.z)))


func _put_player_behind(trailer: Trailer) -> void:
	var at := trailer.global_transform * Vector3(0, 0, 1.7)
	_player.teleport(Vector3(at.x, 0.1, at.z), 0.0)


# --- Appearing ---------------------------------------------------------------------------------

func test_no_trailer_without_the_flag() -> void:
	await _wait_seconds(1.0)
	assert_false(_owner.has_trailer())
	assert_false(GameState.extra.has(TrailerOwner.SAVE_KEY))
	assert_false(_blips.has(TrailerOwner.BLIP))


func test_data_has_the_numbers() -> void:
	var data: TrailerData = load("res://trailer/data/trailer.tres")
	assert_eq(data.slots.size(), 2, "Two scooters, or a scooter and the bike")
	assert_true(data.tow_types.has(&"car"))
	assert_true(data.tow_types.has(&"tractor"))
	assert_gt(data.hitch_length, data.bed_size.z * 0.5)


func test_home_spots_keep_clear_of_the_car_the_scooter_and_the_bike() -> void:
	for spot in _owner.data.home_spots:
		assert_true(_owner.is_clear_of_other_spots(spot), str(spot))
	assert_false(_owner.is_clear_of_other_spots(ScooterOwner.HOME_SPOTS[0]), "A scooter spot is not free")
	assert_false(_owner.is_clear_of_other_spots(HomeManager.PARKING_OFFSET), "The car spot is not free")


func test_the_flag_puts_the_trailer_at_home() -> void:
	var trailer := await _give_trailer()
	assert_not_null(trailer)
	assert_true(trailer.has_ground())
	var home := HomeManager.get_home_start(HERO).origin
	var at := trailer.global_position
	assert_lt(_flat_distance(at, home), 16.0, "At home")
	assert_almost_eq(at.y, 0.0, 0.05, "On the ground")
	assert_gt(trailer.global_basis.y.y, 0.999, "Level")
	for index in ScooterOwner.HOME_SPOTS.size():
		var spot := ScooterOwner.get_home_place(index).origin
		assert_gt(_flat_distance(trailer.get_bed_center(), spot), 1.5, "Not on scooter spot %d" % index)
	assert_gt(_flat_distance(at, _bikes.bike.global_position), 1.5, "Not on the bike")
	assert_true(_messages.has(tr("TRAILER_ARRIVED")))
	assert_lt(_blips[TrailerOwner.BLIP].distance_to(at), 0.5, "On the minimap")
	assert_true(GameState.extra.has(TrailerOwner.SAVE_KEY))
	assert_eq(_owner.get_children().size(), 1)


# --- Hitching ----------------------------------------------------------------------------------

func test_hitch_and_unhitch_on_foot() -> void:
	var trailer := await _give_trailer()
	var car := await _add_car_at_hitch(trailer)
	assert_true(trailer.can_hitch(car))
	var side := car.global_basis.x * 1.6
	_player.teleport(trailer.get_coupling() + side + Vector3(0, -0.35, 0), 0.0)
	await _wait_seconds(0.5)
	assert_eq(_player._current_prompt, TrailerOwner.PROMPT_HITCH)
	_player._current_interactable.interact(_player)
	assert_true(trailer.is_hitched())
	assert_eq(trailer.tow_vehicle, car)
	assert_true(_messages.has(tr("TRAILER_HITCHED")))
	await _wait_seconds(0.5)
	assert_lt(trailer.get_coupling().distance_to(trailer.get_tow_ball(car)), 0.05, "The coupling sits on the ball")
	assert_eq(_player._current_prompt, TrailerOwner.PROMPT_UNHITCH)
	_player._current_interactable.interact(_player)
	assert_false(trailer.is_hitched())
	await _wait_seconds(0.5)
	assert_almost_eq(trailer.get_coupling().y, trailer.data.coupling_height, 0.05, "Rests on its stand")
	assert_gt(car.global_basis.y.y, 0.998)


func test_hitch_from_the_drivers_seat_without_stepping_out() -> void:
	var trailer := await _give_trailer()
	var car := await _add_car_at_hitch(trailer)
	_player.enter_vehicle(car)
	await _wait_seconds(0.5)
	_press_interact()
	await wait_physics_frames(3)
	assert_true(trailer.is_hitched())
	assert_eq(_player.vehicle, car, "Still behind the wheel")
	_press_interact()
	await wait_physics_frames(3)
	assert_false(_player.is_driving(), "E again steps out as usual")
	assert_true(trailer.is_hitched(), "Stepping out does not unhitch")


func test_a_scooter_cannot_pull_it_and_a_car_far_away_neither() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var car := await _add_car_at_hitch(trailer)
	car.teleport(car.global_transform.translated(Vector3(0, 0, -3.0)))
	await _wait_seconds(0.5)
	assert_false(trailer.can_hitch(car), "Too far")
	_scooters.scooter.teleport(Transform3D(car.global_basis, trailer.get_coupling() + car.global_basis.z * 1.1))
	await _wait_seconds(0.5)
	assert_false(trailer.can_hitch(_scooters.scooter), "A scooter is no car")


# --- Loading -----------------------------------------------------------------------------------

func test_load_and_unload_the_scooter_and_the_bike() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var scooter := _scooters.scooter
	var bike := _bikes.bike
	_put_beside(scooter, trailer, 1.0)
	_put_beside(bike, trailer, -1.0)
	await _wait_seconds(0.6)
	_put_player_behind(trailer)
	await _wait_seconds(0.5)
	assert_eq(_player._current_prompt, TrailerOwner.PROMPT_LOAD)
	_player._current_interactable.interact(_player)
	await _wait_seconds(0.3)
	assert_eq(_player._current_prompt, TrailerOwner.PROMPT_LOAD, "Room for one more")
	_player._current_interactable.interact(_player)
	assert_true(trailer.has_cargo(scooter), "The scooter is on")
	assert_true(trailer.has_cargo(bike), "The bike is on")
	assert_eq(trailer.get_free_slot(), -1, "Full")
	# The owners keep checking twice a second: nothing goes home by itself.
	await _wait_seconds(2.0)
	for thing: RaycastVehicle in [scooter, bike]:
		assert_true(trailer.has_cargo(thing), thing.name)
		assert_almost_eq(thing.global_position.y, trailer.data.bed_height, 0.05, "%s stands on the bed" % thing.name)
		assert_lt(_flat_distance(thing.global_position, trailer.get_bed_center()), 1.0, thing.name)
		assert_eq(thing.process_mode, Node.PROCESS_MODE_DISABLED, "%s is out of the physics" % thing.name)
	assert_lt(_blips[ScooterOwner.OWN_BLIP].distance_to(scooter.global_position), 0.6, "The blip moves along")
	assert_eq(_player._current_prompt, TrailerOwner.PROMPT_UNLOAD)
	# E beside each slot takes off what stands there.
	for zone in trailer.slot_zones:
		assert_true(zone.enabled)
		zone.interact(_player)
	assert_eq(trailer.count_cargo(), 0)
	await _wait_seconds(1.0)
	for thing: RaycastVehicle in [scooter, bike]:
		assert_eq(thing.process_mode, Node.PROCESS_MODE_INHERIT)
		assert_false(thing.freeze)
		assert_almost_eq(thing.global_position.y, 0.0, 0.1, "%s stands on the ground" % thing.name)
		assert_between(_flat_distance(thing.global_position, trailer.get_bed_center()), 1.0, 4.0, thing.name)
		assert_eq(thing.get_grounded_wheel_count(), 4, thing.name)
	_player.teleport(scooter.global_position + scooter.global_basis.x * 1.2, 0.0)
	await _wait_seconds(0.3)
	assert_eq(_player._current_prompt, "PROMPT_ENTER_SCOOTER", "It can be ridden again")


func test_ride_onto_the_trailer_with_e() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var scooter := _scooters.scooter
	_put_beside(scooter, trailer, 1.0)
	await _wait_seconds(0.6)
	_player.enter_vehicle(scooter)
	await _wait_seconds(0.5)
	_press_interact()
	await wait_physics_frames(3)
	assert_false(_player.is_driving(), "Stepped off")
	assert_true(trailer.has_cargo(scooter))
	assert_false(scooter.has_driver)


func test_the_bring_home_zone_takes_it_off_the_trailer() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var scooter := _scooters.scooter
	assert_true(_owner.load_thing(scooter))
	await _wait_seconds(0.5)
	_scooters.bring_home()
	await _wait_seconds(1.0)
	assert_false(trailer.has_cargo(scooter), "Let go")
	assert_eq(scooter.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(scooter.get_grounded_wheel_count(), 4, "Stands at home")


func test_load_and_unload_the_broken_scooter() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.5)
	var wreck := _scooters.wreck
	assert_not_null(wreck)
	var load_candidate := _owner.find_load_candidate(trailer.get_bed_center())
	assert_null(load_candidate, "The wreck stands at home, out of reach")
	wreck.global_position = trailer.global_transform * Vector3(2.2, 0, 0)
	assert_eq(_owner.find_load_candidate(trailer.get_bed_center()), wreck)
	assert_true(_owner.load_thing(wreck))
	await _wait_seconds(2.0)
	assert_true(trailer.has_cargo(wreck), "The owner does not take it back")
	assert_almost_eq(wreck.global_position.y, trailer.data.bed_height, 0.05, "On the bed, not on the ground")
	assert_false(wreck.can_process(), "No checklist zone on the trailer")
	assert_true(_owner.unload_nearest(wreck.global_position))
	await _wait_seconds(1.0)
	assert_almost_eq(wreck.global_position.y, 0.0, 0.05)
	assert_true(wreck.can_process())


func test_full_trailer_says_so() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	assert_true(_owner.load_thing(_scooters.scooter))
	assert_true(_owner.load_thing(_bikes.bike))
	var extra: Scooter = (load("res://vehicles/scooter.tscn") as PackedScene).instantiate()
	add_child_autofree(extra)
	assert_false(_owner.load_thing(extra))
	assert_true(_messages.has(tr("TRAILER_FULL")))
	assert_eq(trailer.count_cargo(), 2)


# --- Saving ------------------------------------------------------------------------------------

func test_a_loaded_and_hitched_trailer_is_saved_and_loaded() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterOwner.FLAG)
	await _wait_seconds(1.0)
	var car := await _add_car_at_hitch(trailer)
	_owner.hitch(car)
	assert_true(_owner.load_thing(_scooters.scooter))
	assert_true(_owner.load_thing(_bikes.bike))
	await _wait_seconds(1.0)
	var at := trailer.global_position
	var yaw := trailer.global_rotation.y
	var saved: Dictionary = GameState.extra[TrailerOwner.SAVE_KEY]
	assert_eq(saved["vehicle"], "Hatchback")
	assert_eq((saved["cargo"] as Array).size(), 2)
	# Through JSON like the save file, then everything is made again.
	var text := JSON.stringify(GameState.extra)
	for node: Node in [_owner, _scooters, _bikes]:
		remove_child(node)
		node.free()
	_vehicles.clear()
	_vehicles.append(car)
	GameState.extra.clear()
	var parsed: Dictionary = JSON.parse_string(text)
	for key: String in parsed:
		GameState.extra[key] = parsed[key]
	_add_owners()
	await _wait_seconds(1.5)
	var again := _owner.trailer
	assert_not_null(again)
	assert_lt(again.global_position.distance_to(at), 0.05, "Same place")
	assert_almost_eq(again.global_rotation.y, yaw, 0.01)
	assert_true(again.is_hitched(), "On the same car")
	assert_eq(again.tow_vehicle, car)
	assert_true(again.has_cargo(_scooters.scooter), "The scooter is still on")
	assert_true(again.has_cargo(_bikes.bike), "The bike is still on")
	assert_almost_eq(_scooters.scooter.global_position.y, again.data.bed_height, 0.05)


func test_a_damaged_save_gives_a_trailer_at_home() -> void:
	GameState.extra[TrailerOwner.SAVE_KEY] = {"position": "here", "cargo": 5}
	var trailer := await _give_trailer()
	assert_not_null(trailer)
	assert_lt(_flat_distance(trailer.global_position, HomeManager.get_home_start(HERO).origin), 16.0)
	assert_eq(trailer.count_cargo(), 0)


# --- What stands on the trailer is always kept -------------------------------------------------

## Saves through JSON like the save file, frees the owners and makes them again from the save. `keep` are the
## vehicles that are not made by the owners (a parked car of the world).
func _save_and_load(keep: Array[RaycastVehicle] = []) -> void:
	await _wait_seconds(1.0)
	var text := JSON.stringify(GameState.extra)
	for node: Node in [_owner, _scooters, _bikes]:
		remove_child(node)
		node.free()
	_vehicles.clear()
	_vehicles.append_array(keep)
	GameState.extra.clear()
	var parsed: Dictionary = JSON.parse_string(text)
	for key: String in parsed:
		GameState.extra[key] = parsed[key]
	_add_owners()
	await _wait_seconds(2.0)


## Puts the trailer somewhere else, far from home, with what stands on it.
func _move_trailer_away(trailer: Trailer) -> Vector3:
	var away := trailer.global_position + Vector3(30.0, 0.0, 20.0)
	trailer.place(Transform3D(trailer.global_basis.orthonormalized(), away))
	await _wait_seconds(0.5)
	return away


func test_the_delivery_scooter_on_the_trailer_is_kept_and_saved() -> void:
	var trailer := await _give_trailer()
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	var delivery := _scooters.delivery
	assert_not_null(delivery)
	assert_true(_owner.load_thing(delivery))
	assert_true(Trailer.is_cargo(delivery))
	EventBus.mission_finished.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	assert_true(is_instance_valid(delivery), "The end of the mission does not take it from the trailer")
	assert_eq(_scooters.delivery, delivery)
	assert_true(trailer.has_cargo(delivery))
	# Far away from the player it is not forgotten while it stands on the trailer.
	_player.teleport(trailer.global_position + Vector3(_scooters.forget_distance + 50.0, 0.1, 0.0), 0.0)
	await _wait_seconds(1.0)
	assert_true(is_instance_valid(delivery), "Not forgotten on the trailer")
	_player.teleport(trailer.global_position + Vector3(4.0, 0.1, 0.0), 0.0)
	var saved: Dictionary = GameState.extra[TrailerOwner.SAVE_KEY]
	assert_eq((saved["cargo"] as Array).size(), 1)
	await _save_and_load()
	var again := _owner.trailer
	var made := _scooters.delivery
	assert_not_null(made, "Made again after loading")
	assert_eq(String(made.name), ScooterOwner.DELIVERY_NAME)
	assert_true(made.has_box)
	assert_true(again.has_cargo(made), "Back on the trailer")
	assert_true(_vehicles.has(made))
	assert_almost_eq(made.global_position.y, again.data.bed_height, 0.05)
	assert_lt(_flat_distance(made.global_position, again.get_bed_center()), 2.0)


func test_an_unloaded_delivery_scooter_is_not_kept_after_the_mission() -> void:
	var trailer := await _give_trailer()
	EventBus.mission_started.emit(ScooterOwner.MISSION)
	await _wait_seconds(1.0)
	assert_true(_owner.load_thing(_scooters.delivery))
	EventBus.mission_finished.emit(ScooterOwner.MISSION)
	assert_true(_owner.unload_nearest(trailer.get_bed_center()))
	await _wait_seconds(1.0)
	assert_false(Trailer.is_cargo(_scooters.delivery))
	await _save_and_load()
	assert_null(_scooters.delivery, "Off the trailer it is not saved")
	assert_eq(_owner.trailer.count_cargo(), 0)


func test_the_broken_scooter_on_the_trailer_comes_back_on_it() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.5)
	var home := _scooters.wreck.global_position
	assert_true(_owner.load_thing(_scooters.wreck))
	var away := await _move_trailer_away(trailer)
	assert_lt(_flat_distance(_scooters.wreck.global_position, away), 3.0)
	await _save_and_load()
	var again := _owner.trailer
	var wreck := _scooters.wreck
	assert_not_null(wreck)
	assert_lt(_flat_distance(again.global_position, away), 0.05)
	assert_true(again.has_cargo(wreck), "Back on the trailer, not at home")
	assert_gt(_flat_distance(wreck.global_position, home), 20.0)
	assert_almost_eq(wreck.global_position.y, again.data.bed_height, 0.05)
	assert_lt(_flat_distance(WorldPoints.resolve(ScooterParts.POINT).origin, wreck.global_position), 3.5,
			"The missions at the scooter follow it")


func test_the_broken_scooter_unloaded_away_from_home_stays_there() -> void:
	var trailer := await _give_trailer()
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.5)
	var home := _scooters.wreck.global_position
	assert_true(_owner.load_thing(_scooters.wreck))
	await _move_trailer_away(trailer)
	assert_true(_owner.unload_nearest(_scooters.wreck.global_position))
	await _wait_seconds(1.0)
	var dropped := _scooters.wreck.global_position
	assert_gt(_flat_distance(dropped, home), 20.0)
	await _save_and_load()
	var wreck := _scooters.wreck
	assert_not_null(wreck)
	assert_false(_owner.trailer.has_cargo(wreck))
	assert_lt(_flat_distance(wreck.global_position, dropped), 0.05, "Stays where it was unloaded")
	assert_almost_eq(wreck.global_position.y, 0.0, 0.05, "On the ground")
	assert_true(wreck.can_process())


func test_a_hitched_traffic_car_is_not_kept() -> void:
	var trailer := await _give_trailer()
	var car := await _add_car_at_hitch(trailer)
	_owner.hitch(car)
	await _save_and_load()
	assert_false(_owner.trailer.is_hitched(), "The car is not saved, so nothing hangs on the trailer")
	await _wait_seconds(_owner.trailer.data.rehitch_seconds + 1.0)
	assert_eq(GameState.extra[TrailerOwner.SAVE_KEY]["vehicle"], "", "It stops waiting for it")
