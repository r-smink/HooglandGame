extends GutTest
## The Dorpsfeest terrain and the two festival nights: terrain by flags, the points, the people, the escort of
## Kenn, the yellow vest, no alcohol on duty and the last night that always finishes.

const DUTY: StringName = &"story_fest1"
const PARTY: StringName = &"story_fest2"
const POINTS: Array[StringName] = [&"fest_field", &"fest_gate", &"fest_exit", &"fest_tent", &"fest_bar", &"fest_stage",
		&"fest_tables", &"fest_back_fence"]


class FakePeople:
	extends PeopleManager

	var placed: Dictionary[StringName, Variant] = {}

	func set_place(id: StringName, point: Variant) -> void:
		placed[id] = point
		super.set_place(id, point)

	func clear_place(id: StringName) -> void:
		placed.erase(id)
		super.clear_place(id)

	func get_person_position(id: StringName) -> Vector3:
		if placed.has(id):
			return WorldPoints.resolve(placed[id]).origin
		return Vector3(50, 0, 50)

	func get_chatter(_id: StringName) -> String:
		return "Dag."


var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _player: Player = null
var _festival: Festival = null
var _events: Array[Dictionary] = []
var _failed: Array[String] = []
var _finished: Array[StringName] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	_failed.clear()
	_finished.clear()
	_root = add_child_autofree(Node3D.new())
	_player = load("res://player/player.tscn").instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(_player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = _player
	_root.add_child(homes)
	_people = FakePeople.new()
	_root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = _player
	_missions.homes = homes
	_missions.people = _people
	_root.add_child(_missions)
	_player.global_position = Vector3(50, 0, 50)
	var parts := GameParts.new()
	parts.player = _player
	parts.people = _people
	parts.missions = _missions
	_festival = Festival.new()
	_festival.setup(parts)
	_root.add_child(_festival)
	parts.free()
	EventBus.game_event.connect(_on_game_event)
	EventBus.mission_failed.connect(_on_failed)
	EventBus.mission_finished.connect(_on_finished)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.mission_failed.disconnect(_on_failed)
	EventBus.mission_finished.disconnect(_on_finished)


func after_all() -> void:
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _on_failed(_mission: StringName, reason: String) -> void:
	_failed.append(reason)


func _on_finished(mission: StringName) -> void:
	_finished.append(mission)


func _make_mission(id: StringName, steps: Array, reward: Dictionary = {"euros": 100}) -> Dictionary:
	return {"id": String(id), "chain": "story", "order": 99, "title": "Feest", "summary": "Feest.",
		"start": {"person": "robert"}, "reward": reward, "intro": [], "outro": [], "steps": steps}


func _wait_step(text: String = "Wacht") -> Dictionary:
	return {"type": "event", "event": "nothing_happens", "text": text}


func _go_to_field() -> void:
	_player.global_position = FestivalGrounds.get_place().origin


# --- Terrain ---------------------------------------------------------------------------------

func test_points_exist_and_match_the_layout() -> void:
	for point in POINTS:
		assert_true(WorldPoints.has_point(point), "Point %s" % point)
		var at := WorldPoints.resolve(point).origin
		var wanted := FestivalGrounds.to_world(FestivalGrounds.SPOTS[point])
		assert_almost_eq(Vector2(at.x, at.z), Vector2(wanted.x, wanted.z), Vector2(0.05, 0.05), "Layout of %s" % point)
	var field := WorldPoints.resolve(&"fest_field").origin
	assert_lt(Vector2(field.x - 658, field.z - 490).length(), 20.0, "Near the field by Park Schothorst-Noord")


func test_nothing_before_the_storm() -> void:
	_go_to_field()
	_festival.update()
	assert_eq(FestivalGrounds.get_state_for_flags(), FestivalGrounds.State.NONE)
	assert_null(_festival.grounds)


func test_storm_gives_a_blown_down_tent() -> void:
	GameState.set_flag(&"fest_storm")
	_go_to_field()
	_festival.update()
	assert_not_null(_festival.grounds)
	assert_eq(_festival.grounds.state, FestivalGrounds.State.STORM)
	assert_null(_festival.grounds.get_tap(), "No bar in the storm")
	assert_gt(_festival.grounds.get_collider_count(), 3)


func test_built_gives_the_whole_festival_and_replaces_the_storm() -> void:
	GameState.set_flag(&"fest_storm")
	_go_to_field()
	_festival.update()
	var storm := _festival.grounds
	GameState.set_flag(&"fest_built")
	_festival.update()
	assert_ne(_festival.grounds, storm)
	assert_eq(_festival.grounds.state, FestivalGrounds.State.BUILT)
	assert_not_null(_festival.grounds.get_tap(), "The bar")
	# Tents, tables, fences, gates, trucks and containers all have colliders.
	assert_gt(_festival.grounds.get_collider_count(), 40)


func test_terrain_only_near_the_player() -> void:
	GameState.set_flag(&"fest_built")
	_festival.update()
	assert_null(_festival.grounds, "Far away")
	_go_to_field()
	_festival.update()
	assert_not_null(_festival.grounds)
	_player.global_position = FestivalGrounds.get_place().origin + Vector3(400, 0, 0)
	_festival.update()
	assert_null(_festival.grounds, "Removed again")


func test_the_bar_serves_a_beer() -> void:
	GameState.set_flag(&"fest_built")
	_go_to_field()
	_festival.update()
	var euros := GameState.get_euros()
	assert_true(_festival.buy_beer())
	assert_lt(GameState.get_euros(), euros)
	assert_eq(_events.back()["event"], &"drank")


# --- The nights ------------------------------------------------------------------------------

func test_night_one_sets_the_evening_vest_and_people() -> void:
	DayNight.set_hour(11.0)
	GameState.set_flag(&"fest_built")
	_go_to_field()
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	assert_almost_eq(DayNight.get_hour(), Festival.get_number("night_hour"), 0.01)
	assert_true(FestivalVest.is_worn(_player), "Yellow vest")
	var gate: Array = _people.placed[&"robert"]
	assert_almost_eq(Vector2(gate[0], gate[1]).distance_to(Vector2(646, 459)), 0.0, 6.0, "Robert at the gate")
	assert_eq(_festival.get_dancer(), &"kenn")
	var table := FestivalGrounds.to_world(FestivalGrounds.KENN_TABLE)
	var spot: Array = _people.placed[&"kenn"]
	assert_almost_eq(Vector2(spot[0], spot[1]), Vector2(table.x, table.z), Vector2(0.01, 0.01), "Kenn on the table")
	assert_true(_festival.is_dancing())
	for id: StringName in [&"jurn", &"alesha", &"henk", &"st_teun", &"st_bep", &"yusuf", &"st_diederik", &"ali"]:
		assert_true(_people.placed.has(id), "%s is there" % id)
	_festival.update()
	assert_gt(_festival.get_crowd_size(), 0, "Festival-goers")


func test_evening_hour_stays_when_it_is_already_night() -> void:
	DayNight.set_hour(23.5)
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	assert_almost_eq(DayNight.get_hour(), 23.5, 0.01)


func test_alcohol_on_duty_fails_night_one() -> void:
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	EventBus.game_event.emit(&"drank", {"item": "beer", "alcohol": 1.0, "shop": "noot"})
	assert_null(_missions.run)
	assert_eq(_failed, ["FEST_DRANK_ON_DUTY"] as Array[String])
	assert_false(FestivalVest.is_worn(_player), "Vest off after the night")


func test_water_on_duty_is_fine() -> void:
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	EventBus.game_event.emit(&"drank", {"item": "water", "alcohol": 0.0, "shop": "noot"})
	assert_not_null(_missions.run)


func test_drinking_on_night_two_is_fine() -> void:
	_missions.start_mission(_make_mission(PARTY, [_wait_step()]))
	EventBus.game_event.emit(&"drank", {"item": "beer", "alcohol": 1.0, "shop": "noot"})
	assert_not_null(_missions.run)
	assert_false(FestivalVest.is_worn(_player), "Night 2 is without vest")


func test_people_go_home_when_the_night_is_over() -> void:
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	assert_true(_people.placed.has(&"robert"))
	_missions.fail("MISSION_CANCELLED")
	_player.global_position = Vector3(5000, 0, 5000)
	_festival.update()
	assert_false(_people.placed.has(&"robert"), "Back to the usual place")


func test_night_two_has_all_friends_but_the_hero() -> void:
	GameState.hero = &"rick"
	_missions.start_mission(_make_mission(PARTY, [_wait_step()]))
	for id: StringName in [&"jorrit", &"wouter", &"jurn", &"colin", &"roy", &"mitch", &"henk", &"yusuf", &"st_diederik"]:
		assert_true(_people.placed.has(id), "%s is there" % id)
	assert_false(_people.placed.has(&"rick"), "The hero is not placed")
	assert_eq(_festival.get_dancer(), &"kenn")


func test_stand_ins_when_kenn_is_the_hero() -> void:
	GameState.hero = &"kenn"
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	assert_false(_people.placed.has(&"kenn"))
	assert_eq(_festival.get_dancer(), &"mitch", "Mitch dances in his place")
	assert_true(_people.placed.has(&"lusanne"), "Lusanne takes him home")
	var table := FestivalGrounds.to_world(FestivalGrounds.KENN_TABLE)
	var spot: Array = _people.placed[&"mitch"]
	assert_almost_eq(Vector2(spot[0], spot[1]), Vector2(table.x, table.z), Vector2(0.01, 0.01))


func test_stand_in_guard_when_jurn_is_the_hero() -> void:
	GameState.hero = &"jurn"
	var plan := Festival.get_plan(DUTY)
	assert_false(plan.has(&"jurn"))
	assert_eq(plan.get(&"colin"), "follow")


func test_kenn_follows_to_the_exit_and_the_event_is_sent() -> void:
	GameState.set_flag(&"fest_built")
	var step := {"type": "event", "event": "kenn_escorted", "escort": "kenn", "at": "fest_exit", "radius": 4,
		"text": "Breng Kenn naar de uitgang"}
	_player.global_position = WorldPoints.resolve(&"fest_tables").origin
	_missions.start_mission(_make_mission(DUTY, [step, _wait_step("Praat met Robert")]))
	var exit := WorldPoints.resolve(&"fest_exit").origin
	var delta := 0.1
	for tick in 2400:
		_festival.update_mission(delta)
		if _festival.is_escort_done():
			break
		var escort := _festival.get_escort()
		if escort == null:
			continue
		# A player who walks to the exit and fetches Kenn when he wanders off.
		var kenn := escort.position
		var goal := exit if _player.global_position.distance_to(kenn) < 5.0 else kenn
		var flat := Vector3(goal.x, 0, goal.z)
		if _player.global_position.distance_to(flat) > 0.6:
			_player.global_position = _player.global_position.move_toward(flat, 2.0 * delta)
	assert_true(_festival.is_escort_done(), "Kenn reached the exit")
	var sent := _events.filter(func(entry: Dictionary) -> bool: return entry["event"] == Festival.ESCORTED_EVENT)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0]["data"], {"person": "kenn"})
	assert_eq(_missions.run.step_index, 1, "The step is done")
	assert_false(_festival.is_dancing(), "Kenn is off the table")
	var taxi: Array = _people.placed[&"kenn"]
	assert_lt(Vector2(taxi[0], taxi[1]).distance_to(Vector2(exit.x, exit.z)), 8.0, "At the cargo bike")


func test_kenn_drifts_back_when_the_hero_walks_away() -> void:
	var numbers := Festival.get_section("escort").duplicate()
	numbers["drift_chance"] = 1000.0
	var escort := FestivalEscort.new(Vector3.ZERO, numbers)
	escort.home = Vector3(-10, 0, 0)
	escort.goal = Vector3(30, 0, 0)
	var drifts: Array[int] = [0]
	escort.drifted.connect(func() -> void: drifts[0] += 1)
	escort.update(0.1, Vector3(8, 0, 0))
	assert_true(escort.is_drifting)
	escort.update(0.5, Vector3(8, 0, 0))
	assert_lt(escort.position.x, 0.0, "Back towards the tables")
	assert_eq(drifts[0], 1)
	# The hero comes close: he goes along again.
	escort.update(0.1, escort.position + Vector3(0.5, 0, 0))
	assert_false(escort.is_drifting)


func test_a_follower_keeps_its_distance() -> void:
	var guard := FestivalEscort.new(Vector3.ZERO, Festival.get_section("follow"))
	for tick in 100:
		guard.update(0.1, Vector3(10, 0, 0))
	var distance := Vector2(guard.position.x - 10, guard.position.z).length()
	assert_between(distance, 1.0, Festival.get_section("follow")["follow_distance"] + 0.5)
	assert_false(guard.is_drifting, "Willem never drifts")


func test_passing_out_still_finishes_the_last_night() -> void:
	_missions.start_mission(_make_mission(PARTY, [_wait_step()], {"euros": 200, "flags": ["west_saved"]}))
	_player.passed_out.emit()
	assert_null(_missions.run)
	assert_true(GameState.is_finished(PARTY), "Finished anyway")
	assert_true(GameState.has_flag(&"west_saved"))
	assert_eq(_finished, [PARTY] as Array[StringName])
	assert_not_null(_festival.credits, "Credits roll")
	assert_eq(_festival.credits.get_line_count(), (Festival.get_section("credits")["lines"] as Array).size() + 1,
			"With a line from Henk")


func test_credits_after_the_last_night_at_sunrise() -> void:
	DayNight.set_hour(23.0)
	_missions.start_mission(_make_mission(PARTY, [_wait_step()]))
	_missions.run.advance()
	assert_true(GameState.is_finished(PARTY))
	assert_not_null(_festival.credits)
	assert_almost_eq(DayNight.get_hour(), float(Festival.get_section("credits")["sunrise_hour"]), 0.01)
	_festival.credits.close()
	assert_true(_festival.credits == null or _festival.credits.is_closed())


func test_night_one_finishing_shows_no_credits() -> void:
	_missions.start_mission(_make_mission(DUTY, [_wait_step()]))
	_missions.run.advance()
	assert_true(GameState.is_finished(DUTY))
	assert_null(_festival.credits)


func test_vest_fits_on_a_hero_body() -> void:
	assert_true(FestivalVest.put_on(_player))
	assert_true(FestivalVest.put_on(_player), "Twice is still one vest")
	assert_true(FestivalVest.is_worn(_player))
	FestivalVest.take_off(_player)
	assert_false(FestivalVest.is_worn(_player))


func test_henk_goes_to_the_stage_for_his_speech() -> void:
	var steps: Array = []
	for index in 9:
		steps.append(_wait_step("Stap %d" % index))
	_missions.start_mission(_make_mission(PARTY, steps))
	_festival.update_mission(0.1)
	var stage := WorldPoints.resolve(&"fest_stage").origin
	var before: Array = _people.placed[&"henk"]
	assert_gt(Vector2(before[0], before[1]).distance_to(Vector2(stage.x, stage.z)), 10.0, "With the friends first")
	for index in 8:
		_missions.run.advance()
	_festival.update_mission(0.1)
	var after: Array = _people.placed[&"henk"]
	assert_lt(Vector2(after[0], after[1]).distance_to(Vector2(stage.x, stage.z)), 3.0, "At the stage for the speech")
