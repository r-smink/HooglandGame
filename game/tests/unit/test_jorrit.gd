extends GutTest
## Jorrit's "blauw hartje": outside missions he says no to calls and messages 4 of 5 times. Never during a mission,
## never to himself.

const JORRIT: StringName = &"jorrit"


class FakeMissions:
	extends Missions

	var said: Array = []
	var _then: Callable = Callable()

	func say_lines(lines: Array, then: Callable = Callable()) -> bool:
		said = lines
		_then = then
		return true

	func is_talking() -> bool:
		return _then.is_valid()

	func get_text(text: String, _mission: Dictionary = {}) -> String:
		return text

	func finish() -> void:
		var then := _then
		_then = Callable()
		then.call()


var _phone: Phone
var _parts: GameParts
var _missions: FakeMissions
var _saved_chance: float = 0.0


func before_each() -> void:
	GameState.reset()
	GameState.hero = &"rick"
	DayNight.set_hour(14.0)
	PhoneCalls.handlers.clear()
	_saved_chance = float(_get_table()["chance"])
	_missions = autofree(FakeMissions.new())
	_parts = autofree(GameParts.new())
	_parts.missions = _missions
	_phone = Phone.new()
	_phone.setup(_parts)
	add_child_autofree(_phone)


func after_each() -> void:
	_get_table()["chance"] = _saved_chance
	PhoneCalls.handlers.clear()
	if _missions.is_talking():
		_missions.finish()
	GameState.reset()


func _get_table() -> Dictionary:
	return PhoneCalls.get_blue_heart(JORRIT)


func _say_no(text: String) -> bool:
	return text.to_lower().contains("blauw hartje")


func test_four_of_five_times_with_a_seed() -> void:
	assert_almost_eq(float(_get_table()["chance"]), 0.8, 0.001)
	PhoneCalls.blue_heart_random.seed = 2027
	var first: Array[bool] = []
	var count := 0
	for i in 1000:
		var no := PhoneCalls.has_blue_heart(JORRIT, false)
		if i < 20:
			first.append(no)
		count += 1 if no else 0
	assert_between(count, 760, 840, "about 4 of 5")
	PhoneCalls.blue_heart_random.seed = 2027
	for i in 20:
		assert_eq(PhoneCalls.has_blue_heart(JORRIT, false), first[i], "the same seed gives the same answers")


func test_never_during_a_mission_never_for_others_or_himself() -> void:
	_get_table()["chance"] = 1.0
	for i in 50:
		assert_false(PhoneCalls.has_blue_heart(JORRIT, true), "never during a mission")
		assert_false(PhoneCalls.has_blue_heart(&"colin", false), "only Jorrit")
	assert_true(PhoneCalls.has_blue_heart(JORRIT, false))
	GameState.hero = JORRIT
	assert_false(PhoneCalls.has_blue_heart(JORRIT, false), "nobody calls himself")


func test_the_texts_are_warm_and_clean() -> void:
	var table := _get_table()
	assert_gte((table["calls"] as Array).size(), 4)
	assert_gte((table["messages"] as Array).size(), 4)
	for answer: String in table["messages"]:
		assert_true(_say_no(answer), answer)
		assert_between(answer.length(), 1, 110, answer)
	for i in 8:
		var lines := PhoneCalls.get_blue_heart_lines(JORRIT, true)
		assert_gt(lines.size(), 1)
		assert_eq(str(lines[0]["who"]), "jorrit", "Jorrit picks up")
		assert_true(_say_no(str(lines[-1]["text"])))
		for line in lines:
			assert_has(["jorrit", "boone"], str(line["who"]))
	assert_true(_say_no(str(PhoneCalls.get_blue_heart_lines(JORRIT, false)[0]["text"])), "the voicemail too")
	var text := FileAccess.get_file_as_string(PhoneCalls.FILE)
	for dash: String in ["–", "—"]:
		assert_false(text.contains(dash))


func test_a_call_outside_a_mission_hears_the_blue_heart() -> void:
	_get_table()["chance"] = 1.0
	PhoneCalls._pick_up(JORRIT, _phone)
	assert_gt(_missions.said.size(), 1)
	assert_true(_say_no(str(_missions.said[-1]["text"])))
	_missions.finish()
	_get_table()["chance"] = 0.0
	PhoneCalls._pick_up(JORRIT, _phone)
	assert_gt(_missions.said.size(), 0)
	for line: Dictionary in _missions.said:
		assert_false(_say_no(str(line["text"])), "1 of 5 times the usual chat")


func test_a_call_during_a_mission_is_the_usual_one() -> void:
	_get_table()["chance"] = 1.0
	_missions.run = MissionRun.new({"id": "x", "steps": [{"type": "goto", "at": "centrum", "text": "Ga"}]})
	PhoneCalls._pick_up(JORRIT, _phone)
	assert_gt(_missions.said.size(), 0)
	for line: Dictionary in _missions.said:
		assert_false(_say_no(str(line["text"])))


func test_a_call_step_is_never_blocked() -> void:
	_get_table()["chance"] = 1.0
	var taken: Array[StringName] = []
	PhoneCalls.handlers.append(func(person: StringName) -> bool:
		taken.append(person)
		return true)
	PhoneCalls._pick_up(JORRIT, _phone)
	assert_eq(taken, [JORRIT] as Array[StringName], "the mission takes the call first")
	assert_true(_missions.said.is_empty(), "and no blue heart is said")


func test_a_message_gets_the_blue_heart_outside_missions_only() -> void:
	var app := _phone.get_app(MessagesApp.ID) as MessagesApp
	_get_table()["chance"] = 1.0
	assert_true(app.write(JORRIT, "how"))
	app.advance(60.0)
	assert_true(_say_no(str(PhoneState.get_thread(JORRIT)[-1]["text"])))
	_missions.run = MissionRun.new({"id": "x", "steps": [{"type": "goto", "at": "centrum", "text": "Ga"}]})
	assert_true(app.write(JORRIT, "how"))
	app.advance(60.0)
	var answer := str(PhoneState.get_thread(JORRIT)[-1]["text"])
	assert_false(_say_no(answer), "during a mission the usual answer: " + answer)
	_missions.run = null
	_get_table()["chance"] = 0.0
	assert_true(app.write(JORRIT, "doing"))
	app.advance(60.0)
	assert_false(_say_no(str(PhoneState.get_thread(JORRIT)[-1]["text"])))
