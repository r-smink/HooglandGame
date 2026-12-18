extends GutTest
## What is on the phone: the talks with their messages, the installed apps and the waypoint, kept in GameState.

var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _count_events(event: StringName) -> int:
	var count := 0
	for seen in _events:
		count += int(seen["event"] == event)
	return count


# Messages

func test_a_message_lands_in_the_talk_with_the_sender() -> void:
	PhoneState.receive(&"colin", "Kom je vissen?")
	PhoneState.send(&"colin", "Ja, tot zo.")
	PhoneState.receive(&"rick", "Schaken?")
	var thread := PhoneState.get_thread(&"colin")
	assert_eq(thread.size(), 2)
	assert_eq(thread[0]["from"], "colin")
	assert_eq(thread[0]["text"], "Kom je vissen?")
	assert_eq(thread[1]["from"], PhoneState.ME, "Oldest first")
	assert_eq(thread[1]["text"], "Ja, tot zo.")
	assert_eq(PhoneState.get_thread(&"rick").size(), 1)
	assert_eq(PhoneState.get_thread(&"roy").size(), 0)


func test_a_message_knows_its_day_and_hour() -> void:
	GameState.extra["day"] = 4
	DayNight.set_hour(14.5)
	PhoneState.receive(&"colin", "Hoi")
	var message := PhoneState.get_thread(&"colin")[0]
	assert_eq(int(message["day"]), 4)
	assert_almost_eq(float(message["hour"]), 14.5, 0.011)


func test_the_newest_talk_comes_first() -> void:
	DayNight.set_hour(9.0)
	PhoneState.receive(&"colin", "Een")
	DayNight.set_hour(10.0)
	PhoneState.receive(&"rick", "Twee")
	assert_eq(PhoneState.get_talks(), [&"rick", &"colin"] as Array[StringName])
	DayNight.set_hour(11.0)
	PhoneState.send(&"colin", "Drie")
	assert_eq(PhoneState.get_talks(), [&"colin", &"rick"] as Array[StringName])
	GameState.extra["day"] = DayNight.get_day() + 1
	DayNight.set_hour(1.0)
	PhoneState.receive(&"rick", "Vier")
	assert_eq(PhoneState.get_talks()[0], &"rick", "A new day beats a later hour")


func test_events_tell_about_messages() -> void:
	PhoneState.receive(&"colin", "Hoi", "greeting")
	PhoneState.send(&"colin", "Hallo")
	assert_eq(_count_events(PhoneState.EVENT_MESSAGE), 1)
	assert_eq(_count_events(PhoneState.EVENT_SENT), 1)
	assert_eq(_events[0]["data"], {"contact": "colin", "text": "Hoi", "tag": "greeting"})
	PhoneState.call_person(&"rick")
	assert_eq(_events[-1]["event"], PhoneState.EVENT_CALLED)
	assert_eq(_events[-1]["data"], {"person": "rick"})


func test_unread_counts_what_came_in_and_was_not_read() -> void:
	assert_eq(PhoneState.get_unread(), 0)
	PhoneState.receive(&"colin", "Een")
	PhoneState.receive(&"colin", "Twee")
	PhoneState.receive(&"rick", "Drie")
	PhoneState.send(&"rick", "Vier")
	assert_eq(PhoneState.get_unread(), 3, "Own messages are read")
	assert_eq(PhoneState.get_unread(&"colin"), 2)
	assert_eq(PhoneState.get_unread(&"rick"), 1)
	assert_eq(PhoneState.get_unread(&"roy"), 0)
	PhoneState.mark_read(&"colin")
	assert_eq(PhoneState.get_unread(&"colin"), 0)
	assert_eq(PhoneState.get_unread(), 1)
	PhoneState.mark_read(&"roy")
	assert_eq(PhoneState.get_unread(), 1)


func test_a_tag_names_a_message() -> void:
	assert_false(PhoneState.has_message("fishing_invite"))
	PhoneState.receive(&"colin", "Kom je vissen?", "fishing_invite")
	PhoneState.send(&"rick", "Ik kom eraan", "chess_answer")
	assert_true(PhoneState.has_message("fishing_invite"))
	assert_true(PhoneState.has_message("chess_answer"), "Sent messages count too")
	assert_false(PhoneState.has_message("other"))
	assert_eq(PhoneState.get_thread(&"colin")[0]["tag"], "fishing_invite")


func test_a_talk_keeps_only_the_newest_messages() -> void:
	for i in PhoneState.MAX_MESSAGES + 5:
		PhoneState.receive(&"colin", "Bericht %d" % i)
	var thread := PhoneState.get_thread(&"colin")
	assert_eq(thread.size(), PhoneState.MAX_MESSAGES)
	assert_eq(thread[0]["text"], "Bericht 5")
	assert_eq(thread[-1]["text"], "Bericht %d" % (PhoneState.MAX_MESSAGES + 4))


func test_messages_survive_a_save_as_json() -> void:
	PhoneState.receive(&"colin", "Hoi", "greeting")
	PhoneState.install_app(&"scanner")
	PhoneState.set_waypoint(Vector3(12.04, 3.0, -40.52))
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.extra))
	GameState.reset()
	GameState.extra.assign(saved as Dictionary)
	assert_eq(PhoneState.get_thread(&"colin").size(), 1)
	assert_eq(PhoneState.get_unread(), 1)
	assert_true(PhoneState.has_message("greeting"))
	assert_true(PhoneState.has_app(&"scanner"))
	assert_almost_eq(PhoneState.get_waypoint().x, 12.0, 0.001)
	assert_almost_eq(PhoneState.get_waypoint().z, -40.5, 0.001)
	PhoneState.mark_read(&"colin")
	assert_eq(PhoneState.get_unread(), 0)


# Apps

func test_an_app_is_installed_once() -> void:
	assert_false(PhoneState.has_app(&"scanner"))
	PhoneState.install_app(&"scanner")
	PhoneState.install_app(&"scanner")
	PhoneState.install_app(&"doors")
	assert_true(PhoneState.has_app(&"scanner"))
	assert_true(PhoneState.has_app(&"doors"))
	assert_false(PhoneState.has_app(&"other"))
	assert_eq(_count_events(PhoneState.EVENT_APP), 2)
	assert_eq(_events[0]["data"], {"app": "scanner"})
	assert_eq((GameState.extra[PhoneState.KEY]["apps"] as Array).size(), 2)


# Waypoint

func test_the_waypoint_lies_on_the_ground() -> void:
	assert_false(PhoneState.has_waypoint())
	assert_false(PhoneState.get_waypoint().is_finite())
	PhoneState.clear_waypoint()
	assert_eq(_count_events(PhoneState.EVENT_WAYPOINT), 0, "Nothing to clear")
	PhoneState.set_waypoint(Vector3(120.26, 7.5, -310.0))
	assert_true(PhoneState.has_waypoint())
	assert_almost_eq(PhoneState.get_waypoint().x, 120.3, 0.001)
	assert_eq(PhoneState.get_waypoint().y, 0.0)
	assert_almost_eq(PhoneState.get_waypoint().z, -310.0, 0.001)
	assert_eq(_events[-1]["data"], {"set": true})
	PhoneState.set_waypoint(Vector3(1.0, 0.0, 2.0))
	assert_almost_eq(PhoneState.get_waypoint().x, 1.0, 0.001, "A new waypoint replaces the old one")
	PhoneState.clear_waypoint()
	assert_false(PhoneState.has_waypoint())
	assert_eq(_events[-1]["data"], {"set": false})
	assert_eq(_count_events(PhoneState.EVENT_WAYPOINT), 3)


# Damaged save data

func test_a_damaged_save_gives_an_empty_phone() -> void:
	for junk: Variant in ["junk", 12, [1, 2], null, {"threads": "x", "apps": 3, "waypoint": "here"},
			{"threads": [], "apps": {}, "waypoint": [1.0]}, {"threads": {"colin": "x", "rick": [3, "y", null]}},
			{"waypoint": ["a", "b"]}, {"waypoint": [1.0, 2.0, 3.0]}]:
		GameState.extra[PhoneState.KEY] = junk
		assert_eq(PhoneState.get_talks().size(), 0, str(junk))
		assert_eq(PhoneState.get_thread(&"colin").size(), 0, str(junk))
		assert_eq(PhoneState.get_thread(&"rick").size(), 0, str(junk))
		assert_eq(PhoneState.get_unread(), 0, str(junk))
		assert_false(PhoneState.has_message("x"), str(junk))
		assert_false(PhoneState.has_app(&"scanner"), str(junk))
		assert_false(PhoneState.has_waypoint(), str(junk))
		PhoneState.mark_read(&"colin")
		PhoneState.clear_waypoint()


func test_a_damaged_phone_works_again_after_use() -> void:
	GameState.extra[PhoneState.KEY] = {"threads": {"colin": "x"}, "apps": "none", "waypoint": 5}
	PhoneState.receive(&"colin", "Hoi")
	PhoneState.install_app(&"scanner")
	PhoneState.set_waypoint(Vector3(3.0, 0.0, 4.0))
	assert_eq(PhoneState.get_thread(&"colin").size(), 1)
	assert_true(PhoneState.has_app(&"scanner"))
	assert_true(PhoneState.has_waypoint())


func test_messages_with_missing_fields_do_not_break_the_phone() -> void:
	GameState.extra[PhoneState.KEY] = {"threads": {"colin": [{"text": "Hoi"}, {"from": "colin", "day": "x", "hour": null}]}}
	assert_eq(PhoneState.get_thread(&"colin").size(), 2)
	assert_eq(PhoneState.get_unread(), 2, "Without the field a message is unread")
	assert_eq(PhoneState.get_talks(), [&"colin"] as Array[StringName])
	assert_false(PhoneState.has_message("x"))
	PhoneState.receive(&"rick", "Nieuw")
	assert_eq(PhoneState.get_talks()[0], &"rick")
