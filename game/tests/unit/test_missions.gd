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


## Every hero plays every mission: nobody has to call himself or gets a message from himself. The versions
## themselves are checked by find_mistakes(), on the data as it is written.
func test_all_missions_are_valid_for_every_hero() -> void:
	var people := PeopleManager.load_people()
	var heroes: Array[StringName] = [Cast.BOONE]
	for id in people:
		if bool(people[id].get("playable", false)):
			heroes.append(id)
	assert_eq(heroes.size(), 9)
	for hero in heroes:
		var book := MissionBook.load_all()
		book.use_own_versions(hero)
		for id in book.by_id:
			var mission := book.by_id[id]
			assert_ne(str(MissionBook.get_message(mission).get("from", "")), String(hero), "%s as %s: message" % [id, hero])
			for step: Dictionary in mission["steps"]:
				assert_false(step.has(MissionBook.IF_HERO), "%s as %s: a version is chosen" % [id, hero])
				if str(step["type"]) == "call":
					assert_ne(str(step["person"]), String(hero), "%s as %s: call" % [id, hero])


## The missions that need the phone, see docs/PHONE_MISSIONS.md.
func test_phone_missions_follow_the_contract() -> void:
	var book := MissionBook.load_all()
	var people := PeopleManager.load_people()
	assert_eq(book.by_id.size(), 99)
	assert_eq(book.chains["phone"].size(), 5)
	assert_eq(book.chains["side"].size(), 32)
	var with_call: Array[String] = []
	var with_message: Array[String] = []
	var called: Dictionary[String, int] = {}
	for id in book.by_id:
		var mission := book.by_id[id]
		var message := MissionBook.get_message(mission)
		if not message.is_empty():
			with_message.append(str(id))
			assert_eq(str(people[StringName(str(message["from"]))].get("household", "")).is_empty(), false,
					"%s: a friend writes" % id)
		for step: Dictionary in mission["steps"]:
			if str(step["type"]) != "call":
				continue
			if not with_call.has(str(id)):
				with_call.append(str(id))
			called[str(step["person"])] = called.get(str(step["person"]), 0) + 1
			var helpers: Array = [step["person"]]
			for hero: String in step.get(MissionBook.IF_HERO, {}):
				helpers.append(step[MissionBook.IF_HERO][hero].get("person", step["person"]))
			for helper: String in helpers:
				var person := people[StringName(helper)]
				assert_eq(str(person.get("kind", "adult")), "adult", "%s: %s can be called" % [id, helper])
				assert_false(str(person.get("household", "")).is_empty(), "%s: %s is a friend" % [id, helper])
				assert_ne(helper, "jurn" if step.has("meet") else "", "%s: Willem has his own places" % id)
	with_call.sort()
	with_message.sort()
	assert_eq(with_call, ["kenn_04", "phone_01", "phone_02", "phone_03", "phone_04", "phone_05", "side_14", "side_19",
		"side_21", "side_26", "story_11"])
	assert_eq(with_message, ["phone_01", "phone_02", "phone_03", "phone_04", "phone_05"])
	assert_eq(called, {"colin": 8, "roy": 2, "wouter": 3} as Dictionary[String, int])
	# The phone matters early, in the middle and late.
	var requires: Array = book.chains["phone"].map(func(mission: Dictionary) -> String: return mission["requires"][0])
	assert_eq(requires, ["story_02", "story_06", "story_09", "story_12", "story_15"])
	for mission: Dictionary in book.chains["phone"]:
		assert_between(float(mission["reward"]["euros"]), 30.0, 150.0, str(mission["id"]))


## Teun, the stolen bike, the scooter of Ali, the rats of Roy, and only then the farm.
func test_story_starts_in_the_order_of_the_owner() -> void:
	var book := MissionBook.load_all()
	var story: Array = book.chains["story"]
	var ids: Array = story.map(func(mission: Dictionary) -> String: return mission["id"])
	assert_eq(ids.slice(0, 6), ["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "story_03"])
	assert_eq(story.size(), 23)
	for index in range(1, story.size()):
		var requires: Array = story[index].get("requires", [])
		if not requires.is_empty():
			assert_true(requires.has(ids[index - 1]), "%s comes after %s" % [ids[index], ids[index - 1]])
	# Only finished story missions make the next one available.
	for index in 5:
		assert_eq(book.get_available().map(func(mission: Dictionary) -> String: return mission["id"]), [ids[index]])
		GameState.finished_missions[StringName(ids[index])] = true


## A mission can only wait for a mission that can be played before it.
func test_no_mission_waits_for_a_later_one() -> void:
	var book := MissionBook.load_all()
	var finished: Dictionary[String, bool] = {}
	var left := book.by_id.size()
	while left > 0:
		var available := book.get_available()
		assert_gt(available.size(), 0, "Stuck after %d missions" % finished.size())
		if available.is_empty():
			return
		for mission in available:
			# A repeatable mission is offered again, it only counts the first time.
			if finished.has(str(mission["id"])):
				continue
			GameState.finished_missions[StringName(str(mission["id"]))] = true
			MissionBook.note_finished(mission)
			finished[str(mission["id"])] = true
			left -= 1
	# Side missions and friends wait for the farm, which comes after the rats.
	for id: String in ["side_01", "rodel_01", "rats_02"]:
		var requires: Array = book.by_id[StringName(id)]["requires"]
		assert_true(requires.any(func(required: String) -> bool: return required.begins_with("story_0")), id)


func test_chain_is_played_one_by_one() -> void:
	var book := MissionBook.new()
	book.add([{"id": "b", "chain": "x", "order": 2}, {"id": "a", "chain": "x", "order": 1}])
	assert_eq(book.get_available().map(func(m: Dictionary) -> String: return m["id"]), ["a"])
	GameState.finished_missions[&"a"] = true
	assert_eq(book.get_available().map(func(m: Dictionary) -> String: return m["id"]), ["b"])


func test_repeatable_mission_comes_back_the_next_day() -> void:
	var book := MissionBook.new()
	var first := {"id": "a", "chain": "x", "order": 1, "repeat": true, "summary": "Eerst", "reward": {"euros": 5},
		"first_reward": {"euros": 60}, "again": {"summary": "Weer"}}
	book.add([first, {"id": "b", "chain": "x", "order": 2}, {"id": "c", "chain": "y", "order": 1}])
	var ids := func() -> Array: return book.get_available().map(func(m: Dictionary) -> String: return m["id"])
	assert_eq(ids.call(), ["a", "c"])
	assert_eq(MissionBook.get_reward(first), {"euros": 60})
	assert_eq(MissionBook.get_version(first)["summary"], "Eerst")
	GameState.finished_missions[&"a"] = true
	MissionBook.note_finished(first)
	assert_eq(ids.call(), ["b", "c"], "Not twice on one day")
	assert_eq(MissionBook.get_reward(first), {"euros": 5})
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	assert_eq(ids.call(), ["a", "b", "c"], "Again the next day, and the chain goes on")
	var again := book.get_available()[0]
	assert_eq(again["summary"], "Weer")
	assert_false(again.has("again") or again.has("first_reward"))
	assert_eq(MissionBook.get_version(again), again)
	assert_true(GameState.is_finished(&"a"), "The first time stays recorded")
	# The day survives saving.
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.from_dictionary(data)
	MissionBook.note_finished(first)
	assert_eq(ids.call(), ["b", "c"])
	# A mission that is not repeatable never comes back.
	GameState.finished_missions[&"c"] = true
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	assert_eq(ids.call(), ["a", "b"])


func test_mistakes_in_a_repeatable_mission_are_found() -> void:
	var mission := {"id": "t", "chain": "x", "order": 1, "title": "T", "summary": "S", "reward": {}, "repeat": true,
		"start": {"at": "centrum"}, "intro": [], "outro": [], "first_reward": {"euros": 10},
		"steps": [{"type": "goto", "at": "centrum", "text": "Ga"}],
		"again": {"steps": [{"type": "event", "event": "fish_caught", "tally": "kilos", "count": 3, "text": "Vang"},
			{"type": "talk", "person": "kevin", "text": "Geef", "take": {"carp": 3}}]}}
	assert_eq(MissionBook.find_mistakes(mission), PackedStringArray())
	var changes: Array[Dictionary] = [{"repeat": false}, {"again": {"title": "Nee"}}, {"again": {"steps": []}},
		{"again": {"steps": [{"type": "goto", "at": "centrum", "text": "Ga", "take": {"carp": 1}}]}},
		{"again": {"steps": [{"type": "goto", "at": "centrum", "text": "Ga", "tally": "kilos"}]}},
		{"again": {"steps": [{"type": "talk", "person": "kevin", "text": "Geef", "take": {"carp": 0}}]}},
		{"steps": [{"type": "goto", "at": "centrum", "text": "Ga", "gift": {}}]}]
	for change in changes:
		var broken := mission.duplicate(true)
		broken.merge(change, true)
		assert_gt(MissionBook.find_mistakes(broken).size(), 0, str(change))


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
