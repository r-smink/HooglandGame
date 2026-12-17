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
