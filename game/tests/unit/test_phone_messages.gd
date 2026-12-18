extends GutTest
## The app Messages: the list of talks, reading, and writing to a friend who answers a moment later.

const SMALL_TALK: String = "res://phone/data/small_talk.json"

var _phone: Phone
var _app: MessagesApp


func before_each() -> void:
	GameState.reset()
	DayNight.set_hour(9.0)
	_phone = Phone.new()
	add_child_autofree(_phone)
	_app = _phone.get_app(MessagesApp.ID) as MessagesApp


func after_each() -> void:
	GameState.reset()


func test_the_app_is_on_the_phone() -> void:
	assert_not_null(_app)
	assert_eq(_app.get_id(), &"messages")
	assert_false(_app.get_title().is_empty())


func test_talks_are_listed_newest_first() -> void:
	PhoneState.receive(&"colin", "Hoi!")
	DayNight.set_hour(10.0)
	PhoneState.receive(&"jurn", "Je fiets is klaar.", "bike_ready")
	DayNight.set_hour(11.0)
	PhoneState.receive(&"toetje", "De patat is klaar.")
	assert_eq(PhoneState.get_talks(), [&"toetje", &"jurn", &"colin"] as Array[StringName])
	_phone.open(MessagesApp.ID)
	var rows := _get_names("Rows")
	assert_eq(rows, PackedStringArray(["Talk_toetje", "Talk_jurn", "Talk_colin"]))
	assert_eq(_app.get_thread_contact(), &"", "The app opens on the list")


func test_the_badge_counts_unread_and_opening_a_talk_reads_it() -> void:
	PhoneState.receive(&"colin", "Hoi!")
	PhoneState.receive(&"colin", "Ben je er nog?")
	PhoneState.receive(&"jurn", "Hallo.")
	assert_eq(_app.get_badge(), 3)
	_phone.open(MessagesApp.ID)
	assert_eq(_app.get_badge(), 3, "The list does not read anything")
	_app.open_thread(&"colin")
	assert_eq(_app.get_thread_contact(), &"colin")
	assert_eq(PhoneState.get_unread(&"colin"), 0)
	assert_eq(_app.get_badge(), 1)
	PhoneState.receive(&"colin", "Mooi.")
	assert_eq(PhoneState.get_unread(&"colin"), 0, "A message in the open talk is read at once")
	PhoneState.receive(&"jurn", "Hallo?")
	assert_eq(_app.get_badge(), 2)


func test_a_talk_shows_bubbles_on_both_sides_oldest_first() -> void:
	PhoneState.receive(&"colin", "Hoi!", "side_quest")
	PhoneState.send(&"colin", "Ha Kale.")
	PhoneState.receive(&"colin", "Kom je langs?")
	_phone.open(MessagesApp.ID)
	_app.open_thread(&"colin")
	var sides := PackedStringArray()
	for line in _app.find_child("Rows", true, false).get_children():
		if line is BoxContainer:
			sides.append(String(line.get_child(0).name))
	assert_eq(sides, PackedStringArray(["Theirs", "Mine", "Theirs"]))
	assert_not_null(_app.find_child("Write", true, false), "The hero can write to a friend")
	assert_true(_app.go_back(), "Back goes to the list first")
	assert_eq(_app.get_thread_contact(), &"")
	assert_false(_app.go_back(), "And then to the home screen")


func test_writing_gives_an_answer_of_that_friend_after_the_delay() -> void:
	watch_signals(EventBus)
	assert_true(_app.write(&"colin", "how"))
	var thread := PhoneState.get_thread(&"colin")
	assert_eq(thread.size(), 1)
	assert_eq(str(thread[0]["from"]), PhoneState.ME)
	assert_eq(str(thread[0]["text"]), "Hoe is het?")
	assert_true(_app.has_pending(&"colin"))
	assert_false(_app.write(&"colin", "doing"), "Not while the friend is typing")
	var seconds: Array = PhoneCalls.get_data()["answer_seconds"]
	_app.advance(float(seconds[0]) - 0.1)
	assert_eq(PhoneState.get_thread(&"colin").size(), 1, "Not before the delay is over")
	_app.advance(float(seconds[1]))
	thread = PhoneState.get_thread(&"colin")
	assert_eq(thread.size(), 2)
	assert_eq(str(thread[1]["from"]), "colin")
	assert_has(_get_answers("how", "colin"), str(thread[1]["text"]))
	assert_false(_app.has_pending(&"colin"))
	assert_eq(PhoneState.get_unread(&"colin"), 1)
	assert_eq(PhoneState.get_talks(), [&"colin"] as Array[StringName], "Nobody else answers")
	assert_signal_emitted_with_parameters(EventBus, "game_event",
			[PhoneState.EVENT_MESSAGE, {"contact": "colin", "text": str(thread[1]["text"]), "tag": ""}])


func test_an_answer_survives_putting_the_phone_away() -> void:
	_phone.open(MessagesApp.ID)
	_app.open_thread(&"jurn")
	assert_true(_app.write(&"jurn", "jurn_bike"))
	_phone.close()
	_app.advance(60.0)
	var thread := PhoneState.get_thread(&"jurn")
	assert_eq(thread.size(), 2)
	assert_has(_get_answers("jurn_bike", "jurn"), str(thread[1]["text"]))
	assert_eq(_app.get_badge(), 1)


func test_the_hero_writes_to_friends_only() -> void:
	for nobody: StringName in [&"hanna", &"hugo", &"ali", &"toetje", &""]:
		assert_false(_app.can_write(nobody), String(nobody))
		assert_false(_app.write(nobody, "how"), String(nobody))
	assert_false(_app.write(&"colin", "no_such_message"))
	GameState.hero = &"colin"
	assert_false(_app.write(&"colin", "how"), "Not to himself")
	assert_true(PhoneState.get_talks().is_empty())
	PhoneState.receive(&"toetje", "Je bestelling staat klaar.")
	_phone.open(MessagesApp.ID)
	_app.open_thread(&"toetje")
	assert_null(_app.find_child("Write", true, false), "A shop gets no answer button")


func test_the_choices_fit_the_hour_and_the_friend() -> void:
	var count := int(PhoneCalls.get_data()["choices"])
	for contact in ContactsApp.get_contacts():
		for hour: float in [3.0, 9.0, 13.0, 16.0, 20.0, 23.5]:
			var choices := _app.pick_choices(contact, hour)
			assert_between(choices.size(), 2, count, "%s at %s" % [contact, hour])
			var ids: Dictionary[String, bool] = {}
			for choice in choices:
				ids[str(choice["id"])] = true
				if choice.has("hours"):
					assert_true(PhoneCalls.is_in_hours(hour, choice["hours"]), "%s at %s" % [choice["id"], hour])
				if choice.has("only"):
					assert_has(choice["only"], String(contact))
				assert_false(_get_answers(str(choice["id"]), String(contact)).is_empty(),
						"%s has no answer of %s" % [choice["id"], contact])
			assert_eq(ids.size(), choices.size(), "No message twice")
	assert_eq(str(_app.pick_choices(&"colin", 9.0)[0]["id"]), "colin_help", "The own message of a friend comes first")


func test_the_small_talk_is_clean() -> void:
	var text := FileAccess.get_file_as_string(SMALL_TALK)
	for dash: String in ["\u2013", "\u2014"]:
		assert_false(text.contains(dash), "No long dashes")
	var friends := ContactsApp.get_friends()
	var ids: Dictionary[String, bool] = {}
	for message in _app.get_messages():
		assert_false(ids.has(str(message["id"])), "Double id %s" % message["id"])
		ids[str(message["id"])] = true
		for who: String in message["answers"]:
			assert_true(who == "general" or friends.has(StringName(who)), "%s answers %s" % [who, message["id"]])
			for answer: String in message["answers"][who]:
				assert_between(answer.length(), 1, 110, answer)
		for who: String in message.get("only", []):
			assert_true(friends.has(StringName(who)), who)
	for table: String in ["calls", "voicemail"]:
		for who: String in PhoneCalls.get_data()[table]:
			assert_true(who == "general" or friends.has(StringName(who)), "%s in %s" % [who, table])


func test_day_and_hour_of_a_message() -> void:
	GameState.extra[DayNight.DAY_KEY] = 5
	assert_eq(MessagesApp.get_hour_text(9.5), "09:30")
	assert_eq(MessagesApp.get_hour_text(23.99), "23:59")
	assert_eq(MessagesApp.get_day_text(5), "")
	assert_false(MessagesApp.get_day_text(4).is_empty())
	var date := DayNight.get_date_at(2)
	assert_eq(MessagesApp.get_day_text(2), "%d-%d" % [date["day"], date["month"]])


func _get_names(parent: String) -> PackedStringArray:
	var names := PackedStringArray()
	for child in _app.find_child(parent, true, false).get_children():
		if not child.is_queued_for_deletion():
			names.append(String(child.name))
	return names


## Every answer that somebody can give to a message.
func _get_answers(message_id: String, who: String) -> Array:
	var answers: Array = []
	for message in _app.get_messages():
		if str(message["id"]) == message_id:
			answers.append_array(message["answers"].get(who, []))
			if answers.size() < 2:
				answers.append_array(message["answers"].get("general", []))
	return answers
