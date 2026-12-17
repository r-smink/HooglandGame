extends GutTest
## Checks all mission files against the rules in docs/GAMEPLAY.md.


func before_each() -> void:
	GameState.reset()


func after_all() -> void:
	GameState.reset()


func test_all_missions_are_valid() -> void:
	var book := MissionBook.load_all()
	var ids: Dictionary[String, bool] = {}
	for chain in book.chains:
		var order := 0
		for mission: Dictionary in book.chains[chain]:
			for mistake in MissionBook.find_mistakes(mission):
				fail_test(mistake)
			order += 1
			assert_eq(int(mission["order"]), order, "order of " + str(mission["id"]))
			assert_false(ids.has(str(mission["id"])), "id is used once: " + str(mission["id"]))
			ids[str(mission["id"])] = true
			for required: String in mission.get("requires", []):
				assert_true(book.by_id.has(StringName(required)), "%s requires %s" % [mission["id"], required])


func test_chain_is_played_one_by_one() -> void:
	var book := MissionBook.new()
	book.add([{"id": "b", "chain": "x", "order": 2}, {"id": "a", "chain": "x", "order": 1}])
	assert_eq(book.get_available().map(func(m: Dictionary) -> String: return m["id"]), ["a"])
	GameState.finished_missions[&"a"] = true
	assert_eq(book.get_available().map(func(m: Dictionary) -> String: return m["id"]), ["b"])


func test_requirements_hold_back_a_mission() -> void:
	var book := MissionBook.new()
	book.add([{"id": "a", "chain": "x", "order": 1, "requires": ["q"], "requires_flags": ["f"]}])
	GameState.finished_missions[&"q"] = true
	assert_eq(book.get_available().size(), 0)
	GameState.set_flag(&"f")
	assert_eq(book.get_available().size(), 1)


func test_money_never_goes_below_zero() -> void:
	assert_false(GameState.pay(GameState.START_EUROS + 0.01))
	assert_true(GameState.pay(GameState.START_EUROS))
	GameState.earn(1.79)
	assert_almost_eq(GameState.get_euros(), 1.79, 0.001)


func test_state_survives_json() -> void:
	GameState.earn(12.34)
	GameState.add_item(&"milk", 25.5)
	GameState.set_flag(&"red_diesel")
	GameState.finished_missions[&"story_01"] = true
	GameState.extra["fuel"] = {"car": 12.5}
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	GameState.from_dictionary(data)
	assert_almost_eq(GameState.get_euros(), 62.34, 0.001)
	assert_eq(GameState.count_item(&"milk"), 25.5)
	assert_true(GameState.has_flag(&"red_diesel") and GameState.is_finished(&"story_01"))
	assert_eq(GameState.extra["fuel"]["car"], 12.5)
