extends GutTest
## The broken scooter of Ali in the garden: it cannot be ridden, shows its checklist, changes with every part and
## makes way for the tuned scooter. Old saves with a working scooter never see it.

const TICKS: int = 60
const HERO: StringName = &"jorrit"

var _player: Player
var _owner: ScooterOwner
var _vehicles: Array[RaycastVehicle] = []
var _messages: Array[String] = []
var _hero: StringName = &""


func before_all() -> void:
	_hero = GameState.hero


func before_each() -> void:
	GameState.reset()
	GameState.hero = HERO
	_messages.clear()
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
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	GameState.reset()


func after_all() -> void:
	GameState.hero = _hero


func _add_owner() -> ScooterOwner:
	var made: ScooterOwner = (load("res://scooter/scooter_owner.tscn") as PackedScene).instantiate()
	made.player = _player
	made.vehicles = _vehicles
	add_child_autofree(made)
	return made


func _renew_owner() -> void:
	_owner.free()
	_vehicles.clear()
	_owner = _add_owner()


func _on_message(text: String) -> void:
	_messages.append(text)


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


func _get_flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_the_wreck_flag_puts_a_broken_scooter_in_the_garden() -> void:
	assert_false(_owner.has_wreck())
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.5)
	assert_true(_owner.has_wreck())
	assert_false(_owner.has_scooter(), "Nothing to ride")
	assert_eq(_vehicles.size(), 0, "Not a vehicle")
	var at := _owner.wreck.global_position
	var home := HomeManager.get_home_start(HERO).origin
	assert_lt(_get_flat_distance(at, home), 10.0, "Near the front door")
	assert_gt(_get_flat_distance(at, home), 2.0, "Not on the doormat")
	assert_almost_eq(at.y, 0.0, 0.05, "On the ground")
	assert_lt(_get_flat_distance(WorldPoints.resolve(ScooterParts.POINT).origin, at), 0.1, "hero_scooter is its spot")
	assert_lt(_get_flat_distance(WorldPoints.resolve(ScooterParts.HELPER_POINT).origin, at), 2.0, "The helper stands by it")
	assert_true(_owner.wreck.is_inspectable())


func test_inspecting_shows_the_checklist() -> void:
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.0)
	_player.global_position = _owner.wreck.global_position + _owner.wreck.global_basis.x * -1.0
	await wait_physics_frames(5)
	assert_eq(_player._current_prompt, ScooterWreck.PROMPT_KEY)
	assert_eq(_player.vehicle, null)
	_player._current_interactable.interact(_player)
	assert_eq(_player.vehicle, null, "Cannot be ridden")
	assert_eq(_messages.size(), 2)
	assert_string_contains(_messages[0], "Bougie en kabel: ontbreekt")
	assert_string_contains(_messages[1], "start hij niet")


func test_every_part_changes_the_look() -> void:
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(0.6)
	var wreck := _owner.wreck
	for number in range(1, 6):
		assert_false(wreck.shows_part(number), "Part %d missing" % number)
	assert_true(wreck.get_part_node("Crate").visible, "Without a front wheel it stands on a crate")
	assert_true(wreck.get_part_node("OldExhaust").visible)
	for number in range(1, 6):
		GameState.set_flag(ScooterParts.get_part_flag(number))
		for other in range(1, 6):
			assert_eq(wreck.shows_part(other), other <= number, "Part %d after fitting %d" % [other, number])
	assert_false(wreck.get_part_node("Crate").visible)
	assert_false(wreck.get_part_node("OldExhaust").visible)
	_messages.clear()
	_owner.show_checklist()
	assert_false(_messages[0].contains("ontbreekt"))
	assert_eq(_messages[1], "Loopt, maar slecht. Iemand die er verstand van heeft moet hem afstellen.")


func test_the_look_comes_back_after_loading() -> void:
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	GameState.set_flag(&"scooter_part_1")
	GameState.set_flag(&"scooter_part_4")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	GameState.from_dictionary(saved)
	_renew_owner()
	await _wait_seconds(0.6)
	assert_true(_owner.has_wreck())
	assert_true(_owner.wreck.shows_part(1))
	assert_false(_owner.wreck.shows_part(2))
	assert_true(_owner.wreck.shows_part(4))


func test_tuning_turns_the_wreck_into_a_faster_scooter_on_the_same_spot() -> void:
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	await _wait_seconds(1.0)
	var spot := _owner.wreck.global_position
	var wreck := _owner.wreck
	GameState.set_flag(ScooterParts.FLAG)
	await _wait_seconds(1.5)
	assert_false(_owner.has_wreck())
	assert_false(is_instance_valid(wreck))
	assert_true(_owner.has_scooter())
	assert_eq(_owner.scooter.data.resource_path, ScooterOwner.TUNED_DATA.resource_path)
	assert_gt(_owner.scooter.data.top_speed_kmh, (load("res://vehicles/data/scooter.tres") as VehicleData).top_speed_kmh)
	assert_lt(_get_flat_distance(_owner.scooter.global_position, spot), 0.5, "Where the wreck stood")
	assert_eq(_owner.scooter.get_grounded_wheel_count(), 4)
	# Saved and loaded it is still the tuned one.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	_renew_owner()
	await _wait_seconds(0.6)
	assert_false(_owner.has_wreck())
	assert_eq(_owner.scooter.data, ScooterOwner.TUNED_DATA)


func test_an_old_save_with_a_scooter_never_sees_the_wreck() -> void:
	GameState.from_dictionary({"flags": ["scooter"], "finished_missions": ["story_toetje"]})
	_renew_owner()
	await _wait_seconds(1.0)
	assert_true(_owner.has_scooter())
	assert_false(_owner.has_wreck())
	assert_ne(_owner.scooter.data, ScooterOwner.TUNED_DATA, "The scooter it always had")
	GameState.set_flag(&"scooter_part_1")
	await wait_physics_frames(3)
	assert_false(_owner.has_wreck())
