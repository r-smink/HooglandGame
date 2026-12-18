extends GutTest
## Willem as a training buddy: he asks the hero along in the morning, coaches in the gym, makes training go
## faster and sends his mate to the bike shop.

const WILLEM: StringName = &"jurn"

var _root: Node3D
var _player: Player
var _homes: HomeManager
var _people: PeopleManager
var _missions: Missions
var _gym: Gym
var _buddy: Buddy
var _coach: WillemCoach
## Every line that was on screen: [who, text].
var _shown: Array[Array] = []


func before_each() -> void:
	GameState.reset()
	DayNight.set_hour(7.0)
	_shown.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	var camera: FollowCamera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = camera
	_root.add_child(_player)
	camera.follow_player(_player)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	_root.add_child(_homes)
	# Without a player nobody is put in the world, the names and lines are all that is needed.
	_people = load("res://people/people_manager.tscn").instantiate()
	_root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = _player
	_missions.homes = _homes
	_missions.people = _people
	_root.add_child(_missions)
	_missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void: _shown.append([who, text]))
	_gym = load("res://gym/gym.tscn").instantiate()
	_gym.player = _player
	_gym.data = _gym.data.duplicate()
	_gym.data.session_seconds = 1.0
	_gym.data.stamina_cost = 1.0
	_gym.data.result_seconds = 0.2
	_gym.data.xp_full = 100.0
	_root.add_child(_gym)
	# Only this part, the other parts of Buddy have their own tests.
	_buddy = autofree(Buddy.new())
	_buddy.player = _player
	_buddy.homes = _homes
	_buddy.people = _people
	_buddy.missions = _missions
	_buddy.gym = _gym
	_coach = WillemCoach.new()
	_coach.setup(_buddy)
	_root.add_child(_coach)
	var ground := StaticBody3D.new()
	ground.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(3, 39.5, 5)
	_root.add_child(ground)
	_player.global_position = Vector3(3, 40.02, 5)
	await wait_physics_frames(5)


func after_all() -> void:
	GameState.reset()


func _talk() -> void:
	EventBus.person_talked.emit(WILLEM)


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


## One session without pressing anything. Returns the fitness experience it gave.
func _train() -> float:
	var before := Skills.get_xp(Skills.FITNESS)
	assert_true(_gym.start(0), "The session starts")
	while _gym.is_training():
		await get_tree().physics_frame
	return Skills.get_xp(Skills.FITNESS) - before


func _texts() -> Array:
	return _shown.map(func(line: Array) -> String: return line[1])


func test_every_line_has_a_dutch_text() -> void:
	var keys: Array[String] = ["GYM_WITH_WILLEM"]
	for kind: Array in [["WILLEM_COACH", WillemCoach.COACH_LINES], ["WILLEM_COACH_MATE", WillemCoach.COACH_LINES_MATE],
			["WILLEM_SHOP", WillemCoach.SHOP_LINES], ["WILLEM_TRAINED", WillemCoach.TRAINED_LINES],
			["WILLEM_TRAINED_MATE", WillemCoach.TRAINED_LINES_MATE], ["WILLEM_MATE", WillemCoach.MATE_SPEECH.size()]]:
		for index: int in kind[1]:
			keys.append("%s_%d" % [kind[0], index + 1])
	for kind: Array in [["WILLEM_INVITE", WillemCoach.INVITES], ["WILLEM_INVITE_MATE", WillemCoach.INVITES_MATE]]:
		for index: int in kind[1]:
			for part: String in ["A", "B", "C"]:
				keys.append("%s_%d_%s" % [kind[0], index + 1, part])
	for key in keys:
		var text := tr(key)
		assert_ne(text, key, key)
		assert_false(text.contains("\u2013") or text.contains("\u2014"), key + " has no long dashes")
		if key.contains("_MATE") or key.begins_with("WILLEM_SHOP"):
			assert_true(key in ["WILLEM_MATE_3", "WILLEM_INVITE_MATE_1_B", "WILLEM_INVITE_MATE_2_B", "WILLEM_MATE_5"]
					or text.contains("Maat"), key + " says Maat")
		if key.begins_with("WILLEM_SHOP"):
			assert_true(text.contains("Blom Hoogland") and text.contains("Zevenhuizerstraat"), key)
			assert_true(text.to_lower().contains("fiets"), key)


func test_willem_asks_the_hero_along_in_the_morning() -> void:
	watch_signals(_coach)
	_talk()
	assert_true(_missions.is_talking())
	assert_eq(_shown[0], ["Willem", _missions.get_text(tr("WILLEM_INVITE_1_A"))])
	assert_string_contains(_shown[0][1], "trainen")
	assert_false(WillemBuddy.is_invited(), "He goes when the talk is over")
	_skip_talk()
	assert_eq(_shown.size(), 3)
	assert_eq(_shown[1][0], _missions.get_display_name("boone"), "The hero says yes")
	assert_eq(_shown[2][0], "Willem")
	assert_true(WillemBuddy.is_invited())
	assert_signal_emit_count(_coach, "said", 1)
	# In the gym he coaches, with a new line each time.
	_shown.clear()
	for index in WillemCoach.COACH_LINES + 1:
		_talk()
		_skip_talk()
	assert_eq(_shown.size(), WillemCoach.COACH_LINES + 1)
	assert_eq(_shown[0], ["Willem", tr("WILLEM_COACH_1")])
	assert_eq(_shown[1], ["Willem", tr("WILLEM_COACH_2")])
	assert_eq(_shown[WillemCoach.COACH_LINES], _shown[0], "Then they start again")
	# The next morning he asks again, in other words.
	DayNight.skip_to(6.0)
	_shown.clear()
	_talk()
	_skip_talk()
	assert_eq(_shown[0], ["Willem", tr("WILLEM_INVITE_2_A")])
	assert_true(WillemBuddy.is_invited())


func test_no_invite_later_in_the_day() -> void:
	for hour: float in [11.0, 5.5, 10.0]:
		DayNight.set_hour(hour)
		_shown.clear()
		_talk()
		_skip_talk()
		assert_false(WillemBuddy.is_invited(), "hour %.1f" % hour)
		assert_eq(_shown.size(), 1, "His own chatter")
		assert_has((_people.get_person(WILLEM)["chatter"] as Array).map(func(line: String) -> String: return _missions.get_text(line)), _shown[0][1])


func test_an_invite_that_is_cut_off_comes_back() -> void:
	_talk()
	_missions.hud.dialogue.clear()
	assert_false(WillemBuddy.is_invited())
	_talk()
	_skip_talk()
	assert_true(WillemBuddy.is_invited())


func test_a_mission_step_with_willem_goes_first() -> void:
	_missions.run = MissionRun.new({"id": "t", "title": "T", "chain": "side", "order": 1, "start": {"person": "jurn"},
			"intro": [], "outro": [], "steps": [
				{"type": "talk", "person": "jurn", "text": "Praat met Willem", "lines": [{"who": "jurn", "text": "Hoi."}]},
				{"type": "goto", "at": [0.0, 0.0], "text": "Ga"}]})
	_missions.run.next_step()
	_talk()
	assert_eq(_shown, [["Willem", "Hoi."]])
	_skip_talk()
	assert_false(WillemBuddy.is_invited())
	# After that step he asks, also during the mission.
	_talk()
	_skip_talk()
	assert_true(WillemBuddy.is_invited())
	_missions.fail("MISSION_CANCELLED")


func test_nothing_happens_when_the_hero_is_willem() -> void:
	GameState.hero = WILLEM
	_talk()
	_skip_talk()
	assert_false(WillemBuddy.is_invited())
	assert_eq(_shown.size(), 1)
	assert_does_not_have(_texts(), tr("WILLEM_INVITE_1_A"))
	EventBus.game_event.emit(Gym.EVENT, {})
	assert_false(_coach.is_waiting())


func test_another_hero_is_called_by_his_own_name() -> void:
	GameState.hero = &"colin"
	_talk()
	_skip_talk()
	assert_eq(_shown[0][0], "Willem")
	assert_string_contains(_shown[0][1], "Kale")
	assert_false(str(_shown[0][1]).contains("Boone"))
	assert_eq(_shown[1][0], "Kale")
	assert_true(WillemBuddy.is_invited())


func test_training_with_willem_gives_more_experience() -> void:
	var alone: float = await _train()
	assert_eq(_gym.hud.note, "")
	assert_eq(alone, roundf(_gym.data.xp_full * _gym.data.xp_lowest_share), "A session without one good move")
	assert_false(_coach.is_waiting(), "Willem was not there")
	_talk()
	_skip_talk()
	assert_true(_gym.start(0))
	assert_eq(_gym.hud.note, "Met Willem: x1,3")
	while _gym.is_training():
		await get_tree().physics_frame
	var together := Skills.get_xp(Skills.FITNESS) - alone
	gut.p("Alone %.0f experience, with Willem %.0f" % [alone, together])
	assert_almost_eq(together, alone * WillemBuddy.DATA.xp_factor, 0.51)
	assert_eq(together, 39.0)
	assert_eq(_gym.hud.get("_result")[3], "Met Willem: x1,3", "The result tells it too")
	assert_eq(_gym.hud.note, "")
	# He says how it went when the result is gone, and that day counts once.
	assert_eq(WillemBuddy.get_trainings(), 1)
	assert_true(_coach.is_waiting())
	_shown.clear()
	assert_true(_gym.hud.is_showing_result())
	assert_eq(_shown.size(), 0)
	await wait_seconds(0.5)
	assert_false(_coach.is_waiting())
	assert_eq(_shown, [["Willem", tr("WILLEM_TRAINED_1")]])
	_skip_talk()
	var again: float = await _train()
	assert_eq(again, together, "Still faster")
	assert_eq(WillemBuddy.get_trainings(), 1)
	assert_false(_coach.is_waiting())


func test_a_session_that_was_too_short_does_not_count() -> void:
	_talk()
	_skip_talk()
	_gym.data.session_seconds = 30.0
	_gym.data.stop_grace = 0.0
	assert_true(_gym.start(0))
	await wait_physics_frames(3)
	_gym.stop()
	assert_eq(Skills.get_xp(Skills.FITNESS), 0.0)
	assert_eq(WillemBuddy.get_trainings(), 0)
	assert_false(_coach.is_waiting())
	assert_eq(_gym.hud.get("_result")[3], "")


func test_the_fifth_training_makes_the_hero_his_mate() -> void:
	watch_signals(_coach)
	GameState.extra[WillemBuddy.KEY] = {"trainings": WillemBuddy.DATA.trainings_for_mate - 1, "invite_day": DayNight.get_day()}
	EventBus.game_event.emit(Gym.EVENT, {"gym": "x", "machine": "bench", "quality": 1.0, "xp": 50.0})
	assert_true(WillemBuddy.is_mate())
	assert_true(_coach.is_waiting())
	await wait_process_frames(3)
	assert_false(_coach.is_waiting())
	assert_true(_missions.is_talking())
	_skip_talk()
	assert_eq(_shown.size(), WillemCoach.MATE_SPEECH.size())
	assert_eq(_shown[0][0], "Willem")
	assert_eq(_shown[1][0], _missions.get_display_name("boone"))
	var speech := " ".join(_texts())
	for part: String in ["Maat", "Blom Hoogland", "Zevenhuizerstraat 101", "op de fiets", "plan"]:
		assert_string_contains(speech, part)
	assert_signal_emit_count(_coach, "said", 1)
	# Until the bike is rebuilt he reminds his mate of the shop, also in the gym.
	_shown.clear()
	for index in 2:
		_talk()
		_skip_talk()
	assert_eq(_texts(), [tr("WILLEM_SHOP_1"), tr("WILLEM_SHOP_2")])
	DayNight.skip_to(6.0)
	DayNight.set_hour(12.0)
	assert_false(WillemBuddy.is_invited())
	_shown.clear()
	_talk()
	_skip_talk()
	assert_eq(_texts(), [tr("WILLEM_SHOP_3")])
	# Inside the shop the shop does the talking.
	_homes.set("_inside", WillemBuddy.SHOP)
	assert_false(_coach.try_talk(WILLEM))
	DayNight.skip_to(7.0)
	assert_false(_coach.try_invite(WILLEM))
	_homes.set("_inside", &"")
	# With the electric bike he is a mate who coaches.
	WillemBuddy.finish_bike()
	_shown.clear()
	_talk()
	_skip_talk()
	assert_eq(_shown[0], ["Willem", tr("WILLEM_INVITE_MATE_1_A")])
	_shown.clear()
	_talk()
	_skip_talk()
	assert_eq(_texts(), [tr("WILLEM_COACH_MATE_1")])
	EventBus.game_event.emit(Gym.EVENT, {})
	await wait_process_frames(3)
	assert_eq(_texts().back(), tr("WILLEM_TRAINED_MATE_1"))
	assert_signal_emit_count(_coach, "said", 7)


func test_the_mate_speech_waits_for_a_mission_that_talks() -> void:
	GameState.extra[WillemBuddy.KEY] = {"trainings": WillemBuddy.DATA.trainings_for_mate - 1, "invite_day": DayNight.get_day()}
	_missions.hud.dialogue.say([{"who": "Iemand", "text": "Eerst ik."}], Callable())
	EventBus.game_event.emit(Gym.EVENT, {})
	await wait_process_frames(3)
	assert_true(_coach.is_waiting())
	assert_eq(_shown.size(), 1)
	_missions.hud.dialogue.call("_next")
	await wait_process_frames(3)
	assert_false(_coach.is_waiting())
	assert_eq(_shown[1], ["Willem", _missions.get_text(tr("WILLEM_MATE_1"))])
