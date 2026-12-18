extends GutTest
## Kenn asks the hero over to smoke salmon in his back garden, and buys fish after enough good evenings.

const KENN: StringName = &"kenn"
const ALESHA: StringName = &"alesha"
const OLD_BUYER: StringName = &"happy_garden_owner"
const CHUNK_FILE: String = "res://world/generated/chunk_%d_%d.scn"


class FakePeople:
	extends PeopleManager


	func get_person_position(_id: StringName) -> Vector3:
		return Vector3(50, 0, 50)


	func get_chatter(_id: StringName) -> String:
		return "Dag."


var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _player: Player = null
var _evenings: SalmonEvenings = null
var _events: Array[Dictionary] = []
var _saved_data: Dictionary = {}


func before_each() -> void:
	GameState.reset()
	_saved_data = SalmonEvenings.get_data().duplicate(true)
	_events.clear()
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
	_evenings = SalmonEvenings.new()
	_evenings.setup(parts)
	_evenings.random.seed = 11
	_root.add_child(_evenings)
	parts.free()
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	var data := SalmonEvenings.get_data()
	data.clear()
	data.merge(_saved_data)


func after_all() -> void:
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _count_events(event: StringName) -> int:
	return _events.filter(func(entry: Dictionary) -> bool: return entry["event"] == event).size()


func _set_time(day: int, hour: float) -> void:
	GameState.extra[DayNight.DAY_KEY] = day
	GameState.extra[DayNight.CLOCK_KEY] = hour
	_evenings.update()


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func _meet_kenn() -> void:
	GameState.finished_missions[StringName(str(SalmonEvenings.get_data()["start_after"]))] = true


## An invite today and the clock in the evening.
func _open_evening(day: int) -> void:
	_meet_kenn()
	_set_time(day, 14.0)
	if not SalmonEvenings.is_invited():
		assert_true(_evenings.invite(), "An invite on day %d" % day)
	_set_time(day, 19.0)


func _smoke(day: int, score: float, is_hot: bool = false) -> void:
	_open_evening(day)
	assert_true(SalmonEvenings.is_evening_on(), "Evening of day %d" % day)
	_evenings.finish_evening(score, is_hot)
	_skip_talk()


func _catch(fish: String, kilos: float) -> void:
	GameState.add_item(StringName(fish))
	EventBus.game_event.emit(&"fish_caught", {"fish": fish, "kilos": kilos, "water": "pond", "bait": "corn"})


## Plays the game with a steady hand: wood when the fire sinks, the flap when it runs hot, one turn in time.
func _play_well(game: SalmonGame) -> void:
	var middle := (game.get_band_low() + game.get_band_high()) * 0.5
	while not game.is_over():
		game.update(1.0 / 60.0, game.heat + game.fuel < middle, game.heat > middle + 0.07, game.get_turn_wait() <= 0.0)


func test_the_data_is_complete_and_friendly() -> void:
	var data := SalmonEvenings.get_data()
	for key: String in ["start_after", "chance", "gap_days", "chance_after", "gap_days_after", "invite_from", "invite_until",
			"evening_from", "evening_until", "good_from", "great_from", "evenings_for_fish", "beer_glasses", "health",
			"stamina", "clock_seconds", "game", "hosts"]:
		assert_true(data.has(key), key)
	assert_true(MissionBook.load_all().by_id.has(StringName(str(data["start_after"]))))
	assert_lt(float(data["invite_until"]), float(data["evening_from"]) + 0.01, "The message comes before the evening")
	assert_lt(float(data["evening_from"]), float(data["evening_until"]))
	assert_lt(float(data["good_from"]), float(data["great_from"]))
	assert_gte(float(data["gap_days"]), 2.0, "Never two days in a row")
	assert_between(float(data["game"]["seconds"]), 40.0, 60.0)
	assert_eq(float(data["beer_glasses"]), 1.0, "One glass, as in the bars")
	# Less than the hours of sleep that make the hero sober.
	assert_lt(float(data["clock_seconds"]) * 24.0 / (DayNight.SETTINGS.day_minutes * 60.0), Drunk.DATA.sleep_hours)
	for host: String in ["kenn", "alesha"]:
		var pools: Dictionary = data["hosts"][host]
		for pool: String in ["invites", "missed", "intro", "cheers", "great", "fine", "burnt", "cold"]:
			assert_gt((pools[pool] as Array).size(), 1, "%s: %s" % [host, pool])
	assert_gt((data["hosts"]["kenn"]["invites"] as Array).size(), 3, "Several different invites")
	var text := FileAccess.get_file_as_string(SalmonEvenings.FILE)
	for dash: String in ["\u2013", "\u2014"]:
		assert_false(text.contains(dash), "Only plain dashes")
	for word: String in ["dronken", "zat ", "lam ", "Boone"]:
		assert_false(text.contains(word), word)
	for key: String in ["SALMON_PROMPT_SMOKE", "SALMON_TITLE", "SALMON_HELP", "SALMON_HEAT_GOOD", "SALMON_HEAT_HOT",
			"SALMON_HEAT_COLD", "SALMON_WIND_UP", "SALMON_WIND_DOWN", "SALMON_FLAP_OPEN", "SALMON_TURN_WAIT",
			"SALMON_TURN_SOON", "SALMON_TURN_NOW", "SALMON_TURN_DONE", "SALMON_TURN_MISSED", "SALMON_RESULT_GREAT",
			"SALMON_RESULT_FINE", "SALMON_RESULT_BURNT", "SALMON_RESULT_COLD", "SALMON_EFFECT", "SALMON_COUNT",
			"SALMON_COUNT_FREE", "KENN_BUYS_FISH", "KENN_FISH_SOLD"]:
		assert_ne(tr(key), key, key)


func test_the_first_invite_comes_after_meeting_kenn() -> void:
	_set_time(1, 14.0)
	assert_eq(PhoneState.get_thread(KENN).size(), 0, "Not before the hero knows Kenn")
	_meet_kenn()
	_set_time(2, 9.0)
	assert_eq(PhoneState.get_thread(KENN).size(), 0, "Not in the morning")
	_set_time(2, 14.0)
	var thread := PhoneState.get_thread(KENN)
	assert_eq(thread.size(), 1)
	assert_eq(str(thread[0]["tag"]), "salmon_invite_2")
	assert_eq(str(thread[0]["from"]), "kenn")
	assert_false(str(thread[0]["text"]).contains("{"), "The hours are filled in")
	assert_true(str(thread[0]["text"]).contains("17"))
	assert_true(SalmonEvenings.is_invited())
	assert_false(SalmonEvenings.is_evening_on(), "The fire burns from five")
	_evenings.update()
	assert_eq(PhoneState.get_thread(KENN).size(), 1, "One message per day")
	assert_false(_evenings.invite())


func test_never_two_days_in_a_row_and_other_words_each_time() -> void:
	var data := SalmonEvenings.get_data()
	data["chance"] = 1.0
	_meet_kenn()
	_set_time(1, 14.0)
	assert_true(PhoneState.has_message("salmon_invite_1"))
	_set_time(2, 14.0)
	assert_false(PhoneState.has_message("salmon_invite_2"), "Not the day after")
	_set_time(3, 14.0)
	assert_true(PhoneState.has_message("salmon_invite_3"))
	var texts: Array = PhoneState.get_thread(KENN).filter(func(message: Dictionary) -> bool:
		return str(message["tag"]).begins_with("salmon_invite")).map(func(message: Dictionary) -> String: return message["text"])
	assert_eq(texts.size(), 2)
	assert_ne(texts[0], texts[1])
	# Without luck there is no invite, and the dice are thrown once per day.
	data["chance"] = 0.0
	_set_time(6, 14.0)
	assert_false(PhoneState.has_message("salmon_invite_6"))
	data["chance"] = 1.0
	_set_time(6, 15.0)
	assert_false(PhoneState.has_message("salmon_invite_6"))
	_set_time(7, 14.0)
	assert_true(PhoneState.has_message("salmon_invite_7"))


func test_no_invite_while_a_mission_runs() -> void:
	_meet_kenn()
	_missions.start_mission(_missions.book.by_id[&"story_01"])
	_skip_talk()
	assert_not_null(_missions.run)
	_set_time(1, 14.0)
	assert_eq(PhoneState.get_thread(KENN).size(), 0)
	_missions.fail("MISSION_CANCELLED")
	_set_time(1, 14.5)
	assert_true(PhoneState.has_message("salmon_invite_1"), "Later that afternoon")


func test_the_invite_holds_for_the_evening_and_ends_at_night() -> void:
	_meet_kenn()
	_set_time(1, 14.0)
	assert_null(_people.get_place(KENN), "Kenn is at home in the afternoon")
	_set_time(1, 17.5)
	assert_true(SalmonEvenings.is_evening_on())
	assert_eq(_people.get_place(KENN), SalmonEvenings.HOST_POINT)
	assert_true(_people.is_moved(KENN))
	var host_place := WorldPoints.resolve(SalmonEvenings.HOST_POINT).origin
	assert_lt(host_place.distance_to(SalmonGarden.get_place().origin), 3.0, "He stands in the garden")
	_set_time(1, 23.2)
	assert_false(SalmonEvenings.is_invited())
	assert_false(SalmonEvenings.is_evening_on())
	assert_null(_people.get_place(KENN), "Kenn is back at his usual place")
	assert_true(PhoneState.has_message("salmon_missed_1"), "A friendly word, no penalty")
	assert_eq(SalmonEvenings.get_evenings(), 0)
	assert_eq(GameState.get_euros(), GameState.START_EUROS)
	assert_false(_evenings.start_evening())
	_evenings.update()
	assert_eq(PhoneState.get_thread(KENN).size(), 2, "The word comes once")
	# Sleeping through the evening ends it too.
	SalmonEvenings.get_data()["chance"] = 1.0
	_set_time(3, 14.0)
	_set_time(4, 8.0)
	assert_false(SalmonEvenings.is_invited())
	assert_true(PhoneState.has_message("salmon_missed_3"))


func test_kenn_goes_back_when_a_mission_runs() -> void:
	_open_evening(1)
	assert_eq(_people.get_place(KENN), SalmonEvenings.HOST_POINT)
	_missions.start_mission(_missions.book.by_id[&"story_01"])
	_skip_talk()
	_evenings.update()
	assert_null(_people.get_place(KENN), "No other place while a mission runs")
	assert_false(_evenings.start_evening())
	_missions.fail("MISSION_CANCELLED")
	_evenings.update()
	assert_eq(_people.get_place(KENN), SalmonEvenings.HOST_POINT)


func test_good_play_scores_high_and_doing_nothing_low() -> void:
	var numbers: Dictionary = SalmonEvenings.get_data()["game"]
	var good_from := SalmonEvenings.get_number("good_from")
	for random_seed: int in [1, 2, 3, 4, 5, 6]:
		var good := SalmonGame.new(numbers, random_seed)
		_play_well(good)
		assert_gt(good.get_score(), SalmonEvenings.get_number("great_from"), "Good play, seed %d" % random_seed)
		assert_true(good.is_turned)
		assert_gt(good.logs, 3)
		var idle := SalmonGame.new(numbers, random_seed)
		while not idle.is_over():
			idle.update(1.0 / 60.0, false, false, false)
		assert_lt(idle.get_score(), 0.3, "Doing nothing, seed %d" % random_seed)
		assert_lt(idle.get_score(), good_from)
		assert_false(idle.is_mostly_hot(), "The fire died")
		# Wood on the fire all the time, and never the flap: the fish dries out.
		var eager := SalmonGame.new(numbers, random_seed)
		while not eager.is_over():
			eager.update(1.0 / 60.0, true, false, false)
		assert_lt(eager.get_score(), good_from, "Too much wood, seed %d" % random_seed)
		assert_true(eager.is_mostly_hot())
		# Good heat without the turn is fine, not great. A turn at the wrong moment counts for less.
		var forgetful := SalmonGame.new(numbers, random_seed)
		var middle := (forgetful.get_band_low() + forgetful.get_band_high()) * 0.5
		while not forgetful.is_over():
			forgetful.update(1.0 / 60.0, forgetful.heat + forgetful.fuel < middle, forgetful.heat > middle + 0.07, false)
		assert_lt(forgetful.get_score(), good.get_score() - 0.2)
		assert_gt(forgetful.get_score(), good_from)
	var early := SalmonGame.new(numbers, 3)
	early.update(0.1, false, false, true)
	assert_true(early.is_turned)
	assert_almost_eq(early.get_score(), float(numbers["turn_weight"]) * float(numbers["stray_turn_points"])
			+ float(numbers["heat_weight"]) * early.get_heat_share(), 0.001)


func test_the_hero_smokes_by_talking_to_kenn() -> void:
	_open_evening(1)
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.set_physics_process(false)
	var hour := DayNight.get_hour()
	EventBus.person_talked.emit(KENN)
	assert_true(_missions.is_talking(), "A few words first")
	assert_false(_evenings.is_smoking())
	_skip_talk()
	assert_true(_evenings.is_smoking())
	assert_eq(_evenings.hud.game, _evenings.get_game())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_DISABLED, "The hero stands at the smoker")
	var spot := SalmonGarden.get_place() * SalmonGarden.HERO
	assert_almost_eq(Vector2(_player.global_position.x, _player.global_position.z), Vector2(spot.x, spot.z), Vector2.ONE * 0.01)
	EventBus.person_talked.emit(KENN)
	assert_false(_missions.is_talking(), "No chatter during the smoking")
	# Nobody touches the fire: the time runs out and the fish is not smoked.
	var game := _evenings.get_game()
	while _evenings.is_smoking():
		_evenings._physics_process(0.5)
	assert_true(game.is_over())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(SalmonEvenings.get_evenings(), 1)
	assert_eq(SalmonEvenings.get_good_evenings(), 0, "A failed fish does not count")
	assert_eq(_count_events(&"drank"), 1, "One beer at the table")
	assert_eq(_count_events(SalmonEvenings.EVENT), 1)
	assert_eq(str(_events[-1]["data"]["rating"]), SalmonEvenings.COLD)
	assert_almost_eq(fposmod(DayNight.get_hour() - hour, 24.0), 1.0, 0.05, "An hour later")
	assert_true(_missions.is_talking(), "Kenn says what he thinks of it")
	assert_true(_evenings.hud.is_showing_result())
	_skip_talk()
	assert_false(SalmonEvenings.is_evening_on(), "Once per evening")
	assert_eq(_people.get_place(KENN), SalmonEvenings.HOST_POINT, "He stays in the garden for the rest of the evening")
	assert_false(_evenings.start_evening())
	_set_time(1, 23.5)
	assert_null(_people.get_place(KENN))
	assert_false(PhoneState.has_message("salmon_missed_1"), "He was there")


func test_a_good_evening_counts_and_feeds_the_hero() -> void:
	_player.health.hurt(60.0)
	_player.stamina.spend(60.0)
	var health := _player.health.current
	var stamina := _player.stamina.current
	_smoke(1, 0.9)
	assert_eq(SalmonEvenings.get_evenings(), 1)
	assert_eq(SalmonEvenings.get_good_evenings(), 1)
	assert_almost_eq(_player.health.current, health + SalmonEvenings.get_number("health"), 0.01)
	assert_almost_eq(_player.stamina.current, stamina + SalmonEvenings.get_number("stamina"), 0.01)
	var drank: Dictionary = _events.filter(func(entry: Dictionary) -> bool: return entry["event"] == &"drank")[0]["data"]
	assert_eq(float(drank["alcohol"]), 1.0)
	assert_eq(str(_events[-1]["data"]["rating"]), SalmonEvenings.GREAT)
	_smoke(4, 0.6)
	assert_eq(SalmonEvenings.get_good_evenings(), 2, "Fine is good enough")
	_smoke(7, 0.2, true)
	assert_eq(str(_events[-1]["data"]["rating"]), SalmonEvenings.BURNT)
	assert_eq(SalmonEvenings.get_evenings(), 3)
	assert_eq(SalmonEvenings.get_good_evenings(), 2, "A burnt one does not count")
	assert_false(GameState.has_flag(&"kenn_buys_fish"))
	# Somebody who had enough gets no glass.
	Drunk.set_glasses(Drunk.DATA.refuse_from)
	_smoke(10, 0.9)
	assert_eq(_count_events(&"drank"), 3)
	Drunk.set_glasses(0.0)


func test_after_five_good_evenings_kenn_buys_fish_at_his_prices() -> void:
	var goal := SalmonEvenings.get_goal()
	assert_eq(goal, 5)
	_catch("bream", 2.0)
	for evening in goal:
		assert_false(SalmonEvenings.buys_fish(), "Not after %d" % evening)
		assert_false(_evenings.try_talk(KENN), "Kenn does not buy yet")
		assert_eq(GameState.count_item(&"bream"), 1.0)
		_smoke(1 + evening * 3, 0.9)
	assert_true(GameState.has_flag(&"kenn_buys_fish"))
	assert_true(SalmonEvenings.buys_fish())
	assert_eq(_count_events(SalmonEvenings.EVENT_BUYS_FISH), 1)
	assert_true(PhoneState.has_message(SalmonEvenings.BUYS_FISH_TAG))
	# The usual buyer pays what he always paid.
	assert_eq(FishTrade.get_buyer(), OLD_BUYER)
	assert_eq(FishTrade.get_price(&"bream"), 2.5)
	assert_eq(FishTrade.get_price(&"pike"), 9.0)
	assert_eq(FishTrade.get_price(&"bream", OLD_BUYER), 2.5)
	assert_gt(FishTrade.get_price(&"bream", KENN), FishTrade.get_price(&"bream"), "Kenn likes bream")
	assert_gt(FishTrade.get_price(&"roach", KENN), FishTrade.get_price(&"roach"))
	assert_lt(FishTrade.get_price(&"pike", KENN), FishTrade.get_price(&"pike"), "The restaurant pays more for pike")
	assert_lt(FishTrade.get_price(&"carp", KENN), FishTrade.get_price(&"carp"))
	# The evening is over: talking to Kenn now sells the fish.
	_set_time(DayNight.get_day() + 1, 10.0)
	_catch("roach", 0.5)
	var before := GameState.get_euros()
	assert_true(_evenings.can_sell_fish())
	EventBus.person_talked.emit(KENN)
	assert_false(_missions.is_talking(), "A sale, no chatter")
	assert_eq(GameState.count_item(&"bream"), 0.0)
	assert_eq(GameState.count_item(&"roach"), 0.0)
	assert_almost_eq(GameState.get_euros(), before + 2.0 * FishTrade.get_price(&"bream", KENN)
			+ 0.5 * FishTrade.get_price(&"roach", KENN), 0.001)
	assert_false(_evenings.can_sell_fish(), "Nothing left")
	EventBus.person_talked.emit(KENN)
	assert_true(_missions.is_talking(), "Without fish he just talks")
	_skip_talk()
	_missions.fail("MISSION_CANCELLED")
	# The restaurant still buys, at its own prices.
	_catch("bream", 2.0)
	before = GameState.get_euros()
	EventBus.person_talked.emit(OLD_BUYER)
	assert_eq(GameState.count_item(&"bream"), 0.0)
	assert_almost_eq(GameState.get_euros(), before + 2.0 * 2.5, 0.001)
	# The flag comes once. The invites go on, less often.
	_smoke(DayNight.get_day() + 5, 0.9)
	assert_eq(_count_events(SalmonEvenings.EVENT_BUYS_FISH), 1)
	assert_eq(SalmonEvenings.get_good_evenings(), goal + 1)
	var data := SalmonEvenings.get_data()
	data["chance"] = 1.0
	data["chance_after"] = 1.0
	var day := DayNight.get_day()
	var gap := int(data["gap_days_after"])
	assert_gt(gap, int(data["gap_days"]))
	_set_time(day + gap - 1, 14.0)
	assert_false(SalmonEvenings.is_invited(), "Too soon")
	_set_time(day + gap, 14.0)
	assert_true(SalmonEvenings.is_invited())


func test_when_the_hero_is_kenn_alesha_asks_him_into_their_own_garden() -> void:
	GameState.hero = KENN
	assert_eq(SalmonEvenings.get_host(), ALESHA)
	_meet_kenn()
	_set_time(1, 14.0)
	assert_eq(PhoneState.get_thread(KENN).size(), 0)
	assert_eq(PhoneState.get_thread(ALESHA).size(), 1)
	_set_time(1, 18.0)
	assert_eq(_people.get_place(ALESHA), SalmonEvenings.HOST_POINT)
	assert_null(_people.get_place(KENN))
	EventBus.person_talked.emit(ALESHA)
	_skip_talk()
	assert_true(_evenings.is_smoking())
	_evenings.get_game().elapsed = _evenings.get_game().get_seconds()
	_evenings._physics_process(0.1)
	_skip_talk()
	assert_eq(SalmonEvenings.get_evenings(), 1)
	_catch("bream", 2.0)
	for evening in SalmonEvenings.get_goal() + 1:
		_smoke(4 + evening * 3, 0.9)
	assert_gt(SalmonEvenings.get_good_evenings(), SalmonEvenings.get_goal())
	assert_false(GameState.has_flag(&"kenn_buys_fish"), "Nobody new buys fish")
	assert_false(SalmonEvenings.buys_fish())
	assert_false(_evenings.try_sell_fish(KENN))
	assert_eq(GameState.count_item(&"bream"), 1.0)
	# Also not with a flag from somewhere else.
	GameState.set_flag(&"kenn_buys_fish")
	assert_false(_evenings.can_sell_fish())


func test_a_damaged_save_does_no_harm() -> void:
	_meet_kenn()
	for broken: Variant in ["kapot", 12, [1, 2], null, {"evenings": "veel", "good": -4, "invite_day": 999999,
			"rolled_day": "x", "status": 7, "invites": [1]}, {"good": 50, "evenings": 2, "status": "invited", "invite_day": -3}]:
		GameState.extra[SalmonEvenings.KEY] = broken
		_set_time(3, 14.0)
		_set_time(3, 18.0)
		_set_time(4, 2.0)
		assert_lte(SalmonEvenings.get_good_evenings(), SalmonEvenings.get_evenings(), str(broken))
		assert_gte(SalmonEvenings.get_evenings(), 0)
		assert_true(GameState.extra[SalmonEvenings.KEY] is Dictionary)
		assert_false(GameState.has_flag(&"kenn_buys_fish"))
	GameState.extra.erase(SalmonEvenings.KEY)
	assert_eq(SalmonEvenings.get_evenings(), 0)
	# The state goes through a save as plain data.
	_smoke(6, 0.9)
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.extra[SalmonEvenings.KEY]))
	GameState.extra[SalmonEvenings.KEY] = saved
	assert_eq(SalmonEvenings.get_evenings(), 1)
	assert_eq(SalmonEvenings.get_good_evenings(), 1)
	assert_true(SalmonEvenings._is_after_smoking())


func test_the_garden_is_built_near_the_player_only() -> void:
	_evenings.update()
	assert_null(_evenings.get_garden(), "Far away")
	_player.global_position = SalmonGarden.get_place().origin + Vector3(3, 0, 3)
	_open_evening(1)
	var garden := _evenings.get_garden()
	assert_not_null(garden)
	assert_almost_eq(garden.global_position, SalmonGarden.get_place().origin, Vector3.ONE * 0.01)
	assert_true(garden.zone.enabled)
	assert_eq(garden.zone.prompt_key, "SALMON_PROMPT_SMOKE")
	assert_true(garden.is_smoking(), "Smoke from the chimney")
	assert_gt(garden.find_children("*", "MeshInstance3D", true, false).size(), 40, "A smoker, wood, a table, chairs and a crate")
	# The smoker itself starts the evening too.
	garden.zone.interact(_player)
	_skip_talk()
	assert_true(_evenings.is_smoking())
	assert_false(garden.zone.enabled)
	_evenings.get_game().elapsed = _evenings.get_game().get_seconds()
	_evenings._physics_process(0.1)
	_skip_talk()
	_set_time(2, 10.0)
	assert_false(garden.zone.enabled)
	assert_false(garden.is_smoking())
	_player.global_position = Vector3(50, 0, 50)
	_evenings.update()
	assert_null(_evenings.get_garden())


## The point is held against the world as it was generated: open ground, nothing in the way.
func test_the_garden_is_free_ground_behind_the_house() -> void:
	var place := SalmonGarden.get_place()
	var door := HomeManager.get_door(HomeManager.load_homes()[KENN])
	assert_true(place.origin.is_finite())
	assert_between(place.origin.distance_to(door.origin), 10.0, 40.0, "Close to the house")
	assert_gt((place.origin - door.origin).dot(-door.basis.z), 10.0, "Behind the house, seen from the front door")
	var spots: Dictionary[String, Vector3] = {
		"middle": Vector3.ZERO, "smoker": SalmonGarden.SMOKER, "wood": SalmonGarden.WOOD, "table": SalmonGarden.TABLE,
		"crate": SalmonGarden.CRATE, "hero": SalmonGarden.HERO, "host": SalmonGarden.HOST,
		"chair": SalmonGarden.TABLE + Vector3.LEFT * SalmonGarden.CHAIR_REACH}
	# The garden may lie on the edge of two chunks.
	var chunks: Array[Vector2i] = []
	for spot in spots:
		var chunk_at := WorldInfo.get_chunk_at(place * spots[spot])
		if chunk_at not in chunks:
			chunks.append(chunk_at)
	for chunk_at in chunks:
		var path := CHUNK_FILE % [chunk_at.x, chunk_at.y]
		if not ResourceLoader.exists(path):
			pending("No generated world")
			return
		var chunk: Node3D = (load(path) as PackedScene).instantiate()
		chunk.position = Vector3(chunk_at.x, 0.0, chunk_at.y) * WorldInfo.CHUNK_SIZE
		_root.add_child(chunk)
	await wait_physics_frames(3)
	var space := _root.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
	for spot in spots:
		var at := place * spots[spot]
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0,
				PhysicsLayers.WORLD))
		assert_false(ground.is_empty(), spot + " has ground")
		if ground.is_empty():
			continue
		assert_almost_eq(float(ground["position"].y), 0.0, 0.3, spot + " is on the ground, not on a roof")
		query.transform = Transform3D(Basis.IDENTITY, (ground["position"] as Vector3) + Vector3.UP * 1.15)
		assert_true(space.intersect_shape(query, 1).is_empty(), spot + " is free")
