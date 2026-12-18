extends GutTest
## The app Contacts and calling: who is in the list, the two buttons, and who answers a call.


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
var _app: ContactsApp
var _taken: Array[StringName] = []


func before_each() -> void:
	GameState.reset()
	DayNight.set_hour(14.0)
	PhoneCalls.handlers.clear()
	_taken.clear()
	_missions = autofree(FakeMissions.new())
	_parts = autofree(GameParts.new())
	_parts.missions = _missions
	_phone = Phone.new()
	_phone.setup(_parts)
	add_child_autofree(_phone)
	_app = _phone.get_app(ContactsApp.ID) as ContactsApp


func after_each() -> void:
	PhoneCalls.handlers.clear()
	if _missions.is_talking():
		_missions.finish()
	GameState.reset()


func test_the_friends_are_the_adults() -> void:
	var contacts := ContactsApp.get_contacts()
	# The 14 adult friends without the hero, who is the default hero Jorrit here.
	assert_eq(contacts.size(), 13)
	assert_does_not_have(contacts, Cast.DEFAULT_HERO)
	assert_eq(contacts[0], &"colin", "The friend who helps most is on top")
	var people := PeopleManager.load_people()
	for contact in contacts:
		assert_eq(str(people[contact].get("kind", "")), "adult", String(contact))
		assert_true(ContactsApp.is_contact(contact))
	for child: StringName in [&"hanna", &"hugo"]:
		assert_does_not_have(contacts, child)
		assert_false(ContactsApp.is_contact(child))
	for stranger: StringName in [&"ali", &"robert", &"boone", &"henk", &""]:
		assert_false(ContactsApp.is_contact(stranger), String(stranger))


func test_the_hero_is_not_his_own_contact() -> void:
	for hero in [&"rick", &"colin", &"jurn"] as Array[StringName]:
		GameState.hero = hero
		var contacts := ContactsApp.get_contacts()
		assert_does_not_have(contacts, hero)
		assert_false(ContactsApp.is_contact(hero))
		assert_eq(contacts.size(), 13)
		assert_does_not_have(contacts, &"hanna")
	GameState.hero = &"colin"
	_phone.open(ContactsApp.ID)
	assert_null(_app.find_child("Contact_colin", true, false))
	assert_not_null(_app.find_child("Contact_cherly", true, false))


func test_every_friend_has_a_name_and_a_street_without_a_number() -> void:
	_phone.open(ContactsApp.ID)
	assert_null(_app.find_child("Contact_hanna", true, false))
	assert_null(_app.find_child("Contact_hugo", true, false))
	var digits := RegEx.create_from_string("\\d")
	var people := PeopleManager.load_people()
	for contact in ContactsApp.get_contacts():
		var row := _app.find_child("Contact_" + contact, true, false)
		assert_not_null(row, String(contact))
		if row == null:
			continue
		var shown := (row.find_child("Name", true, false) as Label).text
		var details := (row.find_child("Details", true, false) as Label).text
		assert_false(shown.is_empty())
		assert_false(ContactsApp.get_street(contact).is_empty(), "%s has no street" % contact)
		assert_string_contains(details, ContactsApp.get_street(contact))
		assert_null(digits.search(shown + details), "%s: %s" % [shown, details])
		var nickname := str(people[contact].get("nickname", ""))
		if not nickname.is_empty():
			assert_eq(shown, nickname)
			assert_string_contains(details, str(people[contact]["name"]))
	assert_eq(ContactsApp.get_display_name(_phone, &"colin"), "Kale")
	assert_eq(ContactsApp.get_display_name(_phone, &"rosan"), "Rosan")
	assert_eq(ContactsApp.get_street(&"colin"), "Waterschorpioen")


func test_the_message_button_opens_the_talk() -> void:
	_phone.open(ContactsApp.ID)
	assert_false(_app.message_contact(&"hanna"))
	assert_eq(_phone.get_current_app(), ContactsApp.ID)
	(_app.find_child("Contact_jurn", true, false).find_child("Message", true, false) as Button).pressed.emit()
	assert_eq(_phone.get_current_app(), MessagesApp.ID)
	assert_eq((_phone.get_app(MessagesApp.ID) as MessagesApp).get_thread_contact(), &"jurn")


func test_a_handler_takes_a_call_over() -> void:
	watch_signals(EventBus)
	PhoneCalls.handlers.append(func(_person: StringName) -> bool: return false)
	PhoneCalls.handlers.append(_take_colin)
	PhoneCalls.call_person(&"colin", null)
	assert_eq(_taken, [&"colin"] as Array[StringName])
	assert_signal_emitted_with_parameters(EventBus, "game_event", [PhoneState.EVENT_CALLED, {"person": "colin"}])
	assert_false(PhoneCalls.is_calling(), "The handler says the rest itself")
	_phone.open(ContactsApp.ID)
	assert_true(_app.call_contact(&"colin"))
	assert_true(PhoneCalls.is_calling(), "It rings first")
	assert_eq(PhoneCalls.get_person(), &"colin")
	assert_eq(_taken.size(), 1)
	await wait_seconds(float(PhoneCalls.get_data()["ring_seconds"]) + 0.3)
	assert_eq(_taken, [&"colin", &"colin"] as Array[StringName])
	assert_true(_missions.said.is_empty(), "No lines of our own")
	assert_false(PhoneCalls.is_calling())


func test_a_call_that_nobody_takes_over_plays_the_lines_of_the_friend() -> void:
	PhoneCalls.handlers.append(_take_colin)
	_phone.open(ContactsApp.ID)
	(_app.find_child("Contact_jurn", true, false).find_child("Call", true, false) as Button).pressed.emit()
	assert_true(PhoneCalls.is_calling())
	assert_false(_app.call_contact(&"roy"), "One call at a time")
	assert_false(_app.call_contact(&"hanna"))
	assert_true(_missions.said.is_empty(), "It rings first")
	await wait_seconds(float(PhoneCalls.get_data()["ring_seconds"]) + 0.3)
	assert_true(_taken.is_empty())
	assert_false(_phone.is_open(), "The phone goes to the ear")
	assert_gt(_missions.said.size(), 0)
	for line: Dictionary in _missions.said:
		assert_has(["jurn", "boone"], str(line["who"]))
		assert_false(str(line["text"]).is_empty())
	assert_eq(str(_missions.said[0]["who"]), "jurn", "The friend picks up")
	assert_true(PhoneCalls.is_calling(), "Until the last line")
	_missions.finish()
	assert_false(PhoneCalls.is_calling())
	assert_eq(PhoneCalls.get_person(), &"")


func test_at_night_the_voicemail_answers_but_colin_picks_up() -> void:
	for hour: float in [23.5, 2.0, 6.5]:
		assert_false(PhoneCalls.picks_up(&"jurn", hour), str(hour))
		assert_true(PhoneCalls.picks_up(&"colin", hour), str(hour))
	var voicemail := PhoneCalls.get_call_lines(&"jurn", false)
	assert_eq(voicemail.size(), 1)
	assert_eq(str(voicemail[0]["who"]), "jurn")
	assert_string_contains(str(voicemail[0]["text"]), "voicemail")
	DayNight.set_hour(2.0)
	PhoneCalls.call_person(&"roy", null)
	assert_false(PhoneCalls.is_calling(), "Without a phone nothing is said")
	_phone.open(ContactsApp.ID)
	assert_true(_app.call_contact(&"roy"))
	await wait_seconds(float(PhoneCalls.get_data()["ring_seconds"]) + 0.3)
	assert_eq(_missions.said.size(), 1)
	assert_eq(str(_missions.said[0]["who"]), "roy")


func test_every_friend_has_lines_for_a_call() -> void:
	for contact in ContactsApp.get_contacts():
		for i in 4:
			var lines := PhoneCalls.get_call_lines(contact, true)
			assert_gt(lines.size(), 1, String(contact))
			assert_eq(str(lines[0]["who"]), String(contact), "%s picks up" % contact)
			for line in lines:
				assert_has([String(contact), "boone"], str(line["who"]))
		assert_eq(PhoneCalls.get_call_lines(contact, false).size(), 1)
	assert_gt(PhoneCalls.get_ring().data.size(), 1000)


func _take_colin(person: StringName) -> bool:
	if person != &"colin":
		return false
	_taken.append(person)
	return true
