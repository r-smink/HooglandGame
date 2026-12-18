extends GutTest
## The mission "Blauw hartje" (jorrit_night_01): its data, the evening hours, the garden scene with the children
## inside, the triphole game and the LSD-zegel in the safe.

const MISSION: StringName = &"jorrit_night_01"
const HANNA: StringName = &"hanna"
const HUGO: StringName = &"hugo"
const JORRIT: StringName = &"jorrit"


class FakePeople:
	extends PeopleManager

	func get_person_position(_id: StringName) -> Vector3:
		return Vector3(50, 0, 50)


var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _evening: JorritEvening = null
var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	EventBus.game_event.connect(_on_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_event)
	GameState.reset()


func _on_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _get_mission() -> Dictionary:
	return MissionBook.load_all().by_id[MISSION]


## A world with the real mission system, fake people and the part of the evening.
func _build_world(hero: StringName, hour: float) -> void:
	GameState.hero = hero
	GameState.finished_missions[&"story_06"] = true
	DayNight.set_hour(hour)
	_root = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	_root.add_child(homes)
	_people = FakePeople.new()
	_root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = player
	_missions.homes = homes
	_missions.people = _people
	_root.add_child(_missions)
	player.global_position = WorldPoints.resolve("jorrit_garden").origin
	var parts := GameParts.new()
	parts.player = player
	parts.people = _people
	parts.missions = _missions
	_evening = JorritEvening.new()
	_evening.setup(parts)
	_root.add_child(_evening)
	parts.free()
	_evening.update()


# --- Data ---------------------------------------------------------------------------------------

func test_the_mission_follows_the_contract() -> void:
	var mission := _get_mission()
	assert_eq(MissionBook.find_mistakes(mission), PackedStringArray())
	assert_eq(str(mission["chain"]), "jorrit_night")
	assert_eq(str(mission["title"]), "Blauw hartje")
	assert_eq(mission["requires"], ["story_06"])
	assert_between(float(mission["reward"]["euros"]), 50.0, 150.0)
	var message := MissionBook.get_message(mission)
	assert_eq(str(message["from"]), "rosan")
	var lower := str(message["text"]).to_lower()
	for word: String in ["lsd", "drug", "zegel", "trip"]:
		assert_false(lower.contains(word), "Rosan never mentions drugs: " + word)
	var steps: Array = mission["steps"]
	var types: Array[String] = []
	for step: Dictionary in steps:
		types.append(str(step["type"]))
	assert_eq(types, ["goto", "talk", "work", "talk", "event"] as Array[String])
	assert_eq(str(steps[0]["at"]), "jorrit_garden")
	assert_eq(str(steps[1]["person"]), "jorrit")
	assert_eq(str(steps[2]["at"]), "jorrit_stove")
	var trip: Dictionary = steps[4]
	assert_eq(str(trip["minigame"]), "trip_hole")
	assert_eq(trip["match"], {"game": "trip_hole"})
	assert_eq(int((trip["gift"] as Dictionary).get("lsd_tab", 0)), 1)
	assert_true(Minigame.exists(&"trip_hole"))
	for point: String in ["jorrit_garden", "jorrit_stove"]:
		assert_true(WorldPoints.has_point(StringName(point)), point)
	var text := FileAccess.get_file_as_string("res://missions/data/jorrit_night.json")
	for dash: String in ["–", "—"]:
		assert_false(text.contains(dash))


func test_garden_lies_behind_the_house_of_jorrit() -> void:
	var yaw := deg_to_rad(float(HomeManager.load_homes()[&"rodel"]["yaw"]))
	var door := Transform3D(Basis(Vector3.UP, yaw), WorldPoints.resolve("door_rodel").origin)
	var garden := WorldPoints.resolve("jorrit_garden").origin
	var stove := WorldPoints.resolve("jorrit_stove").origin
	# Into the house is -z of the door, the garden lies further that way.
	var local := door.affine_inverse() * garden
	assert_lt(local.z, -10.0, "behind the house")
	assert_lt(absf(local.x), 6.0)
	assert_between(garden.distance_to(stove), 1.5, 4.0)


func test_the_hours_and_the_hero() -> void:
	for hour: float in [20.0, 21.5, 23.9, 0.5, 1.9]:
		assert_true(JorritEvening.may_offer(&"rick", hour), str(hour))
	for hour: float in [2.0, 9.0, 14.0, 19.9]:
		assert_false(JorritEvening.may_offer(&"rick", hour), str(hour))
	assert_false(JorritEvening.may_offer(JORRIT, 22.0), "Jorrit does not visit himself")


func test_the_item_has_a_name_and_goes_in_the_safe() -> void:
	assert_eq(Shop.get_item_name(&"lsd_tab"), "LSD-zegel")
	assert_eq(SafeMenu.get_item_name(&"lsd_tab"), "LSD-zegel")
	GameState.add_item(&"lsd_tab", 1.0)
	assert_eq(Safe.put_item(&"rodel", &"lsd_tab", 1.0), 1.0)
	assert_eq(GameState.count_item(&"lsd_tab"), 0.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	GameState.from_dictionary(saved)
	assert_eq(Safe.count_item(&"rodel", &"lsd_tab"), 1.0, "saved with the game")
	assert_eq(Safe.take_item(&"rodel", &"lsd_tab", 1.0), 1.0)
	assert_eq(GameState.count_item(&"lsd_tab"), 1.0)


# --- The evening --------------------------------------------------------------------------------

func test_offered_in_the_evening_with_jorrit_in_the_garden_and_the_children_inside() -> void:
	_build_world(&"rick", 21.0)
	# The mission system offers its missions at the end of the first frame.
	await get_tree().process_frame
	assert_true(_evening.is_offered())
	assert_eq(_people.get_place(JORRIT), "jorrit_garden")
	assert_eq(_people.get_place(HANNA), "home_rodel_kids_room")
	assert_eq(_people.get_place(HUGO), "home_rodel_bedroom")
	assert_true(PhoneState.has_message(MissionBook.get_message_tag(_get_mission())), "Rosan's message")
	assert_not_null(_evening.get_stove())
	assert_true(_evening.get_stove().is_burning())
	DayNight.set_hour(14.0)
	_evening.update()
	assert_false(_evening.is_offered(), "not by day")
	for id: StringName in [JORRIT, HANNA, HUGO]:
		assert_null(_people.get_place(id), "%s back at the usual place" % id)
	assert_null(_evening.get_stove())


func test_not_offered_to_jorrit_himself() -> void:
	_build_world(JORRIT, 22.0)
	assert_false(_evening.is_offered())
	assert_false(_evening.is_scene_wanted())
	assert_null(_people.get_place(HANNA))


func test_children_stay_inside_and_the_fire_goes_out_during_the_mission() -> void:
	_build_world(&"rick", 22.0)
	_missions.start_mission(_missions.book.by_id[MISSION])
	_skip_talk()
	_evening.update()
	assert_true(_evening.is_running())
	var garden := WorldPoints.resolve("jorrit_garden").origin
	for child: StringName in [HANNA, HUGO]:
		var place: Variant = _people.get_place(child)
		assert_not_null(place, "%s is in a room" % child)
		assert_true(str(place).begins_with("home_rodel_"), str(place))
		assert_ne(str(place), "jorrit_garden")
		assert_ne(str(place), "door_rodel")
		assert_false(WorldPoints.resolve(place).origin.distance_to(garden) < 8.0 and WorldPoints.resolve(place).origin.y < 50.0)
	# Past 02:00 the running mission keeps its garden.
	DayNight.set_hour(3.0)
	_evening.update()
	assert_true(_evening.is_running())
	assert_eq(_people.get_place(HANNA), "home_rodel_kids_room")
	assert_true(_evening.get_stove().is_burning())
	_missions.run.next_step()
	_missions.run.next_step()
	_skip_talk()
	assert_eq(_missions.run.get_type(), "work")
	_evening.update()
	assert_true(_evening.get_stove().is_burning(), "burns until the work is done")
	_missions.run.next_step()
	_evening.update()
	assert_false(_evening.get_stove().is_burning(), "put out")
	assert_true(_evening.get_stove().is_smoking(), "and it smokes a while")
	_missions.fail("MISSION_CANCELLED")
	_evening.update()
	assert_null(_people.get_place(HANNA))


func _skip_talk() -> void:
	var guard := 0
	while _missions.is_talking() and guard < 50:
		_missions.hud.dialogue.call("_next")
		guard += 1


# --- The triphole -------------------------------------------------------------------------------

func _new_game(params: Dictionary) -> Minigame:
	var game := Minigame.create(&"trip_hole")
	game.begin(params)
	add_child_autofree(game)
	return game


func test_enough_hits_get_you_out() -> void:
	var game := _new_game({"hits": 5, "misses": 2, "seed": 4})
	var won: Array[bool] = []
	game.finished.connect(func(result: bool) -> void: won.append(result))
	var letters: Array[int] = []
	for i in 5:
		var key: int = game.get("current")
		letters.append(key)
		assert_true(key >= KEY_A and key <= KEY_Z)
		assert_true("CIJMNOUXY".contains(OS.get_keycode_string(key)), "no key of a game action")
		assert_true(game.call("press_key", key))
	assert_eq(won, [true] as Array[bool])
	for i in letters.size() - 1:
		assert_ne(letters[i], letters[i + 1], "never the same letter twice in a row")


func test_misses_and_slow_presses_pull_you_deeper_and_lose() -> void:
	var game := _new_game({"hits": 6, "misses": 2, "seconds": 2.0, "seed": 9})
	var won: Array[bool] = []
	game.finished.connect(func(result: bool) -> void: won.append(result))
	game.call("press_key", game.get("current"))
	game.call("press_key", game.get("current"))
	assert_eq(int(game.get("progress")), 2)
	var depth: float = game.call("get_depth")
	var wrong: int = KEY_A if int(game.get("current")) != KEY_A else KEY_B
	assert_false(game.call("press_key", wrong))
	assert_eq(int(game.get("progress")), 1, "a step back")
	assert_gt(float(game.call("get_depth")), depth, "deeper")
	game.call("simulate", 2.5)
	assert_eq(int(game.get("misses")), 2, "too slow is a miss")
	assert_true(won.is_empty())
	game.call("simulate", 2.5)
	assert_eq(won, [false] as Array[bool])
	assert_false(game.call("press_key", game.get("current")), "over is over")


func test_the_same_seed_gives_the_same_letters_and_keys_arrive_as_raw_events() -> void:
	var one := _new_game({"seed": 21})
	var two := _new_game({"seed": 21})
	assert_eq(one.get("current"), two.get("current"))
	var event := InputEventKey.new()
	event.keycode = one.get("current")
	event.pressed = true
	one.call("_input", event)
	assert_eq(int(one.get("progress")), 1)
	var echo := InputEventKey.new()
	echo.keycode = one.get("current")
	echo.pressed = true
	echo.echo = true
	one.call("_input", echo)
	assert_eq(int(one.get("progress")), 1, "a held key counts once")


func test_the_host_sends_the_event_of_the_trip() -> void:
	var host: MinigameHost = add_child_autofree(MinigameHost.new())
	assert_true(host.play(&"trip_hole", {"hits": 1, "seed": 2}))
	var game: Minigame = host.get_child(0).get_child(0)
	game.call("press_key", game.get("current"))
	assert_false(host.is_playing())
	assert_eq(_events.back(), {"event": &"minigame_won", "data": {"game": "trip_hole"}})


func test_the_swirl_changes_slowly() -> void:
	var swirl: TripSwirl = add_child_autofree(TripSwirl.new())
	swirl.depth = 1.0
	swirl.shown_depth = 0.0
	swirl.advance(0.1)
	assert_lt(swirl.shown_depth, 0.1, "no jump on screen")
	assert_lte(swirl.speed, 0.25, "a slow turn, no strobe")
