extends GutTest
## Plays the logic of one mission without a world.


func before_each() -> void:
	GameState.reset()


func after_all() -> void:
	GameState.reset()


func _make(steps: Array, extra: Dictionary = {}) -> MissionRun:
	var mission := {"id": "t", "steps": steps}
	mission.merge(extra)
	var run := MissionRun.new(mission)
	watch_signals(run)
	run.next_step()
	return run


func test_event_step_counts_only_matching_events() -> void:
	var run := _make([{"type": "event", "event": "bought", "match": {"item": "bread"}, "count": 2}])
	run.report_event(&"bought", {"item": "cheese"})
	run.report_event(&"sold", {"item": "bread"})
	run.report_event(&"bought", {"item": "bread"})
	assert_signal_not_emitted(run, "finished")
	run.report_event(&"bought", {"item": "bread"})
	assert_signal_emitted(run, "finished")


func test_event_step_can_add_up_a_field() -> void:
	var run := _make([{"type": "event", "event": "grass_mown", "sum": "m2", "count": 100}])
	run.report_event(&"grass_mown", {"m2": 60.0})
	assert_eq(run.progress, 60.0)
	run.report_event(&"grass_mown", {"m2": 50.0})
	assert_signal_emitted(run, "finished")


func test_collect_takes_every_pickup_once() -> void:
	var run := _make([{"type": "collect", "item": "egg", "at": ["centrum", [10.0, 20.0]]}])
	assert_eq(run.get_target(), 2.0)
	run.take_pickup(0)
	run.take_pickup(0)
	assert_signal_not_emitted(run, "finished")
	run.take_pickup(1)
	assert_signal_emitted(run, "finished")


func test_single_position_is_one_pickup() -> void:
	assert_eq(_make([{"type": "collect", "item": "egg", "at": [10.0, 20.0]}]).get_target(), 1.0)


func test_late_race_starts_again() -> void:
	var run := _make([{"type": "race", "seconds": 5, "points": [[0, 0], [1, 1], [2, 2]]}])
	run.tick(100.0)
	run.pass_checkpoint()
	run.tick(3.0)
	assert_eq(run.progress, 1.0)
	run.tick(3.0)
	assert_eq(run.progress, 0.0)
	assert_signal_not_emitted(run, "failed")
	for i in 3:
		run.pass_checkpoint()
	assert_signal_emitted(run, "finished")


func test_mission_time_limit() -> void:
	var run := _make([{"type": "goto", "at": "centrum"}], {"seconds": 10})
	run.tick(9.0)
	assert_signal_not_emitted(run, "failed")
	run.tick(2.0)
	assert_signal_emitted(run, "failed")


func test_flags_of_a_step_are_set_when_it_is_done() -> void:
	var run := _make([{"type": "goto", "at": "centrum", "flags": ["red_diesel"]}, {"type": "goto", "at": "centrum"}])
	assert_false(GameState.has_flag(&"red_diesel"))
	run.advance()
	assert_true(GameState.has_flag(&"red_diesel"))


class FakePeople:
	extends PeopleManager
	var at: Vector3 = Vector3.INF


	func get_person_position(_id: StringName) -> Vector3:
		return at


	func get_display_name(_id: StringName) -> String:
		return "Kevin"


func test_goal_follows_somebody_who_appears_during_the_mission() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	var people := FakePeople.new()
	root.add_child(people)
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = player
	missions.homes = homes
	missions.people = people
	root.add_child(missions)
	player.global_position = Vector3(50, 0, 50)
	missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "goto", "at": [50.0, 50.0], "text": "Ga", "flags": ["test_seen"]},
		{"type": "talk", "person": "kevin", "text": "Praat", "lines": []}]})
	missions._process(0.01)
	assert_true(GameState.has_flag(&"test_seen"))
	assert_eq(missions.run.get_type(), "talk")
	watch_signals(EventBus)
	missions._process(0.01)
	assert_signal_emitted_with_parameters(EventBus, "blip_changed", [&"goal", Vector3(50, 0, 50), Missions.GOAL_COLOR])
	for z: float in [60.0, 61.0]:
		people.at = Vector3(50, 0, z)
		missions._process(0.01)
		assert_signal_emitted_with_parameters(EventBus, "blip_changed", [&"goal", people.at, Missions.GOAL_COLOR])
	people.at = Vector3.INF
	missions._process(0.01)
	assert_signal_emitted_with_parameters(EventBus, "blip_changed", [&"goal", Vector3(50, 0, 61), Missions.GOAL_COLOR])
	EventBus.person_talked.emit(&"kevin")
	assert_null(missions.run)


func _make_missions(player_at: Vector3) -> Missions:
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	var people := FakePeople.new()
	root.add_child(people)
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = player
	missions.homes = homes
	missions.people = people
	root.add_child(missions)
	player.global_position = player_at
	return missions


func test_lent_items_go_back_and_the_reward_stays() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	GameState.add_item(&"cookies", 2.0)
	missions.start_mission({"id": "rats_01", "title": "T", "intro": [], "outro": [],
		"reward": {"items": {"pellets": 50, "air_rifle": 1}}, "steps": [
			{"type": "collect", "item": "air_rifle", "at": [50.0, 50.0], "text": "Pak"},
			{"type": "talk", "person": "kevin", "text": "Praat", "give": {"pellets": 20}}]})
	assert_eq(GameState.count_item(&"pellets"), 0.0, "Not before the step starts")
	missions._process(0.01)
	assert_eq(missions.run.get_type(), "talk")
	assert_eq(GameState.count_item(&"pellets"), 20.0)
	assert_eq(missions.get_carried(&"pellets"), 20.0)
	assert_eq(missions.get_carried(&"air_rifle"), 1.0)
	assert_eq(missions.get_carried(&"cookies"), 0.0, "The own things are free")
	GameState.take_item(&"pellets", 5.0)
	assert_eq(missions.get_carried(&"pellets"), 15.0, "Shot pellets are gone")
	var was_finished: Array[bool] = []
	var note := func(item: StringName, count: float) -> void:
		if item == &"air_rifle" and count > 0.0:
			was_finished.append(GameState.is_finished(&"rats_01"))
	EventBus.inventory_changed.connect(note)
	EventBus.person_talked.emit(&"kevin")
	EventBus.inventory_changed.disconnect(note)
	assert_null(missions.run)
	assert_eq(GameState.count_item(&"pellets"), 50.0, "The rest went back, the reward is a full tin")
	assert_eq(GameState.count_item(&"air_rifle"), 1.0)
	assert_eq(GameState.count_item(&"cookies"), 2.0)
	assert_eq(was_finished, [true] as Array[bool], "The mission is finished before its reward arrives")


func test_lent_items_go_back_when_the_mission_is_cancelled() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	GameState.add_item(&"pellets", 7.0)
	missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "talk", "person": "kevin", "text": "Praat", "give": {"pellets": 20, "air_rifle": 1}}]})
	assert_eq(GameState.count_item(&"pellets"), 27.0)
	missions.call("_fail", "MISSION_CANCELLED")
	assert_eq(GameState.count_item(&"pellets"), 7.0)
	assert_eq(GameState.count_item(&"air_rifle"), 0.0)


func test_event_step_can_keep_a_tally() -> void:
	var run := _make([{"type": "event", "event": "fish_caught", "match": {"fish": "carp"}, "count": 2, "tally": "kilos"}])
	run.report_event(&"fish_caught", {"fish": "pike", "kilos": 9.0})
	run.report_event(&"fish_caught", {"fish": "carp", "kilos": 2.5})
	run.report_event(&"fish_caught", {"fish": "carp", "kilos": 4.0})
	assert_signal_emitted(run, "finished")
	assert_almost_eq(run.tallies["kilos"], 6.5, 0.001)


func test_gift_is_kept_and_never_doubles() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	GameState.add_item(&"corn", 4.0)
	var mission := {"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "talk", "person": "kevin", "text": "Praat", "gift": {"fishing_rod": 1, "corn": 10}}]}
	for time in 2:
		missions.start_mission(mission)
		assert_eq(GameState.count_item(&"fishing_rod"), 1.0)
		assert_eq(GameState.count_item(&"corn"), 10.0)
		missions.call("_fail", "MISSION_CANCELLED")
	assert_eq(GameState.count_item(&"fishing_rod"), 1.0, "A gift stays after the mission")
	assert_eq(GameState.count_item(&"corn"), 10.0)


func test_talk_step_takes_what_it_asks_for() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "talk", "person": "kevin", "text": "Geef", "take": {"carp": 2}}]})
	GameState.add_item(&"carp", 1.0)
	watch_signals(EventBus)
	EventBus.person_talked.emit(&"kevin")
	assert_not_null(missions.run, "One carp is not enough")
	assert_eq(GameState.count_item(&"carp"), 1.0)
	assert_signal_emitted(EventBus, "message_requested")
	GameState.add_item(&"carp", 2.0)
	EventBus.person_talked.emit(&"kevin")
	assert_null(missions.run)
	assert_eq(GameState.count_item(&"carp"), 1.0)


func test_repeatable_mission_pays_per_kilo_the_second_time() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	var mission := {"id": "t", "chain": "x", "order": 1, "title": "T", "intro": [], "outro": [], "repeat": true,
		"start": {"person": "kevin"}, "first_reward": {"euros": 60, "flags": ["fishing"]},
		"reward": {"euros": 15, "euros_per": {"kilos": 6.0}},
		"steps": [{"type": "event", "event": "fish_caught", "text": "Vang"}],
		"again": {"steps": [{"type": "event", "event": "fish_caught", "count": 2, "tally": "kilos", "text": "Vang"}]}}
	missions.book = MissionBook.new()
	missions.book.add([mission])
	EventBus.person_talked.emit(&"kevin")
	EventBus.game_event.emit(&"fish_caught", {"fish": "carp", "kilos": 3.0})
	assert_null(missions.run)
	assert_almost_eq(GameState.get_euros(), GameState.START_EUROS + 60.0, 0.001)
	assert_true(GameState.has_flag(&"fishing") and GameState.is_finished(&"t"))
	EventBus.person_talked.emit(&"kevin")
	assert_null(missions.run, "Not twice on one day")
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	EventBus.person_talked.emit(&"kevin")
	assert_not_null(missions.run)
	assert_eq(missions.run.get_target(), 2.0, "The version for the second time")
	EventBus.game_event.emit(&"fish_caught", {"fish": "carp", "kilos": 3.0})
	EventBus.game_event.emit(&"fish_caught", {"fish": "carp", "kilos": 2.5})
	assert_null(missions.run)
	assert_almost_eq(GameState.get_euros(), GameState.START_EUROS + 60.0 + 15.0 + 33.0, 0.001)
	EventBus.person_talked.emit(&"kevin")
	assert_null(missions.run)


func test_event_step_can_point_at_a_place() -> void:
	var missions := _make_missions(Vector3(0, 0, 0))
	missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "event", "event": "fish_caught", "at": [50.0, 60.0], "text": "Vang"}]})
	assert_eq(missions.call("_get_goal_at"), Vector3(50, 0, 60))


func test_any_kind_of_vehicle_can_be_asked_for() -> void:
	var missions := _make_missions(Vector3(50, 0, 50))
	var scooter: RaycastVehicle = autofree(RaycastVehicle.new())
	scooter.data = VehicleData.new()
	scooter.data.type_id = &"scooter"
	assert_false(missions.call("_has_vehicle", {"vehicle": "scooter"}), "On foot")
	missions.player.vehicle = scooter
	assert_true(missions.call("_has_vehicle", {"vehicle": "scooter"}))
	assert_false(missions.call("_has_vehicle", {"vehicle": "car"}))
	assert_false(missions.call("_has_vehicle", {"vehicle": "foot"}))
	assert_true(missions.call("_has_vehicle", {}))
	missions.player.vehicle = null
	var mission := _make_own_mission()
	mission["steps"] = [{"type": "goto", "at": "centrum", "text": "Rij", "vehicle": "scooter"}]
	assert_eq(MissionBook.find_mistakes(mission).size(), 0)
	mission["steps"][0]["vehicle"] = "vliegtuig"
	assert_gt(MissionBook.find_mistakes(mission).size(), 0)


func test_mistakes_in_lent_items_are_found() -> void:
	var mission := _make_own_mission()
	mission.erase("own")
	for goods: Variant in [{}, {"pellets": 0}, {"pellets": "veel"}, ["pellets"]]:
		mission["steps"] = [{"type": "goto", "at": "centrum", "text": "Ga", "give": goods}]
		assert_gt(MissionBook.find_mistakes(mission).size(), 0, str(goods))
	mission["steps"] = [{"type": "goto", "at": "centrum", "text": "Ga", "give": {"pellets": 50}}]
	assert_eq(MissionBook.find_mistakes(mission).size(), 0)


# Own version of a mission, for the hero who would otherwise give it to himself

func _make_own_mission() -> Dictionary:
	var line := {"who": "roy", "text": "Dag Boone, ik ben Roy."}
	return {"id": "t", "chain": "x", "order": 1, "title": "T", "summary": "Roy roept.", "reward": {}, "start": {"person": "roy"},
		"intro": [line], "outro": [], "steps": [{"type": "talk", "person": "roy", "text": "Praat met Roy"}],
		"own": {"start": {"at": "centrum"}, "intro": [{"who": "boone", "text": "Ik ben Roy."}, line],
			"steps": [{"type": "talk", "person": "michelle", "text": "Roy praat met Michelle"}]}}


func test_own_version_is_only_for_the_giver() -> void:
	for hero: StringName in [&"boone", &"rick", &"roy"]:
		var book := MissionBook.new()
		book.add([_make_own_mission()])
		book.use_own_versions(hero)
		var mission := book.get_available()[0]
		assert_eq(MissionBook.is_own(mission), hero == &"roy")
		assert_eq(mission["start"], {"at": "centrum"} if hero == &"roy" else {"person": "roy"})
		assert_eq(mission["steps"][0]["person"], "michelle" if hero == &"roy" else "roy")
		assert_eq(mission["summary"], "Roy roept.", "What is not replaced stays")


func test_mistakes_in_an_own_version_are_found() -> void:
	assert_eq(MissionBook.find_mistakes(_make_own_mission()).size(), 0)
	var changes: Array[Dictionary] = [{"title": "Nee"}, {"start": {"person": "roy"}}, {"intro": [{"who": "roy"}]},
		{"steps": [{"type": "talk", "person": "roy", "text": "Praat"}]}, {"steps": [{"type": "dans", "text": "Dans"}]}]
	for change in changes:
		var mission := _make_own_mission()
		mission["own"].merge(change, true)
		assert_gt(MissionBook.find_mistakes(mission).size(), 0, str(change))
	var without_giver := _make_own_mission()
	without_giver["start"] = {"at": "centrum"}
	assert_gt(MissionBook.find_mistakes(without_giver).size(), 0)


func test_mistakes_in_targets_are_found() -> void:
	var step := {"type": "event", "event": "rat_shot", "text": "Schiet",
		"spawn": {"kind": "rat", "at": "centrum", "points": [[1.0, 2.0]]}}
	var mission := _make_own_mission()
	mission.erase("own")
	mission["steps"] = [step]
	assert_eq(MissionBook.find_mistakes(mission).size(), 0)
	for change: Dictionary in [{"kind": "cow"}, {"points": []}, {"points": ["nergens"]}, {"at": "nergens"}]:
		var broken: Dictionary = step.duplicate(true)
		broken["spawn"].merge(change, true)
		mission["steps"] = [broken]
		assert_gt(MissionBook.find_mistakes(mission).size(), 0, str(change))


## Starts the mission as this hero and returns everything that is said.
func _play_intro(hero: StringName, mission: Dictionary) -> Array[String]:
	GameState.hero = hero
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	var people: PeopleManager = load("res://people/people_manager.tscn").instantiate()
	people.player = player
	root.add_child(people)
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = player
	missions.homes = homes
	missions.people = people
	root.add_child(missions)
	missions.book = MissionBook.new()
	missions.book.add([mission])
	missions.book.use_own_versions(hero)
	var said: Array[String] = []
	missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void: said.append(who + ": " + text))
	missions.start_mission(missions.book.by_id[&"t"])
	while missions.is_talking():
		missions.hud.dialogue.call("_next")
	said.append(str(missions.call("_get_goal_text")))
	return said


func test_names_in_both_versions() -> void:
	var roy: String = PeopleManager.load_people()[&"roy"].get("nickname", "")
	# The default hero is Jorrit, so the token Boone shows as his nickname.
	var hero: String = PeopleManager.load_people()[&"jorrit"].get("nickname", "")
	assert_eq(_play_intro(&"boone", _make_own_mission()), [roy + ": Dag " + hero + ", ik ben Roy.", "Praat met Roy"] as Array[String])
	assert_eq(_play_intro(&"roy", _make_own_mission()),
			[roy + ": Ik ben Roy.", roy + ": Dag Boone, ik ben Roy.", "Roy praat met Michelle"] as Array[String],
			"Roy stays Roy in his own version")


func test_shooting_steps_point_to_the_place_of_the_player() -> void:
	var missions := Missions.new()
	autofree(missions)
	assert_eq(missions.get_spawn(), {})
	var spawn := {"kind": "can", "at": [10.0, 20.0], "points": [[10.0, 28.0]]}
	missions.run = _make([{"type": "event", "event": "rat_shot", "spawn": spawn}])
	assert_eq(missions.get_spawn(), spawn)
	assert_eq(missions.call("_get_goal_at"), Vector3(10, 0, 20))
