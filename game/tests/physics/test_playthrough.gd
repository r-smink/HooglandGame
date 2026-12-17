extends GutTest
## A robot plays every mission in the real main scene, from the first to the last.
## It jumps to the goals and fakes farm work and shopping, the mission system itself is real.

const MAX_FRAMES_PER_STEP: int = 4000

var _main: Node = null
var _player: Player = null
var _missions: Missions = null


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.action_release("interact")
	GameState.reset()


func test_all_missions_can_be_finished() -> void:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	_player = _main.get_node("%Player")
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	for child in _main.get_children():
		if child is Missions:
			_missions = child
	assert_not_null(_missions)
	_main.set_physics_process(false)
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	var total := _missions.book.by_id.size()
	var finished := 0
	while finished < total:
		var available := _missions.book.get_available()
		if available.is_empty():
			fail_test("No mission available after %d" % finished)
			return
		for mission in available:
			if not await _play(mission):
				return
			finished += 1
	assert_eq(GameState.finished_missions.size(), total)
	assert_true(GameState.has_flag(&"red_diesel"))
	gut.p("Finished %d missions, %.2f euros left" % [finished, GameState.get_euros()])


func _play(mission: Dictionary) -> bool:
	var id := str(mission["id"])
	_leave_vehicle()
	var start: Dictionary = mission["start"]
	if start.has("person"):
		var at := _missions.people.get_person_position(StringName(str(start["person"])))
		if not at.is_finite():
			fail_test(id + ": giver has no position")
			return false
		_player.global_position = at
		EventBus.person_talked.emit(StringName(str(start["person"])))
	else:
		_missions.start_mission(mission)
	if _missions.run == null or _missions.run.mission != mission:
		fail_test(id + ": did not start")
		return false
	var run := _missions.run
	var frames := 0
	var last_step := -1
	while _missions.run == run:
		if run.step_index != last_step:
			last_step = run.step_index
			frames = 0
		frames += 1
		if frames > MAX_FRAMES_PER_STEP:
			fail_test("%s: stuck in step %d %s, goal %s, player %s" % [
				id, run.step_index + 1, run.get_step(), _missions.call("_get_goal_at"), _player.global_position])
			return false
		_missions.hud.dialogue.set("_seconds_left", 0.0)
		if not _missions.get("_is_talking"):
			_do_step(run, id)
		await get_tree().process_frame
	Input.action_release("interact")
	if not GameState.is_finished(StringName(id)):
		fail_test(id + ": failed")
		return false
	return true


func _do_step(run: MissionRun, id: String) -> void:
	var step := run.get_step()
	if step.is_empty():
		return
	Input.action_release("interact")
	_use_vehicle(str(step.get("vehicle", "any")))
	var goal: Vector3 = _missions.call("_get_goal_at")
	if goal.is_finite():
		_player.global_position = goal
	elif run.get_type() != "pay":
		fail_test("%s: no goal position for step %s" % [id, step])
	match run.get_type():
		"talk":
			EventBus.person_talked.emit(StringName(str(step["person"])))
		"work":
			Input.action_press("interact")
		"pay":
			if not GameState.can_pay(float(step["euros"])):
				fail_test("%s: cannot pay %s" % [id, step["euros"]])
				GameState.earn(float(step["euros"]))
		"event":
			_do_event(step)


func _do_event(step: Dictionary) -> void:
	var event := str(step["event"])
	var data: Dictionary = {"liters": 25.0, "m2": 50.0, "kg": 50.0, "count": 1.0, "euros": 1.0}
	var wanted: Dictionary = step.get("match", {})
	data.merge(wanted, true)
	match event:
		"cow_milked":
			GameState.add_item(&"milk", 25.0)
		"grass_mown":
			GameState.add_item(&"grass", 50.0)
		"crop_harvested":
			GameState.add_item(StringName(str(wanted.get("crop", "maize"))), 50.0)
		"bought":
			GameState.add_item(StringName(str(wanted["item"])))
		"fuel_bought":
			if wanted.get("vehicle", "") == "jerrycan":
				GameState.add_item(&"diesel_can")
	EventBus.game_event.emit(StringName(event), data)


func _use_vehicle(type: String) -> void:
	_leave_vehicle()
	if type == "car" or type == "tractor":
		_player.vehicle = _main.get_node("%Tractor" if type == "tractor" else "%Hatchback")


func _leave_vehicle() -> void:
	_player.vehicle = null


func test_friends_are_at_home() -> void:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	var homes: HomeManager = _main.get("_homes")
	_missions = _main.get("_missions")
	var friends: Array = JSON.parse_string(FileAccess.get_file_as_string("res://people/data/friends.json"))["people"]
	assert_eq(friends.size(), 14)
	var player: Player = _main.get_node("%Player")
	for friend: Dictionary in friends:
		var household := StringName(str(friend["household"]))
		if homes.get_current_home() != household:
			if homes.is_inside():
				await homes.leave()
			player.global_position = homes.get_entrance(household) + Vector3.UP * 0.3
			await homes.enter(household)
			await wait_seconds(1.5)
		assert_true(homes.is_inside(), household)
		var person := _missions.people.get_present(StringName(str(friend["id"])))
		assert_not_null(person, str(friend["id"]) + " is at home")
		if person != null:
			assert_lt(person.global_position.distance_to(player.global_position), 20.0, str(friend["id"]))
