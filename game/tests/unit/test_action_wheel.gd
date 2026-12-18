extends GutTest
## The round action menu: which entries it shows, how a direction picks one, and that choosing sends the action.

var _wheel: ActionWheel = null
var _seen: Array[StringName] = []


func before_each() -> void:
	_seen.clear()
	_wheel = ActionWheel.new()
	_wheel.needs_mouse = false
	add_child_autofree(_wheel)


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in [&"eat", &"phone", &"smoke"]:
		if event.is_action_pressed(action):
			_seen.append(action)


func test_every_entry_has_an_action_and_a_dutch_label() -> void:
	var entries: Array = ActionWheel.load_data().get("entries", [])
	assert_gt(entries.size(), 5)
	var ids: Array[String] = []
	for entry: Dictionary in entries:
		var id := str(entry.get("id", ""))
		assert_false(ids.has(id), "%s is listed once" % id)
		ids.append(id)
		assert_true(InputMap.has_action(str(entry.get("action", ""))), "%s has a known action" % id)
		var label := str(entry.get("label", ""))
		assert_ne(tr(label), label, "%s has a Dutch text" % label)
		assert_true(str(entry.get("when", "")) in ["any", "foot", "vehicle", "motor", "bike"])
	assert_true(InputMap.has_action(ActionWheel.ACTION))


func test_on_foot_the_menu_shows_no_vehicle_entries() -> void:
	var ids := _ids_of(_wheel.get_entries())
	assert_true(ids.has("eat") and ids.has("weapon") and ids.has("phone") and ids.has("smoke"))
	assert_false(ids.has("refuel") or ids.has("upright") or ids.has("bell"))
	assert_lte(ids.size(), 8, "A wheel with more than eight slices is hard to read")


func test_up_is_the_first_slice_and_they_go_clockwise() -> void:
	assert_eq(ActionWheel.get_slice(Vector2.UP, 8), 0)
	assert_eq(ActionWheel.get_slice(Vector2.RIGHT, 8), 2)
	assert_eq(ActionWheel.get_slice(Vector2.DOWN, 8), 4)
	assert_eq(ActionWheel.get_slice(Vector2.LEFT, 8), 6)
	assert_eq(ActionWheel.get_slice(Vector2(-0.05, -1.0), 8), 0, "Just left of straight up is still the first slice")
	for count: int in [3, 5, 8]:
		for index: int in count:
			assert_eq(ActionWheel.get_slice(ActionWheel.get_direction(index, count), count), index)
	assert_eq(ActionWheel.get_slice(Vector2.UP, 0), ActionWheel.NONE)


func test_it_opens_and_closes_and_frees_the_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Without a window the mouse cannot be captured, so compare with what the engine made of it.
	var before := Input.mouse_mode
	watch_signals(_wheel)
	assert_true(_wheel.open())
	assert_true(_wheel.is_open())
	assert_false(_wheel.open(), "It is open already")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)
	assert_signal_emitted(_wheel, "opened")
	_wheel.close()
	assert_false(_wheel.is_open())
	assert_eq(Input.mouse_mode, before)
	assert_signal_emitted(_wheel, "closed")


func test_pointing_picks_a_slice_outside_the_dead_zone() -> void:
	_wheel.open()
	var ids := _wheel.get_shown_ids()
	_wheel.point_at(Vector2(0.0, -10.0), 40.0)
	assert_eq(_wheel.get_picked(), &"", "Inside the dead zone nothing is picked")
	_wheel.point_at(Vector2(0.0, -100.0), 40.0)
	assert_eq(_wheel.get_picked(), ids[0])
	_wheel.point_at(ActionWheel.get_direction(3, ids.size()) * 100.0, 40.0)
	assert_eq(_wheel.get_picked(), ids[3])


func test_choosing_sends_the_action_of_the_entry() -> void:
	_wheel.open()
	watch_signals(_wheel)
	assert_true(_wheel.pick(&"phone"))
	assert_true(_wheel.choose())
	assert_false(_wheel.is_open())
	assert_signal_emitted_with_parameters(_wheel, "chosen", [&"phone"])
	await wait_process_frames(4)
	assert_eq(_seen, [&"phone"] as Array[StringName])
	assert_false(Input.is_action_pressed("phone"), "The action is let go again")


func test_choosing_nothing_only_closes() -> void:
	_wheel.open()
	assert_false(_wheel.choose())
	assert_false(_wheel.is_open())
	await wait_process_frames(3)
	assert_eq(_seen.size(), 0)


func test_a_blocker_keeps_it_away_and_closes_it() -> void:
	var is_blocked := [true]
	_wheel.blockers.append(func() -> bool: return is_blocked[0])
	assert_false(_wheel.open())
	is_blocked[0] = false
	assert_true(_wheel.open())
	is_blocked[0] = true
	await wait_process_frames(2)
	assert_false(_wheel.is_open())


func test_the_key_opens_it_and_a_hold_chooses_on_release() -> void:
	_press(true)
	await wait_process_frames(2)
	assert_true(_wheel.is_open())
	_wheel.pick(&"eat")
	await wait_seconds(_wheel.get_number("hold_seconds") + 0.15)
	_press(false)
	await wait_process_frames(4)
	assert_false(_wheel.is_open())
	assert_eq(_seen, [&"eat"] as Array[StringName])


func test_a_tap_leaves_it_open_and_escape_closes_it() -> void:
	_press(true)
	await wait_process_frames(1)
	_press(false)
	await wait_process_frames(2)
	assert_true(_wheel.is_open(), "A tap leaves the menu open")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await wait_process_frames(2)
	assert_false(_wheel.is_open())
	assert_eq(_seen.size(), 0)


func _press(is_down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = is_down
	Input.parse_input_event(key)


func _ids_of(entries: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for entry in entries:
		ids.append(str(entry.get("id", "")))
	return ids
