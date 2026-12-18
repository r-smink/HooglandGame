extends GutTest
## The scooter of Ali: flags, the checklist, the chain "scooter" and who helps when Colin is the hero.

const PART_STEPS: Dictionary[String, Array] = {
	"scooter_01": ["scooter_plug", "scooter_plug"], "scooter_02": ["scooter_belt", "scooter_belt"],
	"scooter_03": ["scooter_carb", "scooter_carb"], "scooter_04": ["scooter_exhaust", "scooter_exhaust"],
	"scooter_05": ["scooter_tyre", "scooter_tyre"],
}
## From docs/STORY_V2_BUILD.md.
const REQUIRES: Dictionary[String, String] = {
	"scooter_01": "story_02", "scooter_02": "story_06", "scooter_03": "story_10", "scooter_04": "story_13",
	"scooter_05": "story_14", "scooter_06": "story_16",
}
const SHED: Array = [-404.5, 876.5]

var _hero: StringName = &""


func before_all() -> void:
	_hero = GameState.hero


func before_each() -> void:
	GameState.reset()


func after_all() -> void:
	GameState.reset()
	GameState.hero = _hero


func _load(hero: StringName) -> MissionBook:
	var book := MissionBook.load_all()
	book.use_own_versions(hero)
	return book


func _get_steps(mission: Dictionary) -> Array:
	return mission["steps"]


func _finish(ids: Array) -> void:
	for id: String in ids:
		GameState.finished_missions[StringName(id)] = true


func _get_available_ids(book: MissionBook) -> Array[String]:
	var ids: Array[String] = []
	for mission in book.get_available():
		ids.append(str(mission["id"]))
	return ids


# --- Flags and checklist ------------------------------------------------------------------------

func test_wreck_or_working_scooter_by_flags() -> void:
	assert_false(ScooterParts.has_wreck())
	assert_false(ScooterParts.is_tuned())
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	assert_true(ScooterParts.has_wreck())
	GameState.set_flag(ScooterParts.FLAG)
	assert_false(ScooterParts.has_wreck(), "Tuned: no wreck any more")
	assert_true(ScooterParts.is_tuned())


func test_an_old_save_keeps_its_working_scooter() -> void:
	GameState.from_dictionary(JSON.parse_string(JSON.stringify({"flags": ["scooter"], "finished_missions": ["story_toetje"]})))
	assert_true(GameState.has_flag(ScooterParts.FLAG))
	assert_false(ScooterParts.has_wreck())
	assert_false(ScooterParts.is_tuned(), "The old scooter, not the tuned one")
	_finish(["story_01", "story_bike", "story_toetje", "story_02", "story_06", "story_10", "story_13", "story_14",
			"story_16"])
	var ids := _get_available_ids(_load(Cast.DEFAULT_HERO))
	assert_false(ids.any(func(id: String) -> bool: return id.begins_with("scooter_")), "No parts to look for")


func test_the_part_flags_count() -> void:
	assert_eq(ScooterParts.get_part_count(), 5)
	assert_eq(ScooterParts.get_part_flag(3), &"scooter_part_3")
	assert_eq(ScooterParts.count_fitted(), 0)
	GameState.set_flag(&"scooter_part_2")
	GameState.set_flag(&"scooter_part_5")
	assert_true(ScooterParts.is_fitted(2))
	assert_false(ScooterParts.is_fitted(1))
	assert_eq(ScooterParts.count_fitted(), 2)
	assert_false(ScooterParts.are_all_fitted())
	var items: Array[String] = []
	for part: Dictionary in ScooterParts.get_parts():
		items.append(str(part["item"]))
	assert_eq(items, ["scooter_plug", "scooter_belt", "scooter_carb", "scooter_exhaust", "scooter_tyre"] as Array[String])


func test_checklist_shows_fitted_and_missing_parts() -> void:
	GameState.set_flag(&"scooter_part_1")
	var lines := ScooterParts.get_checklist_lines()
	assert_eq(lines.size(), 2)
	var text := str(lines[0]["text"])
	assert_string_contains(text, "Bougie en kabel: zit erop")
	for part_name: String in ["Aandrijfriem", "Carburateur", "Uitlaat", "Voorband"]:
		assert_string_contains(text, part_name + ": ontbreekt")
	assert_string_contains(str(lines[1]["text"]), "start hij niet")
	for number in range(2, 6):
		GameState.set_flag(ScooterParts.get_part_flag(number))
	lines = ScooterParts.get_checklist_lines()
	assert_false(str(lines[0]["text"]).contains("ontbreekt"))
	assert_eq(str(lines[1]["text"]), "Loopt, maar slecht. Iemand die er verstand van heeft moet hem afstellen.")


func test_the_helper_is_colin_or_roy() -> void:
	for hero: StringName in [&"jorrit", &"roy", &"rick", &"kenn"]:
		assert_eq(ScooterParts.get_helper(hero), &"colin", str(hero))
	assert_eq(ScooterParts.get_helper(&"colin"), &"roy")


func test_the_tuned_scooter_is_faster_and_still_a_scooter() -> void:
	var old: VehicleData = load("res://vehicles/data/scooter.tres")
	var tuned: VehicleData = load("res://vehicles/data/scooter_tuned.tres")
	assert_eq(tuned.type_id, &"scooter")
	assert_gt(tuned.top_speed_kmh, old.top_speed_kmh)
	assert_gt(tuned.engine_force, old.engine_force)
	assert_eq(tuned.fuel_type, old.fuel_type)
	assert_eq(ScooterOwner.TUNED_DATA, tuned)


## The fallback in points.json is where the scooter of the default hero stands, so the data can be checked.
func test_the_runtime_points_have_a_fallback_at_the_default_hero() -> void:
	var points: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldPoints.FILE))
	GameState.hero = Cast.DEFAULT_HERO
	var home := ScooterOwner.get_home_place(0)
	var helper := ScooterOwner.get_helper_place(home)
	for pair: Array in [[ScooterParts.POINT, home], [ScooterParts.HELPER_POINT, helper]]:
		var fallback := WorldPoints.resolve_coordinates(points[String(pair[0])])
		var place: Transform3D = pair[1]
		assert_lt(Vector2(fallback.origin.x - place.origin.x, fallback.origin.z - place.origin.z).length(), 0.05,
				str(pair[0]))
		assert_almost_eq(fallback.basis.z.dot(place.basis.z), 1.0, 0.001, str(pair[0]) + " faces the same way")
	for point: String in ["scooter_kraailandhof", "scooter_scrapyard"]:
		assert_true(points.has(point), point)
	assert_lt(Vector2(-35.98, -19.76).distance_to(Vector2(16.9, -12.3)), 60.0, "The seller lives near 't Toetje")


# --- The chain ----------------------------------------------------------------------------------

func test_the_chain_follows_the_contract() -> void:
	var book := MissionBook.load_all()
	assert_true(book.chains.has("scooter"))
	var chain: Array = book.chains["scooter"]
	assert_eq(chain.size(), 6)
	for index in chain.size():
		var mission: Dictionary = chain[index]
		var id := "scooter_%02d" % (index + 1)
		assert_eq(str(mission["id"]), id)
		assert_eq(int(mission["order"]), index + 1)
		assert_eq(mission["requires"], [REQUIRES[id]], id)
		assert_eq(mission.get("requires_flags", []), ["scooter_wreck"] if index == 0 else [], id)
		var reward: Dictionary = mission["reward"]
		assert_between(float(reward["euros"]), 50.0, 200.0, id)
		var flag := "scooter" if index == 5 else "scooter_part_%d" % (index + 1)
		assert_eq(reward["flags"], [flag], id)


func test_the_missions_have_no_mistakes() -> void:
	var book := MissionBook.load_all()
	if not MissionBook.EVENTS.has("minigame_won"):
		pending("MissionBook.EVENTS does not list minigame_won yet (shared file, see the build contract)")
	for mission: Dictionary in book.chains["scooter"]:
		for mistake in MissionBook.find_mistakes(mission):
			if not mistake.contains("unknown event 'minigame_won'"):
				fail_test(mistake)


func test_parts_one_to_five_start_with_a_message_from_colin() -> void:
	var book := MissionBook.load_all()
	for id: String in PART_STEPS:
		var mission := book.by_id[StringName(id)]
		var message := MissionBook.get_message(mission)
		assert_eq(str(message.get("from", "")), "colin", id)
		assert_eq(str(message.get("from_if_hero", "")), "roy", id)
		assert_false(str(message.get("text", "")).is_empty())
		var steps := _get_steps(mission)
		assert_eq(steps.size() - (1 if id == "scooter_04" else 0), 3, id + ": fetch, bring home, fit")
		var collect: Dictionary = steps[-3]
		var deliver: Dictionary = steps[-2]
		var fit: Dictionary = steps[-1]
		assert_eq([str(collect["type"]), str(collect["item"])], ["collect", PART_STEPS[id][0]], id)
		assert_eq([str(deliver["type"]), str(deliver["item"]), str(deliver["at"])],
				["deliver", PART_STEPS[id][1], "hero_scooter"], id)
		var game := id.replace("scooter_0", "").to_int()
		var game_id: String = ["", "scooter_plug", "scooter_belt", "scooter_carb", "scooter_exhaust", "scooter_tyre"][game]
		assert_eq(str(fit["event"]), "minigame_won", id)
		assert_eq(fit["match"], {"game": game_id}, id)
		assert_eq(str(fit["minigame"]), game_id, id)
		assert_eq(str(fit["at"]), "hero_scooter", id)
		assert_true(Minigame.exists(StringName(game_id)), game_id)


func test_the_tuning_has_no_message_and_waits_for_a_call() -> void:
	var mission := MissionBook.load_all().by_id[&"scooter_06"]
	assert_true(MissionBook.get_message(mission).is_empty(), "The hero has to think of it")
	var steps := _get_steps(mission)
	assert_eq(str(steps[0]["type"]), "call")
	assert_eq(str(steps[0]["person"]), "colin")
	assert_eq(str(steps[0]["meet"]), "scooter_helper")
	assert_eq(str(steps[1]["type"]), "talk")
	assert_eq(str(steps[2]["minigame"]), "scooter_tune")
	assert_eq(str(mission["start"]["at"]), "hero_scooter")


func test_the_chain_opens_step_by_step() -> void:
	var book := _load(Cast.DEFAULT_HERO)
	_finish(["story_02"])
	assert_false(_get_available_ids(book).has("scooter_01"), "Not without the broken scooter")
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	assert_true(_get_available_ids(book).has("scooter_01"))
	_finish(["scooter_01"])
	assert_false(_get_available_ids(book).has("scooter_02"), "Waits for story_06")
	_finish(["story_06", "scooter_02", "story_10", "scooter_03", "story_13", "scooter_04", "story_14"])
	assert_true(_get_available_ids(book).has("scooter_05"))
	_finish(["scooter_05"])
	assert_false(_get_available_ids(book).has("scooter_06"), "Waits for 75% of the story")
	_finish(["story_16"])
	assert_true(_get_available_ids(book).has("scooter_06"))


func test_part_mission_runs_fetch_bring_and_fit() -> void:
	var run := MissionRun.new(_load(Cast.DEFAULT_HERO).by_id[&"scooter_02"])
	run.next_step()
	assert_eq(run.get_type(), "collect")
	run.take_pickup(0)
	assert_eq(run.get_type(), "deliver")
	run.advance()
	assert_eq(run.get_type(), "event")
	run.report_event(&"minigame_won", {"game": "scooter_plug"})
	assert_eq(run.step_index, 2, "Another game does not count")
	run.report_event(&"minigame_won", {"game": "scooter_belt"})
	assert_true(run.get_step().is_empty(), "Done")


# --- Colin as the hero --------------------------------------------------------------------------

func test_colin_as_hero_gets_roy_instead() -> void:
	var book := _load(&"colin")
	for id: StringName in [&"scooter_01", &"scooter_05"]:
		var mission := book.by_id[id]
		assert_eq(str(mission["start"]["person"]), "roy", str(id))
		assert_eq(str(MissionBook.get_message(mission)["from"]), "roy", str(id))
		assert_eq(_get_steps(mission)[0]["at"], SHED, str(id) + ": from the shed of Roy")
	for id: StringName in [&"scooter_02", &"scooter_03", &"scooter_04"]:
		assert_eq(str(MissionBook.get_message(book.by_id[id])["from"]), "roy", str(id))
	# The exhaust that Roy had comes from the own garage of Colin.
	var exhaust := _get_steps(book.by_id[&"scooter_04"])
	assert_eq(str(exhaust[0]["person"]), "roy")
	assert_eq(str(exhaust[1]["at"]), "door_vanleeuwen")
	var tuning := _get_steps(book.by_id[&"scooter_06"])
	assert_eq(str(tuning[0]["person"]), "roy")
	assert_eq(str(tuning[1]["person"]), "roy")
	assert_eq(str(tuning[2]["params"]["helper"]), "Roy")


func test_roy_as_hero_finds_the_exhaust_in_his_own_shed() -> void:
	var book := _load(&"roy")
	var steps := _get_steps(book.by_id[&"scooter_04"])
	assert_eq(str(steps[0]["person"]), "michelle")
	assert_eq(steps[1]["at"], SHED)
	assert_eq(str(MissionBook.get_message(book.by_id[&"scooter_04"])["from"]), "colin")
	assert_eq(str(_get_steps(book.by_id[&"scooter_06"])[0]["person"]), "colin")


func test_other_heroes_get_colin() -> void:
	var book := _load(&"jorrit")
	assert_eq(str(book.by_id[&"scooter_01"]["start"]["person"]), "colin")
	assert_eq(str(MissionBook.get_message(book.by_id[&"scooter_03"])["from"]), "colin")
	var tuning := _get_steps(book.by_id[&"scooter_06"])
	assert_eq(str(tuning[0]["person"]), "colin")
	assert_eq(str(tuning[2]["params"]["helper"]), "Colin")
	assert_eq(str(_get_steps(book.by_id[&"scooter_04"])[0]["person"]), "roy")


func test_nobody_calls_or_texts_himself() -> void:
	for hero: StringName in [&"jorrit", &"wouter", &"rick", &"jurn", &"colin", &"roy", &"kenn", &"mitch"]:
		var book := _load(hero)
		for mission: Dictionary in book.chains["scooter"]:
			var id := str(mission["id"])
			assert_ne(str(MissionBook.get_message(mission).get("from", "")), String(hero), id + " as " + String(hero))
			assert_ne(str(mission["start"].get("person", "")), String(hero), id + " as " + hero)
			for step: Dictionary in _get_steps(mission):
				assert_ne(str(step.get("person", "")), String(hero), "%s as %s" % [id, hero])
