extends GutTest
## The three games of the Dorpsfeest: wristbands at the gate, calming down a quarrel and dancing in the tent.
## Every game can be won and lost without input.

var _results: Array[bool] = []


func before_each() -> void:
	GameState.reset()
	_results.clear()


func after_all() -> void:
	GameState.reset()


func _start(id: StringName, params: Dictionary) -> Minigame:
	var game := Minigame.create(id)
	assert_not_null(game, "Game %s exists" % id)
	game.begin(params)
	game.finished.connect(func(won: bool) -> void: _results.append(won))
	autofree(game)
	return game


# --- Wristbands ------------------------------------------------------------------------------

func test_wristbands_all_right_wins() -> void:
	var game := _start(&"wristbands", {"seed": 4, "visitors": 10})
	var visitors: Array = game.get("visitors")
	assert_eq(visitors.size(), 10)
	var stopped := 0
	while not game.is_over:
		var visitor: Dictionary = game.call("get_visitor")
		var may: bool = game.get_script().call("may_enter", visitor)
		if not may:
			stopped += 1
		assert_true(game.call("decide", may))
	assert_eq(_results, [true] as Array[bool])
	assert_gt(stopped, 0, "Somebody had to be stopped")


func test_wristbands_too_many_mistakes_loses_after_a_warning() -> void:
	var game := _start(&"wristbands", {"seed": 9, "visitors": 10, "mistakes": 2})
	while not game.is_over:
		var visitor: Dictionary = game.call("get_visitor")
		game.call("decide", not game.get_script().call("may_enter", visitor))
	assert_eq(_results, [false] as Array[bool])
	assert_true(game.get("is_warned"), "Robert warned first")
	assert_eq(game.get("mistakes"), 3)


func test_wristbands_a_few_mistakes_are_allowed() -> void:
	var game := _start(&"wristbands", {"seed": 2, "visitors": 6, "mistakes": 2})
	var wrong := 2
	while not game.is_over:
		var visitor: Dictionary = game.call("get_visitor")
		var may: bool = game.get_script().call("may_enter", visitor)
		game.call("decide", may if wrong <= 0 else not may)
		wrong -= 1
	assert_eq(_results, [true] as Array[bool])


func test_wristband_rules() -> void:
	var script: GDScript = load("res://minigames/games/wristbands.gd")
	var good := {"band_ok": true, "age": 30, "drink_ok": true}
	assert_true(script.call("may_enter", good))
	assert_false(script.call("may_enter", good.merged({"band_ok": false}, true)))
	assert_false(script.call("may_enter", good.merged({"age": 16}, true)))
	assert_false(script.call("may_enter", good.merged({"drink_ok": false}, true)))


# --- Calm down -------------------------------------------------------------------------------

func test_every_case_can_be_calmed_down() -> void:
	var script: GDScript = load("res://minigames/games/calm_down.gd")
	var cases: Array[String] = script.call("get_cases")
	assert_eq(cases.size(), 4)
	for id: String in ["beer", "pole", "fence", "signs"]:
		assert_has(cases, id)
		_results.clear()
		var game := _start(&"calm_down", {"case": id, "seed": 7})
		assert_eq(game.get("case_id"), id)
		var stages: int = game.call("get_stage_count")
		assert_eq(stages, 3, "Three parts in %s" % id)
		for stage in stages:
			var choices: Array = game.get("choices")
			assert_eq(choices.size(), 3)
			assert_true(game.call("choose", game.call("find_good_choice")))
		assert_eq(_results, [true] as Array[bool], "Calm in %s" % id)


func test_wrong_answers_make_it_worse_until_it_is_lost() -> void:
	var game := _start(&"calm_down", {"case": "fence", "seed": 3})
	var max_tension: int = game.call("get_max_tension")
	for turn in max_tension:
		var good: int = game.call("find_good_choice")
		assert_false(game.call("choose", (good + 1) % 3))
		assert_eq(game.get("tension"), turn + 1)
	assert_true(game.is_over)
	assert_eq(_results, [false] as Array[bool])


func test_a_wrong_answer_can_be_made_good() -> void:
	var game := _start(&"calm_down", {"case": "signs", "seed": 5})
	game.call("choose", (int(game.call("find_good_choice")) + 1) % 3)
	assert_eq(game.get("tension"), 1)
	for stage in 3:
		game.call("choose", game.call("find_good_choice"))
	assert_eq(_results, [true] as Array[bool])


func test_the_guard_is_named_in_the_pole_case() -> void:
	var game := _start(&"calm_down", {"case": "pole", "seed": 1})
	var said: Array = game.get("said")
	assert_true(said.any(func(line: String) -> bool: return line.contains("Willem")), "Willem holds the ladder")
	assert_false(said.any(func(line: String) -> bool: return line.contains("{guard}")))


func test_an_unknown_case_falls_back() -> void:
	var game := _start(&"calm_down", {"case": "dragons"})
	assert_eq(game.get("case_id"), "beer")


# --- Dance -----------------------------------------------------------------------------------

func test_dancing_on_the_beat_wins() -> void:
	var game := _start(&"dance", {"seed": 8})
	var notes: Array = game.get("notes")
	assert_gt(notes.size(), 10)
	for note: Dictionary in notes:
		var wait := float(note["time"]) - float(game.get("song_time"))
		if wait > 0.0:
			game.call("advance", wait)
		assert_true(game.call("press", int(note["lane"])), "On the beat")
	assert_eq(_results, [true] as Array[bool])
	assert_eq(game.get("hits"), notes.size())


func test_standing_still_loses_and_can_be_tried_again() -> void:
	var game := _start(&"dance", {"seed": 8})
	for tick in 600:
		if game.is_over:
			break
		game.call("advance", 0.1)
	assert_eq(_results, [false] as Array[bool])
	_results.clear()
	var again := _start(&"dance", {"seed": 8})
	assert_false(again.is_over, "A new try starts fresh")
	assert_eq(again.get("misses"), 0)


func test_pressing_off_the_beat_is_a_miss() -> void:
	var game := _start(&"dance", {"seed": 8, "misses": 2})
	assert_false(game.call("press", 0))
	assert_false(game.call("press", 1))
	assert_false(game.call("press", 2))
	assert_eq(_results, [false] as Array[bool])


func test_the_games_are_found_by_the_host() -> void:
	for id: StringName in [&"wristbands", &"calm_down", &"dance"]:
		assert_true(Minigame.exists(id), "Game %s" % id)
