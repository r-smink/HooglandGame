extends GutTest
## The six games of the scooter: fitting the five parts and the tuning. Played without input, through their methods.

var _results: Array[bool] = []
var _events: Array[Dictionary] = []


func before_each() -> void:
	_results.clear()
	_events.clear()
	EventBus.game_event.connect(_on_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_event)


func _on_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _make(id: StringName, params: Dictionary) -> Minigame:
	var game := Minigame.create(id)
	assert_not_null(game, str(id))
	autofree(game)
	game.begin(params)
	game.finished.connect(func(won: bool) -> void: _results.append(won))
	return game


func test_every_scooter_game_exists() -> void:
	for id: StringName in [&"scooter_plug", &"scooter_belt", &"scooter_carb", &"scooter_exhaust", &"scooter_tyre",
			&"scooter_tune"]:
		assert_true(Minigame.exists(id), str(id))


# --- Spark plug ---------------------------------------------------------------------------------

func test_plug_in_the_green_wins() -> void:
	var game := _make(&"scooter_plug", {"hits": 2, "seed": 4})
	for _turn in 2:
		game.set("marker", float(game.get("zone_start")) + 0.01)
		game.call("press")
	assert_eq(_results, [true] as Array[bool])


func test_plug_too_tight_breaks_at_once() -> void:
	var game := _make(&"scooter_plug", {"hits": 2, "misses": 5, "tight": 0.1, "seed": 4})
	var zone_end: float = float(game.get("zone_start")) + float(game.call("get_zone_size"))
	game.set("marker", zone_end + 0.05)
	assert_true(game.call("is_too_tight"))
	game.call("press")
	assert_eq(_results, [false] as Array[bool])
	assert_true(game.get("is_broken"))


func test_plug_too_loose_may_be_tried_again() -> void:
	var game := _make(&"scooter_plug", {"hits": 1, "misses": 1, "seed": 4})
	var start: float = game.get("zone_start")
	game.set("marker", start - 0.02)
	game.call("press")
	assert_true(_results.is_empty(), "One miss is allowed")
	game.call("press")
	assert_eq(_results, [false] as Array[bool], "Too many misses")
	assert_false(game.get("is_broken"))


func test_plug_leaves_room_for_the_red_part() -> void:
	for seed_value in 30:
		var game := _make(&"scooter_plug", {"zone": 0.2, "tight": 0.15, "seed": seed_value})
		assert_lte(float(game.get("zone_start")) + 0.35, 0.95)


# --- Belt ---------------------------------------------------------------------------------------

func test_belt_in_the_right_order_wins() -> void:
	var game := _make(&"scooter_belt", {"keys": 5, "seed": 7})
	var sequence: Array[int] = game.get("sequence")
	assert_eq(sequence.size(), 5)
	for key in sequence:
		game.call("press_key", key)
	assert_eq(_results, [true] as Array[bool])


func test_belt_wrong_key_snaps_back_and_too_many_lose() -> void:
	var game := _make(&"scooter_belt", {"keys": 4, "misses": 1, "seed": 7})
	var sequence: Array[int] = game.get("sequence")
	game.call("press_key", sequence[0])
	assert_eq(game.get("done"), 1)
	game.call("press_key", (sequence[1] + 1) % 4)
	assert_eq(game.get("done"), 0, "The belt snapped back")
	assert_eq(game.get("misses"), 1)
	assert_true(_results.is_empty())
	game.call("press_key", (sequence[0] + 2) % 4)
	assert_eq(_results, [false] as Array[bool])


func test_belt_time_running_out_snaps_back() -> void:
	var game := _make(&"scooter_belt", {"keys": 4, "seconds": 3, "misses": 0, "seed": 7})
	game.call("press_key", (game.get("sequence") as Array[int])[0])
	game.call("simulate", 2.0)
	assert_true(_results.is_empty())
	game.call("simulate", 1.5)
	assert_eq(_results, [false] as Array[bool])


# --- Carburettor --------------------------------------------------------------------------------

func test_carb_right_ports_win() -> void:
	var game := _make(&"scooter_carb", {"hoses": 4, "seconds": 20, "seed": 3})
	var ports: Array[int] = game.get("ports")
	assert_eq(ports.size(), 4)
	var sorted := ports.duplicate()
	sorted.sort()
	assert_eq(sorted, [0, 1, 2, 3] as Array[int], "Every hose has one port")
	for hose in 4:
		assert_true(game.call("connect_to", game.call("get_port_for", hose)))
	assert_eq(_results, [true] as Array[bool])


func test_carb_wrong_port_costs_time_and_the_timer_loses() -> void:
	var game := _make(&"scooter_carb", {"hoses": 3, "seconds": 10, "penalty": 4, "seed": 3})
	var right: int = game.call("get_port_for", 0)
	var wrong := (right + 1) % 3
	assert_false(game.call("connect_to", wrong))
	assert_almost_eq(float(game.get("time_left")), 6.0, 0.001)
	assert_eq(game.get("hose"), 0)
	game.call("simulate", 5.0)
	assert_true(_results.is_empty())
	game.call("simulate", 1.5)
	assert_eq(_results, [false] as Array[bool])


func test_carb_same_seed_same_row() -> void:
	var one := _make(&"scooter_carb", {"hoses": 5, "seed": 11})
	var two := _make(&"scooter_carb", {"hoses": 5, "seed": 11})
	assert_eq(one.get("ports"), two.get("ports"))


# --- Exhaust ------------------------------------------------------------------------------------

func test_exhaust_crosswise_wins() -> void:
	var game := _make(&"scooter_exhaust", {"rounds": 2})
	for _round in 2:
		for bolt: int in [0, 2, 1, 3]:
			assert_true(game.call("tighten", bolt))
	assert_eq(_results, [true] as Array[bool])


func test_exhaust_after_a_bolt_comes_the_opposite_one() -> void:
	var game := _make(&"scooter_exhaust", {"rounds": 1, "misses": 1})
	assert_true(game.call("tighten", 1))
	assert_false(game.call("is_allowed", 0))
	assert_true(game.call("is_allowed", 3))
	assert_false(game.call("tighten", 2), "Next to it, not across")
	assert_eq(game.get("misses"), 1)
	assert_true(_results.is_empty())
	assert_false(game.call("tighten", 1), "Already tight")
	assert_eq(_results, [false] as Array[bool])


# --- Tyre ---------------------------------------------------------------------------------------

func test_tyre_between_the_marks_wins() -> void:
	var game := _make(&"scooter_tyre", {"start": 0.3, "low": 0.62, "high": 0.74, "burst": 0.9, "stroke": 0.04, "seed": 2})
	while not game.call("is_between_marks"):
		game.call("pump")
	game.call("finish")
	assert_eq(_results, [true] as Array[bool])


func test_tyre_too_soft_goes_on() -> void:
	var game := _make(&"scooter_tyre", {"start": 0.3})
	game.call("finish")
	assert_true(_results.is_empty())
	assert_true(game.get("was_too_soft"))


func test_tyre_too_hard_loses() -> void:
	var game := _make(&"scooter_tyre", {"start": 0.8, "low": 0.62, "high": 0.74, "burst": 0.9})
	game.call("finish")
	assert_eq(_results, [false] as Array[bool])


func test_tyre_pumped_to_the_burst_mark_pops() -> void:
	var game := _make(&"scooter_tyre", {"start": 0.3, "burst": 0.9, "stroke": 0.1, "seed": 2})
	for _stroke in 20:
		game.call("pump")
	assert_eq(_results, [false] as Array[bool])
	assert_true(game.get("is_burst"))


func test_tyre_loses_air() -> void:
	var game := _make(&"scooter_tyre", {"start": 0.5, "leak": 0.02})
	game.call("simulate", 5.0)
	assert_almost_eq(float(game.get("pressure")), 0.4, 0.001)


# --- Tuning -------------------------------------------------------------------------------------

func test_tune_following_the_band_wins() -> void:
	var game := _make(&"scooter_tune", {"seconds": 30, "hold": 4, "band": 0.2, "drift": 0.06, "seed": 5})
	for _tick in 600:
		game.set("screw", float(game.get("band_center")))
		game.call("simulate", 0.05)
		if not _results.is_empty():
			break
	assert_eq(_results, [true] as Array[bool])
	assert_eq(game.call("get_comment_key"), "SCOOTER_TUNE_GOOD")


func test_tune_left_alone_loses_when_the_time_is_up() -> void:
	var game := _make(&"scooter_tune", {"seconds": 5, "hold": 4, "band": 0.1, "seed": 5})
	game.set("screw", 0.0)
	for _tick in 120:
		game.call("simulate", 0.05)
	assert_eq(_results, [false] as Array[bool])
	assert_lt(float(game.get("held")), 4.0)


func test_tune_screw_moves_the_needle_and_the_band_drifts() -> void:
	var game := _make(&"scooter_tune", {"seconds": 100, "hold": 100, "turn_speed": 0.5, "drift": 0.1, "seed": 5})
	game.set("screw", 0.5)
	game.call("turn", 1.0, 0.4)
	assert_almost_eq(float(game.get("screw")), 0.7, 0.001)
	game.call("turn", 1.0, 5.0)
	assert_eq(game.get("screw"), 1.0, "The screw stops at the end")
	var band_before: float = game.get("band_center")
	for _tick in 40:
		game.call("simulate", 0.05)
	assert_gt(float(game.get("needle")), 0.8, "The needle follows the screw")
	assert_ne(game.get("band_center"), band_before, "The green band drifts")
	assert_eq(game.call("get_comment_key"), "SCOOTER_TUNE_HIGH", "Above the green")


func test_texts_are_translated() -> void:
	for key: String in ["SCOOTER_PLUG_TITLE", "SCOOTER_BELT_TITLE", "SCOOTER_BELT_STATUS", "SCOOTER_CARB_TITLE",
			"SCOOTER_CARB_STATUS", "SCOOTER_EXHAUST_TITLE", "SCOOTER_EXHAUST_STATUS", "SCOOTER_TYRE_TITLE",
			"SCOOTER_TYRE_SOFT", "SCOOTER_TUNE_TITLE", "SCOOTER_TUNE_STATUS", "SCOOTER_TUNE_GOOD", "SCOOTER_TUNE_HIGH",
			"SCOOTER_TUNE_LOW", "PROMPT_SCOOTER_INSPECT", "PHONE_MIS_CHAIN_SCOOTER"]:
		assert_ne(tr(key), key, key)


func test_a_won_scooter_game_sends_its_id_through_the_host() -> void:
	var host: MinigameHost = add_child_autofree(MinigameHost.new())
	assert_true(host.play(&"scooter_exhaust", {"rounds": 1}))
	var game: Minigame = host.get_child(0).get_child(0)
	for bolt: int in [3, 1, 0, 2]:
		game.call("tighten", bolt)
	assert_false(host.is_playing())
	assert_eq(_events.back(), {"event": &"minigame_won", "data": {"game": "scooter_exhaust"}})


func test_every_game_draws_without_errors() -> void:
	for id: StringName in [&"scooter_plug", &"scooter_belt", &"scooter_carb", &"scooter_exhaust", &"scooter_tyre",
			&"scooter_tune"]:
		var game := Minigame.create(id)
		game.begin({"seed": 1})
		add_child_autofree(game)
		await wait_process_frames(2)
		assert_false(game.is_over, str(id))
