extends GutTest
## The phone itself: taking it out and putting it away, the home screen with the icons, the back button, the
## notifications and the part that announces messages.

const APP_A: StringName = &"test_alpha"
const APP_B: StringName = &"test_beta"


class FakeApp:
	extends PhoneApp

	var id: StringName = &""
	var installed: bool = true
	var badge: int = 0
	## How many times go_back() is used by the app itself.
	var own_backs: int = 0
	var calls: PackedStringArray = []

	func _init(app_id: StringName = &"") -> void:
		id = app_id

	func get_id() -> StringName:
		return id

	func get_title() -> String:
		return String(id).capitalize()

	func is_installed() -> bool:
		return installed

	func get_badge() -> int:
		return badge

	func opened() -> void:
		calls.append("opened")

	func closed() -> void:
		calls.append("closed")

	func go_back() -> bool:
		calls.append("back")
		own_backs -= 1
		return own_backs >= 0


var _phone: Phone = null
var _alpha: FakeApp = null
var _beta: FakeApp = null


func before_each() -> void:
	GameState.reset()
	get_tree().paused = false
	_phone = Phone.new()
	add_child_autofree(_phone)
	_alpha = FakeApp.new(APP_A)
	_beta = FakeApp.new(APP_B)
	_phone.add_app(_alpha)
	_phone.add_app(_beta)


func after_each() -> void:
	get_tree().paused = false
	GameState.reset()


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_phone._input(event)


# Taking it out and putting it away

func test_the_phone_opens_on_the_home_screen_and_closes() -> void:
	watch_signals(_phone)
	assert_false(_phone.is_open())
	assert_true(_phone.open())
	assert_true(_phone.is_open())
	assert_eq(_phone.get_current_app(), &"")
	assert_signal_emit_count(_phone, "opened", 1)
	assert_true(_phone.open(), "Opening twice is fine")
	assert_signal_emit_count(_phone, "opened", 1)
	_phone.close()
	assert_false(_phone.is_open())
	assert_signal_emit_count(_phone, "closed", 1)
	_phone.close()
	assert_signal_emit_count(_phone, "closed", 1)


func test_the_game_is_not_paused_and_the_mouse_comes_back() -> void:
	var mouse_before := Input.mouse_mode
	_phone.open()
	assert_false(get_tree().paused)
	_phone.close()
	assert_eq(Input.mouse_mode, mouse_before)


func test_the_hero_does_not_walk_while_the_phone_is_out() -> void:
	var events_before := InputMap.action_get_events(&"move_forward").size()
	assert_gt(events_before, 0)
	Input.action_press(&"move_forward")
	_phone.open()
	assert_false(Input.is_action_pressed(&"move_forward"), "A held key is let go")
	assert_eq(InputMap.action_get_events(&"move_forward").size(), 0)
	assert_eq(InputMap.action_get_events(&"vehicle_accelerate").size(), 0)
	assert_eq(InputMap.action_get_events(&"interact").size(), 0)
	assert_gt(InputMap.action_get_events(Phone.ACTION).size(), 0)
	assert_gt(InputMap.action_get_events(&"release_mouse").size(), 0)
	assert_gt(InputMap.action_get_events(&"ui_accept").size(), 0, "Menus keep their keys")
	_phone.close()
	assert_eq(InputMap.action_get_events(&"move_forward").size(), events_before)
	assert_gt(InputMap.action_get_events(&"interact").size(), 0)


func test_a_freed_phone_gives_the_keys_back() -> void:
	var events_before := InputMap.action_get_events(&"jump").size()
	var other := Phone.new()
	add_child(other)
	other.open()
	assert_eq(InputMap.action_get_events(&"jump").size(), 0)
	other.free()
	assert_eq(InputMap.action_get_events(&"jump").size(), events_before)


func test_the_phone_stays_away_while_the_hero_cannot_use_it() -> void:
	get_tree().paused = true
	assert_false(_phone.can_open())
	assert_false(_phone.open(), "A menu is open")
	assert_false(_phone.is_open())
	get_tree().paused = false
	var is_busy: Array[bool] = [true]
	_phone.blockers.append(func() -> bool: return is_busy[0])
	assert_false(_phone.open(APP_A), "A blocker says no")
	assert_false(_phone.is_open())
	assert_eq(_alpha.calls.size(), 0)
	is_busy[0] = false
	assert_true(_phone.open())


func test_the_phone_goes_away_when_the_hero_cannot_use_it_any_more() -> void:
	var is_busy: Array[bool] = [false]
	_phone.blockers.append(func() -> bool: return is_busy[0])
	_phone.open()
	_phone._process(0.016)
	assert_true(_phone.is_open())
	is_busy[0] = true
	_phone._process(0.016)
	assert_false(_phone.is_open())


func test_the_phone_is_found_from_anywhere() -> void:
	assert_eq(Phone.find(self), _phone)
	assert_eq(Phone.get_key_text(), "P")


# Apps

func test_apps_are_listed_and_get_the_screen() -> void:
	assert_has(_phone.get_app_ids(), APP_A)
	assert_has(_phone.get_app_ids(), APP_B)
	assert_eq(_phone.get_app(APP_A), _alpha)
	assert_null(_phone.get_app(&"nothing"))
	assert_eq(_alpha.phone, _phone)
	assert_eq(_alpha.size, Phone.SCREEN_SIZE)
	assert_false(_alpha.visible)
	var count := _phone.get_app_ids().size()
	var twin := FakeApp.new(APP_A)
	_phone.add_app(twin)
	twin.free()
	_phone.add_app(null)
	assert_eq(_phone.get_app_ids().size(), count, "No app twice, no empty app")


func test_an_app_without_an_id_is_not_added() -> void:
	var count := _phone.get_app_ids().size()
	var nameless := FakeApp.new()
	_phone.add_app(nameless)
	nameless.free()
	assert_eq(_phone.get_app_ids().size(), count)


func test_only_installed_apps_have_an_icon() -> void:
	_beta.installed = false
	assert_has(_phone.get_shown_apps(), APP_A)
	assert_does_not_have(_phone.get_shown_apps(), APP_B)
	assert_has(_phone.get_app_ids(), APP_B, "It is still an app of the phone")
	_phone.open()
	_phone.show_app(APP_B)
	assert_eq(_phone.get_current_app(), &"", "An app that is not installed does not open")
	assert_false(_beta.visible)
	_beta.installed = true
	assert_has(_phone.get_shown_apps(), APP_B)
	assert_lt(_phone.get_shown_apps().find(APP_A), _phone.get_shown_apps().find(APP_B), "In the order they were added")


func test_the_icon_shows_the_badge() -> void:
	var icon := _phone._frame.get_icon(APP_A)
	assert_not_null(icon)
	assert_eq(icon.get_badge(), 0)
	_alpha.badge = 3
	_phone.refresh()
	assert_eq(icon.get_badge(), 3)
	_alpha.badge = 0
	_phone.open()
	_phone.tick(Phone.SETTINGS.refresh_seconds + 0.01)
	assert_eq(icon.get_badge(), 0, "The open phone reads the badges by itself")


func test_pressing_an_icon_opens_the_app() -> void:
	_phone.open()
	_phone._frame.get_icon(APP_B).pressed.emit()
	assert_eq(_phone.get_current_app(), APP_B)


func test_show_app_and_back() -> void:
	watch_signals(_phone)
	assert_true(_phone.open(APP_A))
	assert_eq(_phone.get_current_app(), APP_A)
	assert_true(_alpha.visible)
	assert_eq(_alpha.calls, PackedStringArray(["opened"]))
	assert_signal_emitted_with_parameters(_phone, "app_shown", [APP_A])
	_phone.show_app(APP_B)
	assert_eq(_phone.get_current_app(), APP_B)
	assert_false(_alpha.visible)
	assert_true(_beta.visible)
	assert_eq(_alpha.calls, PackedStringArray(["opened", "closed"]))
	_phone.go_back()
	assert_eq(_phone.get_current_app(), &"", "Back goes home")
	assert_false(_beta.visible)
	assert_eq(_beta.calls, PackedStringArray(["opened", "back", "closed"]))
	assert_true(_phone.is_open())
	_phone.go_back()
	assert_false(_phone.is_open(), "Back on the home screen puts the phone away")


func test_an_app_may_use_the_back_button_itself() -> void:
	_phone.open(APP_A)
	_alpha.own_backs = 1
	_phone.go_back()
	assert_eq(_phone.get_current_app(), APP_A)
	_phone.go_back()
	assert_eq(_phone.get_current_app(), &"")


func test_closing_tells_the_app() -> void:
	_phone.open(APP_A)
	_phone.close()
	assert_eq(_alpha.calls, PackedStringArray(["opened", "closed"]))
	assert_false(_alpha.visible)
	assert_eq(_phone.get_current_app(), &"")
	_phone.open()
	assert_eq(_phone.get_current_app(), &"", "It comes back on the home screen")


func test_the_buttons_of_the_bar() -> void:
	_phone.open(APP_A)
	_phone._frame.get_back_button().pressed.emit()
	assert_eq(_phone.get_current_app(), &"")
	_phone.show_app(APP_B)
	_phone._frame.get_home_button().pressed.emit()
	assert_eq(_phone.get_current_app(), &"")
	assert_true(_phone.is_open())


# Keys

func test_escape_and_the_phone_key_put_it_away() -> void:
	_phone.open(APP_A)
	_press(&"release_mouse")
	assert_false(_phone.is_open())
	_phone.open(APP_A)
	_press(Phone.ACTION)
	assert_false(_phone.is_open())


func test_cancel_goes_back() -> void:
	_phone.open(APP_A)
	_press(&"ui_cancel")
	assert_true(_phone.is_open())
	assert_eq(_phone.get_current_app(), &"")
	_press(&"ui_cancel")
	assert_false(_phone.is_open())


func test_the_phone_key_takes_it_out() -> void:
	_phone.needs_mouse = false
	var event := InputEventAction.new()
	event.action = Phone.ACTION
	event.pressed = true
	_phone._unhandled_input(event)
	assert_true(_phone.is_open())


func test_focus_is_on_an_icon_so_keys_and_controller_work() -> void:
	_phone.open()
	var focused := get_viewport().gui_get_focus_owner()
	assert_eq(focused, _phone._frame.get_icon(_phone.get_shown_apps()[0]))
	_phone.open(APP_A)
	await wait_process_frames(2)
	assert_eq(get_viewport().gui_get_focus_owner(), _phone._frame.get_back_button(), "An app without buttons leaves back")
	_phone.go_back()
	assert_eq(get_viewport().gui_get_focus_owner(), _phone._frame.get_icon(APP_A), "Back on the icon it came from")
	_phone.close()
	assert_null(get_viewport().gui_get_focus_owner())


# Notifications

func test_notifications_wait_for_each_other() -> void:
	watch_signals(_phone)
	assert_eq(_phone.get_notice_count(), 0)
	assert_eq(_phone.get_notice(), {})
	_phone.notify("Colin", "Een")
	_phone.notify("Rick", "Twee", APP_A)
	_phone.notify("Roy", "Drie")
	assert_eq(_phone.get_notice_count(), 3)
	assert_eq(_phone.get_notice(), {"title": "Colin", "text": "Een", "app": &""})
	assert_signal_emit_count(_phone, "notice_shown", 1)
	_phone.tick(Phone.SETTINGS.banner_seconds * 0.5)
	assert_eq(_phone.get_notice()["title"], "Colin")
	_phone.tick(Phone.SETTINGS.banner_seconds * 0.5 + 0.01)
	assert_eq(_phone.get_notice()["title"], "Rick")
	assert_eq(_phone.get_notice_count(), 2)
	_phone.tick(Phone.SETTINGS.banner_seconds + 0.01)
	assert_eq(_phone.get_notice()["title"], "Roy")
	_phone.tick(Phone.SETTINGS.banner_seconds + 0.01)
	assert_eq(_phone.get_notice_count(), 0)
	assert_eq(_phone.get_notice(), {})
	assert_signal_emit_count(_phone, "notice_shown", 3)


func test_too_many_notifications_drop_the_oldest() -> void:
	for i in Phone.SETTINGS.max_waiting + 4:
		_phone.notify("Colin", str(i))
	assert_eq(_phone.get_notice_count(), Phone.SETTINGS.max_waiting + 1)
	assert_eq(_phone.get_notice()["text"], "0")
	_phone.tick(Phone.SETTINGS.banner_seconds + 0.01)
	assert_eq(_phone.get_notice()["text"], "4")


func test_taking_the_phone_out_after_a_notification_opens_its_app() -> void:
	_phone.notify("Colin", "Kom je?", APP_B)
	_phone.tick(1.0)
	assert_true(_phone.open())
	assert_eq(_phone.get_current_app(), APP_B)
	assert_eq(_phone.get_notice(), {}, "The banner is answered")
	_phone.close()
	_phone.open()
	assert_eq(_phone.get_current_app(), &"", "Only once")


func test_a_notification_of_long_ago_opens_the_home_screen() -> void:
	_phone.notify("Colin", "Kom je?", APP_B)
	_phone.tick(Phone.SETTINGS.answer_seconds + 0.1)
	_phone.open()
	assert_eq(_phone.get_current_app(), &"")


func test_an_asked_app_beats_the_notification() -> void:
	_phone.notify("Colin", "Kom je?", APP_B)
	_phone.open(APP_A)
	assert_eq(_phone.get_current_app(), APP_A)


func test_no_banner_about_the_app_on_screen() -> void:
	_phone.open(APP_A)
	_phone.notify("Colin", "Een", APP_A)
	assert_eq(_phone.get_notice(), {})
	_phone.notify("Colin", "Twee", APP_B)
	assert_eq(_phone.get_notice()["text"], "Twee")


func test_the_mark_at_the_edge_counts_unread_messages() -> void:
	_phone.refresh()
	assert_eq(_phone.get_mark_count(), 0)
	PhoneState.receive(&"colin", "Een")
	PhoneState.receive(&"rick", "Twee")
	_phone.tick(Phone.SETTINGS.refresh_seconds + 0.01)
	assert_eq(_phone.get_mark_count(), 2)
	_phone.open()
	assert_eq(_phone.get_mark_count(), 0, "Hidden while the phone is out")
	PhoneState.mark_read(&"colin")
	_phone.close()
	assert_eq(_phone.get_mark_count(), 1)
	PhoneState.mark_read(&"rick")
	_phone.refresh()
	assert_eq(_phone.get_mark_count(), 0)


# The inbox

func _add_inbox() -> PhoneInbox:
	var inbox := PhoneInbox.new()
	inbox.setup(null)
	add_child_autofree(inbox)
	return inbox


func test_a_message_gives_a_banner_with_the_sender() -> void:
	_add_inbox()
	PhoneState.receive(&"colin", "Kom je vissen bij de plas?")
	var notice := _phone.get_notice()
	assert_eq(notice["title"], "Colin", "Without the people of the game the id is the name")
	assert_eq(notice["text"], "Kom je vissen bij de plas?")
	assert_eq(notice["app"], PhoneInbox.MESSAGES_APP)
	PhoneState.send(&"colin", "Ja")
	assert_eq(_phone.get_notice_count(), 1, "Own messages give no banner")


func test_a_new_app_gives_a_banner_and_an_icon() -> void:
	_add_inbox()
	_beta.installed = false
	assert_does_not_have(_phone.get_shown_apps(), APP_B)
	_beta.installed = true
	PhoneState.install_app(APP_B)
	assert_eq(_phone.get_notice()["app"], APP_B)
	assert_string_contains(str(_phone.get_notice()["text"]), "Test Beta")
	assert_true(_phone._frame.get_icon(APP_B).visible)
	_phone.open()
	assert_eq(_phone.get_current_app(), APP_B)


func test_the_hint_about_the_key_comes_once() -> void:
	var inbox := _add_inbox()
	assert_false(PhoneInbox.has_seen_hint())
	assert_true(inbox.show_hint())
	assert_eq(_phone.get_notice_count(), 1)
	assert_string_contains(str(_phone.get_notice()["text"]), "P")
	assert_true(PhoneInbox.has_seen_hint())
	assert_false(inbox.show_hint())
	assert_eq(_phone.get_notice_count(), 1)
	GameState.extra[PhoneState.KEY] = "junk"
	assert_false(PhoneInbox.has_seen_hint())


func test_a_preview_is_one_short_line() -> void:
	assert_eq(PhoneInbox.get_preview("Hoi", 20), "Hoi")
	assert_eq(PhoneInbox.get_preview("Hoi\nik ben het", 20), "Hoi ik ben het")
	assert_eq(PhoneInbox.get_preview("Kom je vanavond vissen bij de plas?", 20), "Kom je vanavond...")
	assert_eq(PhoneInbox.get_preview("Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", 10), "Aaaaaaaaaa...")


# Texts and data

func test_the_texts_of_the_phone_are_translated() -> void:
	for key: String in ["PHONE_HINT_TITLE", "PHONE_HINT", "PHONE_APP_INSTALLED_TITLE", "PHONE_APP_INSTALLED", "PHONE_BACK", "PHONE_HOME"]:
		assert_ne(tr(key), key, key)
	assert_string_contains(tr("PHONE_HINT"), "%s")
	assert_string_contains(tr("PHONE_APP_INSTALLED"), "%s")


func test_the_phone_fits_on_the_screen() -> void:
	var device := PhoneFrame.get_device_size()
	assert_lt(device.y, 720.0, "Also in a window of 1280 by 720 without scaling")
	assert_eq(_phone._screen.size, Phone.SCREEN_SIZE)
	_phone.open()
	await wait_seconds(Phone.SETTINGS.slide_seconds + 0.2)
	var view := get_viewport().get_visible_rect().size
	var frame := _phone._frame
	assert_true(frame.visible)
	assert_lte(frame.position.x + device.x * frame.scale.x, view.x)
	assert_lte(frame.position.y + device.y * frame.scale.y, view.y)
	assert_gte(frame.position.y, 0.0)
	_phone.close()
	await wait_seconds(Phone.SETTINGS.slide_seconds + 0.2)
	assert_false(frame.visible, "Slid away")


func test_the_sounds_are_short() -> void:
	assert_between(PhoneSounds.get_ping().get_length(), 0.2, 1.5)
	assert_between(PhoneSounds.get_tick().get_length(), 0.05, 0.5)
	assert_eq(PhoneSounds.get_ping(), PhoneSounds.get_ping(), "Made once")
