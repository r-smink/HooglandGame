extends GutTest
## The part of Jorben: the missed-visit rule (also after loading), the trailer flag, the drinking in the bar and the
## drive home.

const STORY: Array[String] = ["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "story_03",
	"story_04", "story_05", "story_06", "story_07", "story_08", "story_letter", "story_09", "story_yusuf", "story_10",
	"story_11"]
const JORBEN: StringName = &"jorben"


class FakePeople:
	extends PeopleManager


	func get_person_position(id: StringName) -> Vector3:
		var place: Variant = get_place(id)
		return WorldPoints.resolve(place).origin if place != null else Vector3(50, 0, 50)


	func get_chatter(_id: StringName) -> String:
		return "Dag."


var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _player: Player = null
var _visits: JorbenVisits = null
var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	_build()
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	Drunk.set_glasses(0.0)


func after_all() -> void:
	GameState.reset()


## The scene as after starting or loading a game: the missions, then the part.
func _build() -> void:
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
	_player.global_position = Vector3(5000, 0, 5000)
	var parts := GameParts.new()
	parts.player = _player
	parts.people = _people
	parts.missions = _missions
	_visits = JorbenVisits.new()
	_visits.setup(parts)
	_root.add_child(_visits)
	parts.free()


## Saving and loading: the state goes through JSON and the whole scene is built again.
func _reload() -> void:
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_root.free()
	GameState.reset()
	GameState.from_dictionary(saved as Dictionary)
	_build()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _finish_story_until(last: String) -> void:
	for id in STORY:
		GameState.finished_missions[StringName(id)] = true
		if id == last:
			break
	_visits.refresh()


func _finish(id: String) -> void:
	GameState.finished_missions[StringName(id)] = true
	EventBus.mission_finished.emit(StringName(id))


func _available() -> Array:
	return _missions.book.get_available().map(func(mission: Dictionary) -> String: return mission["id"])


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func _messages_about(tag: String) -> int:
	return PhoneState.get_thread(JORBEN).filter(func(message: Dictionary) -> bool:
		return str(message.get("tag", "")) == tag).size()


# --- The missed-visit rule ------------------------------------------------------------------

func test_a_visit_is_open_until_the_next_story_mission() -> void:
	_finish_story_until("rats_01")
	assert_true(_available().has("jorben_01"))
	assert_eq(JorbenVisits.get_open_visit().get("mission"), "jorben_01")
	assert_false(GameState.has_flag(&"jorben_missed"))
	_finish("story_02")
	assert_true(GameState.has_flag(&"jorben_missed"), "missed for good")
	assert_true(JorbenVisits.is_missed(JorbenVisits.get_visit("jorben_01")))
	assert_false(_available().has("jorben_01"))
	assert_eq(_messages_about("jorben_missed_jorben_01"), 1, "a sad but funny message")
	assert_false(_missions.book.chains["jorben"].any(func(m: Dictionary) -> bool: return m["id"] == "jorben_01"))
	assert_true(JorbenVisits.get_open_visit().is_empty())
	_finish_story_until("story_06")
	assert_true(_available().has("jorben_02"), "the next visit comes as usual")
	_visits.refresh()
	assert_eq(_messages_about("jorben_missed_jorben_01"), 1, "the message comes once")


func test_a_done_visit_is_never_missed() -> void:
	_finish_story_until("rats_01")
	_finish("jorben_01")
	_finish("story_02")
	assert_false(GameState.has_flag(&"jorben_missed"))
	assert_eq(PhoneState.get_thread(JORBEN).filter(func(message: Dictionary) -> bool:
		return str(message["tag"]).begins_with("jorben_missed")).size(), 0)


func test_the_missed_rule_holds_after_loading() -> void:
	_finish_story_until("rats_01")
	_reload()
	assert_true(_available().has("jorben_01"), "still open after loading")
	# Played on in a save without the visit, then loaded.
	GameState.finished_missions[&"story_02"] = true
	_reload()
	assert_true(GameState.has_flag(&"jorben_missed"))
	assert_false(_available().has("jorben_01"))
	assert_eq(_messages_about("jorben_missed_jorben_01"), 1)
	_reload()
	assert_eq(_messages_about("jorben_missed_jorben_01"), 1, "no new message after loading again")
	assert_false(_missions.book.chains["jorben"].any(func(m: Dictionary) -> bool: return m["id"] == "jorben_01"),
			"gone from the chain in the new scene too")


func test_an_old_save_far_in_the_story_gets_one_message() -> void:
	for id in STORY:
		GameState.finished_missions[StringName(id)] = true
		if id == "story_09":
			break
	_reload()
	await wait_process_frames(3)
	assert_true(GameState.has_flag(&"jorben_missed"))
	assert_eq(PhoneState.get_thread(JORBEN).filter(func(message: Dictionary) -> bool:
		return str(message["tag"]).begins_with("jorben_missed")).size(), 1)
	assert_eq(PhoneState.get_thread(JORBEN).filter(func(message: Dictionary) -> bool:
		return str(message["tag"]) == "mission_jorben_01").size(), 0, "no invite for a visit that is gone")
	assert_true(_available().has("jorben_03"), "the third visit is open")


# --- The trailer ----------------------------------------------------------------------------

func test_trailer_only_with_all_four_visits() -> void:
	_finish_story_until("rats_01")
	_finish("jorben_01")
	_finish_story_until("story_06")
	_finish("jorben_02")
	_finish_story_until("story_09")
	_finish("jorben_03")
	_finish_story_until("story_10")
	assert_false(GameState.has_flag(&"jorben_trailer"), "three is not enough")
	_finish("jorben_04")
	assert_true(GameState.has_flag(&"jorben_trailer"))
	assert_false(GameState.has_flag(&"jorben_missed"))
	assert_eq(_messages_about("jorben_trailer"), 1, "he leaves his trailer at the home of the hero")
	_finish_story_until("story_11")
	assert_true(GameState.has_flag(&"jorben_trailer"))


func test_no_trailer_after_a_missed_visit() -> void:
	_finish_story_until("story_02")
	_finish_story_until("story_06")
	_finish("jorben_02")
	_finish_story_until("story_09")
	_finish("jorben_03")
	_finish_story_until("story_10")
	_finish("jorben_04")
	assert_true(GameState.has_flag(&"jorben_missed"))
	assert_false(GameState.has_flag(&"jorben_trailer"))
	assert_eq(_messages_about("jorben_trailer"), 0)


# --- A visit played ---------------------------------------------------------------------------

func _start_visit() -> void:
	_finish_story_until("rats_01")
	_visits.update()
	assert_eq(_people.get_place(JORBEN), "jorben_noot", "Jorben waits by his car")
	_missions.start_mission(_missions.book.by_id[&"jorben_01"])
	_skip_talk()
	EventBus.game_event.emit(&"home_entered", {"home": "noot"})
	_skip_talk()
	_visits.update()
	assert_true(JorbenVisits.is_relay_step(_missions.run.get_step(), "drink_game"))


func _drink(alcohol: float, shop: String) -> void:
	EventBus.game_event.emit(&"drank", {"item": "beer", "alcohol": alcohol, "shop": shop})


func test_only_glasses_with_alcohol_in_the_bar_count() -> void:
	_start_visit()
	_drink(0.0, "noot")
	_drink(1.0, "faam")
	assert_eq(_missions.run.progress, 0.0, "water and another bar do not count")
	_drink(1.0, "noot")
	_drink(1.6, "noot")
	assert_eq(_missions.run.progress, 2.0)
	_drink(1.0, "noot")
	_skip_talk()
	assert_eq(str(_missions.run.get_step()["type"]), "talk", "three glasses, then the talk about Brabant")


func test_who_is_cut_off_still_finishes_the_drinking() -> void:
	_start_visit()
	_drink(1.0, "noot")
	Drunk.set_glasses(Drunk.DATA.refuse_from + 0.1)
	_visits.update()
	_skip_talk()
	assert_eq(str(_missions.run.get_step()["type"]), "talk", "Jorben drinks the rest")
	assert_lt(Drunk.DATA.refuse_from, Drunk.DATA.pass_out_from, "cut off before passing out")


func test_jorben_pays_the_rounds_for_a_broke_hero() -> void:
	GameState.pay(GameState.get_euros())
	_start_visit()
	assert_gte(GameState.get_euros(), float(JorbenVisits.get_data()["treat_euros"]))


func test_jorben_sits_in_the_bar_only_when_the_hero_is_inside() -> void:
	_start_visit()
	assert_eq(_people.get_place(JORBEN), "jorben_noot", "the hero is still outside")
	_player.global_position = Vector3(0, 300, 0)
	_visits.update()
	assert_eq(_people.get_place(JORBEN), "home_noot_table")


func test_the_whole_visit_and_the_drive_home() -> void:
	_start_visit()
	_player.global_position = Vector3(0, 300, 0)
	_visits.update()
	assert_eq(_people.get_place(JORBEN), "home_noot_table", "at the table with the hero")
	for _glass in 3:
		_drink(1.0, "noot")
	_skip_talk()
	EventBus.person_talked.emit(JORBEN)
	_skip_talk()
	assert_eq(str(_missions.run.get_type()), "goto")
	_visits.update()
	assert_eq(_people.get_place(JORBEN), "home_noot_table", "he walks out with the hero")
	_player.global_position = WorldPoints.resolve("jorben_noot").origin
	_visits.update()
	assert_eq(_people.get_place(JORBEN), "jorben_noot")
	await wait_physics_frames(3)
	_skip_talk()
	assert_eq(str(_missions.run.get_type()), "talk")
	EventBus.person_talked.emit(JORBEN)
	_skip_talk()
	_visits.update()
	assert_true(JorbenVisits.is_relay_step(_missions.run.get_step(), "drive_game"))
	var car := _visits.get_car()
	assert_not_null(car, "his car")
	assert_true(car.is_driving(), "he gets in and drives")
	assert_null(_people.get_place(JORBEN), "Jorben sits in the car")
	var start := car.global_position
	car.advance(4.0)
	assert_gt(car.global_position.distance_to(start), 0.5, "the car moves")
	assert_true(_missions.run != null and _missions.run.mission["id"] == "jorben_01", "the mission waits for the drive")
	for _second in 60:
		if not is_instance_valid(car) or car.is_gone():
			break
		car.advance(1.0)
	_skip_talk()
	assert_true(GameState.is_finished(&"jorben_01"), "visit done after he is gone")
	assert_null(_visits.get_car(), "the car is gone")
	assert_true(JorbenVisits.get_open_visit().is_empty())
	assert_null(_people.get_place(JORBEN), "Jorben is back in Brabant")
	assert_eq(_events.filter(func(entry: Dictionary) -> bool:
		return entry["event"] == &"minigame_won" and entry["data"]["game"] == "jorben_drive").size(), 1)


func test_a_failed_visit_can_be_played_again() -> void:
	_start_visit()
	_missions.fail("MISSION_CANCELLED")
	_visits.update()
	assert_true(_available().has("jorben_01"))
	assert_eq(_people.get_place(JORBEN), "jorben_noot", "he waits by his car again")
