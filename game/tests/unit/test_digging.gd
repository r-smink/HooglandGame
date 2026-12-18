extends GutTest
## Digging for worms: what the ground is made of, the prompt, the dig and the empty spot.

const GRASS_AT := Vector3(10, 0, 10)
const ROAD_AT := Vector3(10, 0, 50)
const WET_AT := Vector3(26, 0, 10)
const GARDEN_AT := Vector3(50, 0, 50)

var _digging: Digging = null
var _player: Player = null
var _messages: Array[String] = []


func before_each() -> void:
	GameState.reset()
	_messages.clear()


func after_each() -> void:
	if EventBus.message_requested.is_connected(_note):
		EventBus.message_requested.disconnect(_note)
	GameState.reset()


func _note(text: String) -> void:
	_messages.append(text)


func _square(low: Vector2, high: Vector2) -> Dictionary:
	return {"points": PackedVector3Array([Vector3(low.x, 0, low.y), Vector3(high.x, 0, low.y), Vector3(high.x, 0, high.y),
			Vector3(low.x, 0, high.y)]), "indices": PackedInt32Array([0, 1, 2, 0, 2, 3])}


## Grass from 0 to 30 with a pond from 30 to 40 beside it, a garden from 40 to 60 and a road for the rest.
func _get_surfaces() -> Dictionary[String, Dictionary]:
	return {"grass": _square(Vector2(0, 0), Vector2(30, 30)), "water": _square(Vector2(30, 0), Vector2(40, 30)),
		"garden": _square(Vector2(40, 40), Vector2(60, 60)), "asphalt": _square(Vector2(0, 40), Vector2(40, 60))}


func _make_mesh(kinds: Array[String]) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var surfaces := _get_surfaces()
	for kind in kinds:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surfaces[kind]["points"]
		arrays[Mesh.ARRAY_INDEX] = surfaces[kind]["indices"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, kind)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance


## A chunk as tools/godot_scripts/bake_world.gd makes it, moved away from the origin.
func _make_world(chunk_at: Vector3 = Vector3(256, 0, -256)) -> Vector3:
	var root: Node3D = add_child_autofree(Node3D.new())
	var chunk := Node3D.new()
	chunk.position = chunk_at
	root.add_child(chunk)
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = PhysicsLayers.WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	floor_shape.shape = box
	floor_shape.position = Vector3(30, -0.5, 30)
	body.add_child(floor_shape)
	chunk.add_child(body)
	var ground := _make_mesh(["grass", "garden", "asphalt"])
	ground.name = GroundKind.GROUND_NODE
	chunk.add_child(ground)
	var water := _make_mesh(["water"])
	water.name = GroundKind.WATER_NODE
	chunk.add_child(water)
	_player = load("res://player/player.tscn").instantiate()
	root.add_child(_player)
	_digging = load("res://digging/digging.tscn").instantiate()
	_digging.player = _player
	root.add_child(_digging)
	EventBus.message_requested.connect(_note)
	return chunk_at


func _stand(at: Vector3) -> void:
	_player.teleport(at + Vector3.UP * 0.1, 0.0)
	await wait_physics_frames(20)
	await wait_process_frames(20)


## Stands on ground with worms, with the spade, and waits until the chunk is sorted.
func _stand_ready(at: Vector3) -> void:
	await _stand(at)
	await wait_until(_digging.can_dig, 5.0)


func test_ground_kinds_are_found_per_spot() -> void:
	var surfaces: Array[Dictionary] = []
	var squares := _get_surfaces()
	for kind: String in ["grass", "water", "garden"]:
		surfaces.append({"kind": kind, "points": squares[kind]["points"], "indices": squares[kind]["indices"]})
	var ground := GroundKind.build(surfaces)
	assert_eq(ground.get_kind(Vector2(10, 10)), "grass")
	assert_eq(ground.get_kind(Vector2(29.5, 0.5)), "grass")
	assert_eq(ground.get_kind(Vector2(35, 20)), "water")
	assert_eq(ground.get_kind(Vector2(50, 50)), "garden")
	assert_eq(ground.get_kind(Vector2(10, 50)), "", "The road was not asked for")
	assert_eq(ground.get_kind(Vector2(-500, 900)), "")
	assert_true(ground.is_near(Vector2(26, 10), "water", 7.0))
	assert_false(ground.is_near(Vector2(10, 10), "water", 7.0))


func test_worm_count_stays_in_range() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var settings := Digging.SETTINGS
	var seen: Dictionary[int, bool] = {}
	for index in 200:
		var dry := Digging.get_worm_count(false, random)
		var wet := Digging.get_worm_count(true, random)
		assert_between(dry, 1, 4)
		assert_between(wet, settings.min_worms + settings.wet_bonus, settings.max_worms + settings.wet_bonus)
		seen[dry] = true
	assert_eq(seen.size(), 4, "1 to 4 worms")


func test_only_with_a_spade_and_only_on_grass() -> void:
	var origin := _make_world()
	watch_signals(EventBus)
	await _stand(origin + GRASS_AT)
	assert_true(_player.is_on_floor())
	assert_eq(_digging.get_kind_at(_player.global_position), "", "Not known yet: the chunk is being sorted")
	await wait_until(func() -> bool: return _digging.get_kind_at(_player.global_position) == "grass", 5.0)
	assert_eq(_digging.get_kind_at(_player.global_position), "grass")
	assert_false(_digging.can_dig(), "No spade")
	assert_false(_digging.start_dig())
	GameState.add_item(Digging.SPADE)
	await wait_until(_digging.can_dig, 5.0)
	assert_true(_digging.can_dig())
	assert_signal_emitted_with_parameters(EventBus, "interaction_prompt_changed", [Digging.PROMPT])
	await _stand(origin + ROAD_AT)
	assert_eq(_digging.get_kind_at(_player.global_position), "")
	assert_false(_digging.can_dig(), "Not on the road")
	assert_false(_digging.start_dig())
	assert_signal_emitted_with_parameters(EventBus, "interaction_prompt_changed", [""])
	await _stand_ready(origin + GARDEN_AT)
	assert_true(_digging.can_dig(), "A garden has worms too")
	# Indoors is high above the map.
	assert_eq(_digging.get_kind_at(origin + GRASS_AT + Vector3.UP * 300.0), "")


func test_another_prompt_goes_first() -> void:
	var origin := _make_world()
	GameState.add_item(Digging.SPADE)
	await _stand_ready(origin + GRASS_AT)
	assert_true(_digging.can_dig())
	EventBus.interaction_prompt_changed.emit("PROMPT_TALK")
	await wait_process_frames(5)
	assert_false(_digging.can_dig(), "Somebody to talk to is there")
	EventBus.interaction_prompt_changed.emit("")
	await wait_process_frames(5)
	assert_true(_digging.can_dig())


func test_dig_gives_worms_costs_energy_and_empties_the_spot() -> void:
	var origin := _make_world()
	GameState.add_item(Digging.SPADE)
	await _stand_ready(origin + GRASS_AT)
	var events: Array[Dictionary] = []
	var note := func(event: StringName, data: Dictionary) -> void:
		if event == &"worms_dug":
			events.append(data)
	EventBus.game_event.connect(note)
	var energy := _player.stamina.get_ratio()
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	_digging._unhandled_input(press)
	assert_true(_digging.is_digging())
	assert_false(_digging.can_dig())
	await wait_until(func() -> bool: return not _digging.is_digging(), 10.0)
	EventBus.game_event.disconnect(note)
	var worms := GameState.count_item(Digging.WORMS)
	assert_between(worms, 1.0, 4.0)
	assert_eq(events.size(), 1)
	assert_eq(events[0], {"count": int(worms), "wet": false, "ground": "grass"})
	assert_lt(_player.stamina.get_ratio(), energy, "Digging is work")
	assert_eq(_messages.size(), 1, "One line about the worms, nobody watches")
	# The same spot is empty for a while, a few steps further is fine.
	assert_false(_digging.start_dig())
	assert_eq(_messages.size(), 2)
	assert_eq(GameState.count_item(Digging.WORMS), worms)
	await _stand_ready(origin + GRASS_AT + Vector3(6, 0, 0))
	assert_true(_digging.start_dig())


func test_wet_ground_gives_more_and_walking_away_stops() -> void:
	var origin := _make_world()
	GameState.add_item(Digging.SPADE)
	await _stand_ready(origin + WET_AT)
	var wet: Array[bool] = []
	var note := func(event: StringName, data: Dictionary) -> void:
		if event == &"worms_dug":
			wet.append(data["wet"])
	EventBus.game_event.connect(note)
	assert_true(_digging.start_dig())
	await wait_until(func() -> bool: return not _digging.is_digging(), 10.0)
	assert_eq(wet, [true] as Array[bool])
	assert_between(GameState.count_item(Digging.WORMS), 2.0, 5.0)
	var worms := GameState.count_item(Digging.WORMS)
	await _stand_ready(origin + GRASS_AT)
	assert_true(_digging.start_dig())
	_player.teleport(origin + GRASS_AT + Vector3(0, 0.1, 5), 0.0)
	await wait_process_frames(5)
	EventBus.game_event.disconnect(note)
	assert_false(_digging.is_digging(), "Walked away")
	assert_eq(GameState.count_item(Digging.WORMS), worms)


class FakeWitnesses:
	extends Node


	func _ready() -> void:
		add_to_group(Residents.WITNESS_GROUP)


	func has_witness(_at: Vector3, _distance: float) -> bool:
		return true


func test_digging_in_a_garden_with_somebody_watching_gets_a_line() -> void:
	var origin := _make_world()
	add_child_autofree(FakeWitnesses.new())
	GameState.add_item(Digging.SPADE)
	await _stand_ready(origin + GARDEN_AT)
	assert_true(_digging.start_dig())
	await wait_until(func() -> bool: return not _digging.is_digging(), 10.0)
	assert_eq(_messages.size(), 2)
	assert_true(_messages[1].begins_with("Bewoner: "), _messages[1])
	# On plain grass nobody minds.
	_messages.clear()
	await _stand_ready(origin + GRASS_AT)
	assert_true(_digging.start_dig())
	await wait_until(func() -> bool: return not _digging.is_digging(), 10.0)
	assert_eq(_messages.size(), 1)
