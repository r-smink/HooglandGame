extends GutTest
## Missions that use the phone: a step that waits for a call to a friend, and a mission that starts with a message.

const PLACE: Array = [50.0, 60.0]


class FakePeople:
	extends PeopleManager
	var at: Vector3 = Vector3.INF


	func get_person_position(_id: StringName) -> Vector3:
		return at


	func get_display_name(id: StringName) -> String:
		return String(id).capitalize()


var _missions: Missions = null
var _people: FakePeople = null
var _calls: FriendCalls = null
var _said: Array[String] = []


func before_each() -> void:
	GameState.reset()
	_said.clear()
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	_people = FakePeople.new()
	root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = player
	_missions.homes = homes
	_missions.people = _people
	root.add_child(_missions)
	player.global_position = Vector3(50, 0, 50)
	_missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void: _said.append(who + ": " + text))
	var parts: GameParts = autofree(GameParts.new())
	parts.missions = _missions
	_calls = FriendCalls.new()
	_calls.setup(parts)
	root.add_child(_calls)


func after_all() -> void:
	GameState.reset()


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func _start(steps: Array) -> void:
	_missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": steps})


func _make_call_step(extra: Dictionary = {}) -> Dictionary:
	var step := {"type": "call", "person": "kevin", "text": "Bel Kevin", "lines": [
		{"who": "boone", "text": "Kevin, help!"}, {"who": "kevin", "text": "Ik kom eraan."}]}
	step.merge(extra, true)
	return step


func _make_mission(steps: Array, start: Dictionary = {"at": "centrum"}) -> Dictionary:
	return {"id": "t", "chain": "x", "order": 1, "title": "T", "summary": "S", "reward": {}, "start": start,
		"intro": [], "outro": [], "steps": steps}


func test_call_step_waits_for_the_right_friend() -> void:
	_start([_make_call_step(), {"type": "talk", "person": "kevin", "text": "Praat"}])
	assert_eq(_missions.run.get_type(), "call")
	assert_eq(_missions.get_wanted_call(), &"kevin")
	for i in 5:
		_missions._process(0.5)
	assert_eq(_missions.run.step_index, 0, "Nothing but the call ends the step")
	assert_eq(_said, [] as Array[String], "The lines are the call itself")
	PhoneCalls.call_person(&"gerard", null)
	assert_false(_missions.is_talking())
	assert_eq(_missions.run.step_index, 0, "A call to somebody else does not count")
	assert_false(PhoneCalls.is_calling())
	PhoneCalls.call_person(&"kevin", null)
	assert_true(_missions.is_talking())
	assert_eq(_missions.run.step_index, 0, "The step is done after the last line")
	assert_false(PhoneCalls.is_calling(), "The handler took the call over")
	_skip_talk()
	assert_eq(_said, ["Boone: Kevin, help!", "Kevin: Ik kom eraan."] as Array[String])
	assert_eq(_missions.run.get_type(), "talk")
	assert_eq(_missions.get_wanted_call(), &"")


func test_no_call_is_taken_without_a_call_step() -> void:
	assert_false(_calls.take_call(&"kevin"), "No mission runs")
	_start([{"type": "talk", "person": "kevin", "text": "Praat"}])
	assert_false(_calls.take_call(&"kevin"), "The mission waits for a talk, not for a call")
	assert_eq(_missions.run.step_index, 0)


func test_call_during_a_dialogue_is_not_taken() -> void:
	_start([{"type": "goto", "at": [900.0, 900.0], "text": "Ga", "lines": [{"who": "boone", "text": "Op weg."}]},
		_make_call_step()])
	assert_true(_missions.is_talking())
	assert_false(_calls.take_call(&"kevin"))


func test_last_step_can_be_a_call() -> void:
	_start([_make_call_step()])
	assert_true(_calls.take_call(&"kevin"))
	_skip_talk()
	assert_null(_missions.run)
	assert_true(GameState.is_finished(&"t"))


func test_goal_tells_to_take_the_phone_and_the_game_explains_once() -> void:
	watch_signals(EventBus)
	_start([_make_call_step(), _make_call_step({"person": "gerard", "text": "Bel Gerard"})])
	assert_signal_emit_count(EventBus, "message_requested", 1)
	assert_true(GameState.has_flag(Missions.CALL_EXPLAINED_FLAG))
	var goal: String = _missions.call("_get_goal_text")
	assert_true(goal.begins_with("Bel Kevin"), goal)
	assert_string_contains(goal, "Contacten")
	_missions._process(0.01)
	assert_signal_emitted_with_parameters(EventBus, "blip_changed", [&"goal", Vector3.INF, Missions.GOAL_COLOR])
	assert_true(_calls.take_call(&"kevin"))
	_skip_talk()
	assert_eq(_missions.get_wanted_call(), &"gerard")
	assert_signal_emit_count(EventBus, "message_requested", 1, "Explained once per game")


func test_friend_comes_to_the_meeting_place_until_the_mission_is_over() -> void:
	_start([_make_call_step({"meet": PLACE}), {"type": "talk", "person": "kevin", "text": "Praat"}])
	assert_null(_people.get_place(&"kevin"))
	_calls.take_call(&"kevin")
	assert_null(_people.get_place(&"kevin"), "Not before the call is over")
	_skip_talk()
	assert_eq(_people.get_place(&"kevin"), PLACE)
	_people.at = Vector3(50, 0, 60)
	EventBus.person_talked.emit(&"kevin")
	assert_null(_missions.run)
	_missions._process(0.01)
	assert_eq(_people.get_place(&"kevin"), PLACE, "Nobody vanishes in front of the player")
	_people.at = Vector3(50, 0, 60 + PeopleManager.REMOVE_DISTANCE)
	_missions._process(0.01)
	assert_null(_people.get_place(&"kevin"))


func test_friend_goes_home_after_a_cancelled_mission() -> void:
	_start([_make_call_step({"meet": PLACE}), {"type": "talk", "person": "kevin", "text": "Praat"}])
	_calls.take_call(&"kevin")
	_skip_talk()
	_missions.fail("MISSION_CANCELLED")
	_missions._process(0.01)
	assert_null(_people.get_place(&"kevin"), "Out of sight, so home at once")


func test_handler_is_gone_with_the_part() -> void:
	var count := PhoneCalls.handlers.size()
	assert_gt(count, 0)
	_calls.get_parent().remove_child(_calls)
	assert_eq(PhoneCalls.handlers.size(), count - 1)
	_calls.free()


func test_message_start_arrives_once() -> void:
	# "Boone" in the data is the hero: the default hero Jorrit, by his nickname.
	var message := {"from": "kevin", "text": "Boone, kom je even?"}
	var book := MissionBook.new()
	book.add([_make_mission([{"type": "goto", "at": [900.0, 900.0], "text": "Ga"}],
			{"at": [50.0, 50.0], "message": message, "who": "Kevin"}).merged({"requires_flags": ["test_open"]}, true)])
	_missions.book = book
	watch_signals(EventBus)
	_missions.call("_update_offers")
	assert_false(PhoneState.has_message("mission_t"), "Not before the mission can be started")
	GameState.set_flag(&"test_open")
	_missions.call("_update_offers")
	assert_true(PhoneState.has_message(MissionBook.get_message_tag(book.by_id[&"t"])))
	assert_signal_emitted_with_parameters(EventBus, "game_event",
			[PhoneState.EVENT_MESSAGE, {"contact": "kevin", "text": "Duitser, kom je even?", "tag": "mission_t"}])
	assert_eq(PhoneState.get_unread(&"kevin"), 1)
	_missions.call("_update_offers")
	_missions.start_mission(book.by_id[&"t"])
	_missions.fail("MISSION_CANCELLED")
	assert_eq(PhoneState.get_thread(&"kevin").size(), 1, "Once, also when the mission is offered again")
	# The message survives saving, so it does not come again after loading.
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.from_dictionary(data)
	_missions.call("_update_offers")
	assert_eq(PhoneState.get_thread(&"kevin").size(), 1)


func test_mission_with_a_message_starts_in_the_usual_way() -> void:
	var book := MissionBook.new()
	book.add([_make_mission([_make_call_step()], {"person": "gerard", "message": {"from": "gerard", "text": "Kom!"}})])
	_missions.book = book
	_missions.call("_update_offers")
	assert_eq(PhoneState.get_thread(&"gerard").size(), 1)
	assert_null(_missions.run)
	EventBus.person_talked.emit(&"gerard")
	assert_eq(_missions.get_wanted_call(), &"kevin")


func test_first_phone_mission_sends_its_message_when_the_farm_is_reached() -> void:
	_missions.call("_update_offers")
	assert_eq(PhoneState.get_talks(), [] as Array[StringName])
	for id: StringName in [&"story_01", &"story_bike", &"story_toetje", &"rats_01", &"story_02"]:
		GameState.finished_missions[id] = true
	_missions.call("_update_offers")
	assert_eq(PhoneState.get_talks(), [&"esmee"] as Array[StringName])
	assert_true(PhoneState.has_message("mission_phone_01"))


func test_hero_calls_somebody_else_instead_of_himself() -> void:
	var step := _make_call_step({"person": "colin", "if_hero": {"colin": {"person": "jorrit", "text": "Bel Jorrit",
		"lines": [{"who": "jorrit", "text": "Moin."}]}}})
	var later := {"type": "talk", "person": "colin", "text": "Praat met Colin",
		"if_hero": {"colin": {"person": "jorrit", "text": "Praat met Jorrit"}}}
	for hero: StringName in [&"mitch", &"roy", &"colin"]:
		var book := MissionBook.new()
		book.add([_make_mission([step.duplicate(true), later.duplicate(true)])])
		book.use_own_versions(hero)
		var steps: Array = book.by_id[&"t"]["steps"]
		var helper := "jorrit" if hero == &"colin" else "colin"
		assert_eq(steps[0]["person"], helper, str(hero))
		assert_eq(steps[1]["person"], helper, str(hero))
		assert_eq(steps[0]["text"], "Bel Jorrit" if hero == &"colin" else "Bel Kevin")
		assert_eq(steps[0]["lines"].size(), 1 if hero == &"colin" else 2)
		assert_false(steps[0].has("if_hero") or steps[1].has("if_hero"))
		assert_false(MissionBook.is_own(book.by_id[&"t"]), "The mission itself is the usual one")


func test_hero_never_gets_a_message_from_himself() -> void:
	var start := {"at": "centrum", "message": {"from": "rick", "from_if_hero": "esmee", "text": "Kom!", "text_if_hero": "Kom nou!"}}
	for hero: StringName in [&"mitch", &"rick"]:
		var book := MissionBook.new()
		book.add([_make_mission([{"type": "goto", "at": "centrum", "text": "Ga"}], start.duplicate(true))])
		book.use_own_versions(hero)
		var message := MissionBook.get_message(book.by_id[&"t"])
		assert_eq(message["from"], "esmee" if hero == &"rick" else "rick")
		assert_eq(message["text"], "Kom nou!" if hero == &"rick" else "Kom!")


func test_mistakes_in_a_call_step_are_found() -> void:
	var other := {"person": "jorrit", "text": "Bel Jorrit", "lines": [{"who": "jorrit", "text": "Moin."}]}
	var good := _make_call_step({"person": "colin", "meet": "centrum", "if_hero": {"colin": other}})
	assert_eq(MissionBook.find_mistakes(_make_mission([good])), PackedStringArray())
	assert_eq(MissionBook.find_mistakes(_make_mission([_make_call_step()])), PackedStringArray(),
			"Somebody who is never the hero needs no other helper")
	var changes: Array[Dictionary] = [
		{"person": "nobody"}, {"lines": []}, {"meet": "no_such_point"}, {"if_hero": {}},
		{"if_hero": {"colin": {"text": "Bel jezelf"}}}, {"if_hero": {"colin": {"person": "nobody"}}},
		{"if_hero": {"colin": other.merged({"type": "talk"})}}, {"if_hero": {"cherly": other, "colin": other}},
		{"if_hero": {"colin": other.merged({"lines": [{"who": "jorrit"}]}, true)}}, {"if_hero": "jorrit"}]
	for change in changes:
		var broken := good.duplicate(true)
		broken.merge(change, true)
		assert_gt(MissionBook.find_mistakes(_make_mission([broken])).size(), 0, str(change))
	var without_lines := good.duplicate(true)
	without_lines.erase("lines")
	assert_gt(MissionBook.find_mistakes(_make_mission([without_lines])).size(), 0)
	assert_gt(MissionBook.find_mistakes(_make_mission([{"type": "goto", "at": "centrum", "text": "Ga", "meet": "centrum"}])).size(), 0)
	# Another step can also be different for one hero.
	var talk := {"type": "talk", "person": "colin", "text": "Praat", "if_hero": {"colin": {"person": "jorrit"}}}
	assert_eq(MissionBook.find_mistakes(_make_mission([talk])), PackedStringArray())
	talk["if_hero"] = {"colin": {"at": "no_such_point"}}
	assert_gt(MissionBook.find_mistakes(_make_mission([talk])).size(), 0)


func test_mistakes_in_a_message_start_are_found() -> void:
	var step := {"type": "goto", "at": "centrum", "text": "Ga"}
	var good: Array[Dictionary] = [{"from": "esmee", "text": "Kom!"}, {"from": "rick", "from_if_hero": "esmee", "text": "Kom!"}]
	for message in good:
		assert_eq(MissionBook.find_mistakes(_make_mission([step], {"at": "centrum", "message": message})), PackedStringArray())
	var broken: Array = [{"from": "esmee"}, {"text": "Kom!"}, {"from": "nobody", "text": "Kom!"}, {"from": "rick", "text": "Kom!"},
		{"from": "rick", "from_if_hero": "rick", "text": "Kom!"}, {"from": "esmee", "from_if_hero": "rick", "text": "Kom!"}, "Kom!"]
	for message: Variant in broken:
		assert_gt(MissionBook.find_mistakes(_make_mission([step], {"at": "centrum", "message": message})).size(), 0, str(message))
	assert_gt(MissionBook.find_mistakes(_make_mission([step], {"message": good[0]})).size(), 0, "A place or a person is still needed")
