extends GutTest
## The notebook in every home and at the farm, and saving after a mission.

const FILE: String = "user://test_saving/auto.json"
const PLAYER_RADIUS: float = 0.35

var _player: Player
var _homes: HomeManager
var _save_game: SaveGame


func before_each() -> void:
	GameState.reset()
	_player = load("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_save_game = SaveGame.new()
	_save_game.path = FILE
	_save_game.player = _player
	_save_game.enabled = true
	add_child_autofree(_save_game)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	add_child_autofree(_homes)


func after_each() -> void:
	GameState.reset()
	SaveGame.delete(FILE)
	if DirAccess.dir_exists_absolute(FILE.get_base_dir()):
		DirAccess.remove_absolute(FILE.get_base_dir())


func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	_player._unhandled_input(event)


func _is_free(at: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
	return _homes.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Saves with the button in front of a notebook, and returns where the player was standing.
func _use_notebook(zone: Interactable, label: String) -> Vector3:
	SaveGame.delete(FILE)
	var front := zone.global_transform * Vector3(0, 0, 0.35)
	assert_true(_is_free(front), "%s has room to stand" % label)
	assert_false(_is_free(zone.global_transform * Vector3(0, 0, -0.45)), "%s has a table" % label)
	_player.teleport(front + Vector3.UP * 0.05, 0.0)
	await wait_physics_frames(10)
	assert_eq(_player._current_prompt, "PROMPT_SAVE", label)
	watch_signals(EventBus)
	_press_interact()
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GAME_SAVED")])
	assert_true(SaveGame.has_save(FILE), label)
	return front


func test_every_home_has_a_notebook_that_saves() -> void:
	var homes := HomeManager.load_homes()
	var people := PeopleManager.load_people()
	var saved := 0
	for household in homes:
		if not homes[household].has("save_point"):
			continue
		_player.teleport(_homes.get_entrance(household), 0.0)
		_save_game.save_start()
		await _homes.enter(household)
		var front := await _use_notebook(_homes._interior.get_node("SaveZone") as Interactable, household)
		# Nobody stands in the way, and no mission spot takes the button.
		for spot: String in homes[household]["spots"]:
			assert_gt(_homes.get_spot(household, spot).origin.distance_to(front), 1.0, "%s %s" % [household, spot])
		for id in people:
			var place := str(people[id]["at"])
			if place.begins_with("home_%s_" % household):
				assert_gt(WorldPoints.resolve(place).origin.distance_to(front), 1.2, place)
		var at: Array = SaveGame.read_file(FILE)["player"]["position"]
		assert_lt(float(at[1]), SaveGame.OUTDOOR_HEIGHT, "goes on at the front door")
		saved += 1
		await _homes.leave()
	assert_eq(saved, 8)


func test_the_farm_has_a_notebook_too() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.position.y = -0.02
	add_child_autofree(ground)
	_player.teleport(WorldPoints.resolve("farm_house").origin, 0.0)
	_save_game.save_start()
	await wait_physics_frames(3)
	var zone: Interactable = _homes.get_node("FarmSavePoint/SaveZone")
	assert_lt(zone.global_position.distance_to(WorldPoints.resolve("farm_house").origin), 12.0)
	SaveGame.delete(FILE)
	_player.teleport(zone.global_transform * Vector3(0, 0.05, 0.35), 0.0)
	await wait_physics_frames(10)
	assert_eq(_player._current_prompt, "PROMPT_SAVE")
	_press_interact()
	assert_true(SaveGame.has_save(FILE))


func test_a_finished_mission_is_saved_with_its_reward() -> void:
	_save_game.save_start()
	SaveGame.delete(FILE)
	watch_signals(EventBus)
	GameState.finished_missions[&"story_01"] = true
	EventBus.mission_finished.emit(&"story_01")
	GameState.earn(75.0)
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GAME_SAVED")])
	var state: Dictionary = SaveGame.read_file(FILE)["state"]
	assert_has(state["finished_missions"], "story_01")
	assert_eq(int(state["cents"]), roundi((GameState.START_EUROS + 75.0) * 100.0))


func test_saves_by_itself_and_on_closing() -> void:
	_save_game.save_start()
	SaveGame.delete(FILE)
	_save_game._process(SaveGame.AUTOSAVE_SECONDS + 1.0)
	assert_true(SaveGame.has_save(FILE), "every minute")
	SaveGame.delete(FILE)
	_save_game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(SaveGame.has_save(FILE), "when the window closes")


func test_a_failed_save_is_told() -> void:
	watch_signals(EventBus)
	assert_false(_save_game.save_and_tell(), "The player was never outside")
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GAME_NOT_SAVED")])


func test_nothing_happens_when_saving_is_off() -> void:
	_save_game.enabled = false
	watch_signals(EventBus)
	EventBus.game_event.emit(&"save_requested", {})
	assert_signal_not_emitted(EventBus, "message_requested")
	assert_false(SaveGame.has_save(FILE))
