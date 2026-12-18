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
	var heroes: Array[StringName] = []
	for id in people:
		if bool(people[id].get("playable", false)):
			heroes.append(id)
	assert_eq(heroes.size(), 8)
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


## The missions that need the phone, see docs/PHONE_MISSIONS.md. The scooter chain has its own calls and messages,
## its tests check them.
func test_phone_missions_follow_the_contract() -> void:
	var book := MissionBook.load_all()
	var people := PeopleManager.load_people()
	assert_eq(book.by_id.size(), 119)
	assert_eq(book.chains["phone"].size(), 5)
	assert_eq(book.chains["side"].size(), 32)
	assert_eq(book.chains["story"].size(), 30)
	assert_eq(book.chains.get("scooter", []).size(), 6)
	assert_eq(book.chains.get("henk", []).size(), 1)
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
	assert_eq(with_call, ["kenn_04", "phone_01", "phone_02", "phone_03", "phone_04", "phone_05", "scooter_06", "side_14",
		"side_19", "side_21", "side_26", "story_11"])
	assert_eq(with_message, ["jorben_01", "jorben_02", "jorben_03", "jorben_04", "jorrit_night_01", "phone_01", "phone_02",
		"phone_03", "phone_04", "phone_05", "scooter_01", "scooter_02", "scooter_03", "scooter_04", "scooter_05"])
	assert_eq(called, {"colin": 9, "roy": 2, "wouter": 3} as Dictionary[String, int])
	# The phone matters early, in the middle and late.
	var requires: Array = book.chains["phone"].map(func(mission: Dictionary) -> String: return mission["requires"][0])
	assert_eq(requires, ["story_02", "story_06", "story_09", "story_12", "story_15"])
	for mission: Dictionary in book.chains["phone"]:
		assert_between(float(mission["reward"]["euros"]), 30.0, 150.0, str(mission["id"]))


## The 30 story missions in the order of docs/STORY_V2_BUILD.md: Teun, the stolen bike, the scooter of Ali, the rats
## of Roy, then the farm of Henk, Diederik and the plan for West, and the two evenings of the Dorpsfeest.
const STORY_ORDER: Array = ["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "story_03",
	"story_04", "story_05", "story_06", "story_07", "story_08", "story_letter", "story_09", "story_yusuf", "story_10",
	"story_11", "story_12", "story_permit", "story_13", "story_14", "story_wind", "story_15", "story_16", "story_17",
	"story_council", "story_18", "story_19", "story_20", "story_fest1", "story_fest2"]
## Who gives each story mission, in the same order.
const STORY_GIVERS: Array = ["st_teun", "gerard", "ali", "roy", "st_teun", "henk", "henk", "henk", "henk",
	"st_sjaan", "st_bep", "st_bep", "st_bep", "yusuf", "henk", "jorrit", "st_sjaan", "st_bep", "rick", "st_bep", "mitch",
	"jurn", "michelle", "kenn", "st_bep", "st_sjaan", "alesha", "st_teun", "robert", "henk"]


func test_story_follows_the_contract() -> void:
	var book := MissionBook.load_all()
	var story: Array = book.chains["story"]
	var ids: Array = story.map(func(mission: Dictionary) -> String: return mission["id"])
	assert_eq(ids, STORY_ORDER)
	assert_eq(story.map(func(mission: Dictionary) -> String: return str(mission["start"].get("person", ""))), STORY_GIVERS)
	for index in range(1, story.size()):
		assert_eq(story[index].get("requires", []), [ids[index - 1]], "%s comes after %s" % [ids[index], ids[index - 1]])
	for mission: Dictionary in story:
		assert_between(float(mission["reward"].get("euros", 0)), 75.0, 750.0, str(mission["id"]))
	var flags := func(id: StringName) -> Array: return book.by_id[id]["reward"].get("flags", [])
	assert_eq(flags.call(&"story_toetje"), ["scooter_wreck"])
	assert_eq(flags.call(&"story_19"), ["fest_built"])
	assert_eq(flags.call(&"story_fest2"), ["west_saved"])
	assert_eq(book.by_id[&"story_18"]["steps"][0].get("flags", []), ["fest_storm"], "The storm is there from the start")
	var epilogue: Dictionary = book.by_id[&"henk_kiplekker"]
	assert_eq([epilogue["chain"], epilogue["requires"]], ["henk", ["story_fest2"]])
	# Only finished story missions make the next one available.
	for index in 5:
		var available_story := book.get_available().filter(func(mission: Dictionary) -> bool: return mission["chain"] == "story")
		assert_eq(available_story.map(func(mission: Dictionary) -> String: return mission["id"]), [ids[index]])
		GameState.finished_missions[StringName(ids[index])] = true


## The two festival evenings are written in the format that the festival code expects.
func test_festival_steps_follow_the_contract() -> void:
	var book := MissionBook.load_all()
	var night: Array = book.by_id[&"story_fest1"]["steps"]
	var games: Array = night.map(func(step: Dictionary) -> String: return str(step.get("minigame", "")))
	assert_eq(games, ["", "wristbands", "calm_down", "calm_down", "calm_down", "calm_down", "", "", ""])
	var cases: Array = night.slice(2, 6).map(func(step: Dictionary) -> Array: return [step["params"]["case"], step["at"]])
	assert_eq(cases, [["beer", "fest_bar"], ["pole", "fest_tent"], ["fence", "fest_back_fence"], ["signs", "fest_tables"]])
	assert_eq([night[0]["person"], night[6]["person"], night[8]["person"]], ["robert", "kenn", "robert"])
	assert_eq([night[7]["event"], night[7]["escort"], night[7]["at"]], ["kenn_escorted", "kenn", "fest_exit"])
	assert_eq(night[6]["if_hero"]["kenn"]["person"], "mitch")
	assert_eq(night[7]["if_hero"]["kenn"]["escort"], "mitch")
	for step: Dictionary in night:
		if step.has("minigame"):
			assert_eq([step["event"], step["match"]], ["minigame_won", {"game": step["minigame"]}])
	var party: Array = book.by_id[&"story_fest2"]["steps"]
	assert_eq([party[0]["type"], party[0]["at"]], ["goto", "fest_gate"])
	assert_eq([party[1]["type"], party[1]["item"], party[1]["at"]], ["collect", "beer_round", "fest_bar"])
	assert_eq([party[2]["type"], party[2]["item"], party[2]["at"]], ["deliver", "beer_round", "fest_tables"])
	var dance: Dictionary = party.filter(func(step: Dictionary) -> bool: return step.has("minigame"))[0]
	assert_eq([dance["minigame"], dance["at"]], ["dance", "fest_tent"])
	assert_eq([party.back()["type"], party.back()["person"]], ["talk", "henk"])


## A friend who is the hero never toasts with himself and is never the one on the table.
func test_nobody_talks_to_himself_on_the_festival() -> void:
	var people := PeopleManager.load_people()
	for id in people:
		if not bool(people[id].get("playable", false)):
			continue
		var book := MissionBook.load_all()
		book.use_own_versions(id)
		for mission_id: StringName in [&"story_fest1", &"story_fest2"]:
			for step: Dictionary in book.by_id[mission_id]["steps"]:
				assert_ne(str(step.get("person", "")), String(id), "%s as %s" % [mission_id, id])
				assert_ne(str(step.get("escort", "")), String(id), "%s as %s" % [mission_id, id])
				for line: Dictionary in step.get("lines", []):
					assert_ne(str(line["who"]), String(id), "%s as %s: %s" % [mission_id, id, line["text"]])


## Everybody who gives a mission or is talked to exists in the people data, also in the versions for one hero.
func test_everybody_in_the_missions_exists() -> void:
	var people := PeopleManager.load_people()
	# The police officer lives in his own file.
	var police: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://people/data/police.json"))
	var officer: Dictionary = police["officer"]
	people[StringName(str(officer["id"]))] = officer
	var book := MissionBook.load_all()
	for id in book.by_id:
		var mission := book.by_id[id]
		var versions: Array = [mission, mission.get("own", {}), mission.get("again", {})]
		var names: Array[String] = []
		for version: Dictionary in versions:
			if version.has("start") and version["start"].has("person"):
				names.append(str(version["start"]["person"]))
			if version.has("start") and version["start"].has("message"):
				names.append(str(version["start"]["message"]["from"]))
			for step: Dictionary in version.get("steps", []):
				var steps: Array = [step]
				steps.append_array(step.get(MissionBook.IF_HERO, {}).values())
				for one: Dictionary in steps:
					if str(step["type"]) in ["talk", "call"] and one.has("person"):
						names.append(str(one["person"]))
					if one.has("escort"):
						names.append(str(one["escort"]))
		for person in names:
			assert_true(people.has(StringName(person)), "%s: %s is in the people data" % [id, person])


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
			# A mission can also wait for a flag of an earlier one, set by a step or by its reward.
			for flag: String in mission["reward"].get("flags", []):
				GameState.set_flag(StringName(flag))
			for step: Dictionary in mission["steps"]:
				for flag: String in step.get("flags", []):
					GameState.set_flag(StringName(flag))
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
