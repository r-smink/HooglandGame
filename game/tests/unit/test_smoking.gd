extends GutTest
## Smoking: the pack, where and when it can be done, and what it does to stamina and health.

const TICKS: int = 60

var _player: Player
var _smoking: Smoking
var _messages: Array[String] = []
var _events: Array[StringName] = []
var _is_inside: bool = false
var _is_talking: bool = false


func before_each() -> void:
	GameState.reset()
	PriceList.reload()
	_messages.clear()
	_events.clear()
	_is_inside = false
	_is_talking = false
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = Vector3(0, 0.1, 0)
	add_child_autofree(_player)
	_smoking = Smoking.new()
	_smoking.setup(null)
	_smoking.player = _player
	_smoking.is_indoors = func() -> bool: return _is_inside
	_smoking.busy_checks.append(func() -> bool: return _is_talking)
	add_child_autofree(_smoking)
	# Time is moved by hand in most tests.
	_smoking.set_physics_process(false)
	EventBus.message_requested.connect(_on_message)
	EventBus.game_event.connect(_on_game_event)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	EventBus.game_event.disconnect(_on_game_event)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Input.action_release(Smoking.ACTION)
	GameState.reset()


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	_events.append(event)


## Moves the time of the smoking on, in steps of a tenth of a second.
func _let_time_pass(seconds: float) -> void:
	for i in roundi(seconds * 10.0):
		_smoking.advance(0.1)


## Smokes one whole cigarette.
func _smoke_one() -> void:
	assert_true(_smoking.light())
	_let_time_pass(_smoking.get_number("seconds") + 0.5)
	assert_false(_smoking.is_smoking())


func test_the_numbers_come_from_the_data() -> void:
	assert_eq(_smoking.get_number("pack_size"), 20.0)
	assert_between(_smoking.get_number("seconds"), 30.0, 40.0)
	assert_between(_smoking.get_number("health_cost"), 0.5, 5.0)
	assert_between(_smoking.get_number("calm_factor"), 1.1, 2.0)
	assert_gt(_smoking.get_number("short_breath_drain"), 1.0)
	assert_between(PriceList.get_price(Smoking.ITEM), 9.0, 13.0, "About what a pack costs in real life")
	for i in roundi(_smoking.get_number("comment_lines")):
		assert_ne(tr("SMOKE_COMMENT_%d" % (i + 1)), "SMOKE_COMMENT_%d" % (i + 1))
	for key: String in ["SMOKE_NONE", "SMOKE_INDOORS", "SMOKE_DRIVING", "SMOKE_BUSY", "SMOKE_MOVING", "SMOKE_CHILD", "SMOKE_LIT",
			"SMOKE_LIT_LAST", "SMOKE_STOPPED", "SMOKE_DONE", "SMOKE_COUGH", "SMOKE_BREATH_BACK", "SMOKE_HUD"]:
		assert_ne(tr(key), key)
	assert_eq(tr("SMOKE_INDOORS"), "Binnen roken? Dat was vroeger.")


func test_the_action_has_a_key_of_its_own() -> void:
	assert_true(InputMap.has_action(Smoking.ACTION))
	var key := InputMap.action_get_events(Smoking.ACTION)[0] as InputEventKey
	assert_eq(key.physical_keycode, Smoking.KEY)
	for action in InputMap.get_actions():
		if action == Smoking.ACTION or String(action).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				assert_ne((event as InputEventKey).physical_keycode, Smoking.KEY, "%s uses the same key" % action)


func test_cannot_smoke_without_a_pack() -> void:
	assert_eq(_smoking.get_cigarettes(), 0)
	assert_eq(_smoking.get_refusal(), "SMOKE_NONE")
	assert_false(_smoking.light())
	assert_false(_smoking.is_smoking())
	assert_eq(_messages, [tr("SMOKE_NONE")] as Array[String])
	assert_eq(_events.size(), 0)
	assert_eq(_player.health.current, _player.health.capacity)


func test_one_cigarette_leaves_nineteen() -> void:
	GameState.add_item(Smoking.ITEM)
	assert_eq(_smoking.get_cigarettes(), 20)
	assert_true(_smoking.light())
	assert_true(_smoking.is_smoking())
	assert_eq(_smoking.get_cigarettes(), 19)
	assert_eq(GameState.count_item(Smoking.ITEM), 1.0, "The open pack is still a pack")
	assert_eq(_messages, [tr("SMOKE_LIT") % 19] as Array[String])
	assert_eq(_events, [&"smoked"] as Array[StringName])
	assert_almost_eq(_smoking.get_seconds_left(), _smoking.get_number("seconds"), 0.001)
	assert_false(_smoking.light(), "One at a time")
	assert_eq(_smoking.get_cigarettes(), 19)
	# The hero holds it in the right hand.
	assert_true(_smoking._look.is_shown())
	var hand := _player.get_node("%Visual").find_child("ForearmRight", true, false)
	assert_not_null(hand.get_node_or_null("Cigarette"))
	assert_true(_smoking._hud.visible)
	assert_string_contains(_smoking._hud_label.text, "19")


func test_it_burns_up_by_itself() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking.light()
	_let_time_pass(_smoking.get_number("seconds") - 1.0)
	assert_true(_smoking.is_smoking())
	_let_time_pass(1.5)
	assert_false(_smoking.is_smoking())
	assert_eq(_messages[-1], tr("SMOKE_DONE"))
	assert_false(_smoking._look.is_shown())
	assert_false(_smoking._hud.visible)
	await wait_physics_frames(2)
	assert_null(_player.get_node("%Visual").find_child("Cigarette", true, false))


func test_the_pack_is_gone_after_twenty() -> void:
	GameState.add_item(Smoking.ITEM)
	# The lungs are not what is counted here.
	_smoking._data["cough_at"] = 1000.0
	for i in 20:
		assert_eq(_smoking.get_cigarettes(), 20 - i)
		assert_eq(GameState.count_item(Smoking.ITEM), 1.0)
		_smoke_one()
	assert_eq(GameState.count_item(Smoking.ITEM), 0.0)
	assert_eq(_smoking.get_cigarettes(), 0)
	assert_has(_messages, tr("SMOKE_LIT_LAST"))
	assert_false(_smoking.light())
	assert_eq(_messages[-1], tr("SMOKE_NONE"))
	assert_eq(_events.count(&"smoked"), 20)


func test_two_packs_are_forty() -> void:
	GameState.add_item(Smoking.ITEM, 2.0)
	assert_eq(_smoking.get_cigarettes(), 40)
	_smoking.light()
	assert_eq(_smoking.get_cigarettes(), 39)
	assert_eq(GameState.count_item(Smoking.ITEM), 2.0)


func test_not_while_driving() -> void:
	GameState.add_item(Smoking.ITEM)
	var car: RaycastVehicle = (load("res://vehicles/hatchback.tscn") as PackedScene).instantiate()
	car.position = Vector3(4, 0.3, 0)
	add_child_autofree(car)
	await wait_physics_frames(10)
	_player.enter_vehicle(car)
	assert_eq(_smoking.get_refusal(), "SMOKE_DRIVING")
	assert_false(_smoking.light())
	assert_eq(_messages[-1], tr("SMOKE_DRIVING"))
	assert_eq(_smoking.get_cigarettes(), 20)
	_player.exit_vehicle()
	await wait_physics_frames(10)
	# Getting in puts it out.
	assert_true(_smoking.light())
	_player.enter_vehicle(car)
	assert_false(_smoking.is_smoking())
	assert_eq(_messages[-1], tr("SMOKE_STOPPED"))
	_player.exit_vehicle()


func test_not_indoors() -> void:
	GameState.add_item(Smoking.ITEM)
	_is_inside = true
	assert_eq(_smoking.get_refusal(), "SMOKE_INDOORS")
	assert_false(_smoking.light())
	assert_eq(_messages, [tr("SMOKE_INDOORS")] as Array[String])
	assert_eq(_smoking.get_cigarettes(), 20)
	_is_inside = false
	assert_true(_smoking.light())
	# Walking in with one puts it out.
	_is_inside = true
	_let_time_pass(0.2)
	assert_false(_smoking.is_smoking())


func test_only_the_own_home_is_a_place_to_smoke_inside() -> void:
	var homes: HomeManager = autofree(HomeManager.new())
	_smoking.homes = homes
	assert_false(_smoking._is_in_a_building())
	GameState.hero = &"jorrit"
	homes._inside = &"esso"
	assert_true(_smoking._is_in_a_building(), "A shop")
	homes._inside = &"gym_altis"
	assert_true(_smoking._is_in_a_building(), "A gym")
	homes._inside = &"tolsma"
	assert_true(_smoking._is_in_a_building(), "The home of a friend")
	homes._inside = &"rodel"
	assert_false(_smoking._is_in_a_building(), "At home")
	_smoking.homes = null


func test_not_in_a_dialogue_and_not_while_down() -> void:
	GameState.add_item(Smoking.ITEM)
	_is_talking = true
	assert_eq(_smoking.get_refusal(), "SMOKE_BUSY")
	assert_false(_smoking.light())
	_is_talking = false
	_player.is_down = true
	assert_eq(_smoking.get_refusal(), "SMOKE_BUSY")
	_player.is_down = false
	assert_eq(_smoking.get_refusal(), "")
	assert_true(_smoking.light())
	_is_talking = true
	_let_time_pass(0.2)
	assert_false(_smoking.is_smoking(), "A dialogue puts it out")


func test_not_while_running_and_sprinting_puts_it_out() -> void:
	GameState.add_item(Smoking.ITEM)
	_player.velocity = Vector3(0, 0, -_player.data.sprint_speed)
	assert_eq(_smoking.get_refusal(), "SMOKE_MOVING")
	# Walking is slow enough.
	_player.velocity = Vector3(0, 0, -_player.data.walk_speed)
	assert_eq(_smoking.get_refusal(), "")
	_player.velocity = Vector3.ZERO
	assert_true(_smoking.light())
	_smoking.set_physics_process(true)
	Input.action_press("move_forward")
	await wait_physics_frames(TICKS)
	assert_true(_smoking.is_smoking(), "Walking with it is fine")
	Input.action_press("sprint")
	await wait_physics_frames(TICKS)
	assert_false(_smoking.is_smoking())
	assert_eq(_messages[-1], tr("SMOKE_STOPPED"))


func test_stopping_early_with_the_key() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking.set_physics_process(true)
	Input.action_press(Smoking.ACTION)
	var press := InputEventAction.new()
	press.action = Smoking.ACTION
	press.pressed = true
	_smoking._unhandled_input(press)
	assert_true(_smoking.is_smoking())
	await wait_physics_frames(TICKS)
	assert_true(_smoking.is_smoking())
	_smoking._unhandled_input(press)
	assert_false(_smoking.is_smoking())
	assert_eq(_messages[-1], tr("SMOKE_STOPPED"))
	assert_eq(_smoking.get_cigarettes(), 19, "The cigarette is gone all the same")
	assert_false(_smoking._look.is_shown())


func test_each_cigarette_costs_a_little_health() -> void:
	GameState.add_item(Smoking.ITEM)
	var cost := _smoking.get_number("health_cost")
	_smoking.light()
	assert_almost_eq(_player.health.current, _player.health.capacity - cost, 0.0001)
	_smoking.stop()
	_smoking.light()
	assert_almost_eq(_player.health.current, _player.health.capacity - 2.0 * cost, 0.0001)
	_smoking.stop()
	# It never knocks the hero out.
	_player.health.current = 1.2
	_smoking.light()
	assert_almost_eq(_player.health.current, _smoking.get_number("lowest_health"), 0.0001)
	assert_false(_player.health.is_empty())


func test_it_calms_while_standing_still() -> void:
	GameState.add_item(Smoking.ITEM)
	var stamina := _player.stamina
	var extra := stamina.recovery_rate * (_smoking.get_number("calm_factor") - 1.0)
	stamina.current = 20.0
	_let_time_pass(1.0)
	assert_almost_eq(stamina.current, 20.0, 0.0001, "Nothing without a cigarette")
	_smoking.light()
	_let_time_pass(1.0)
	assert_almost_eq(stamina.current, 20.0 + extra, 0.01)
	# Not while walking.
	_player.velocity = Vector3(0, 0, -2.0)
	_let_time_pass(1.0)
	assert_almost_eq(stamina.current, 20.0 + extra, 0.01)
	_player.velocity = Vector3.ZERO
	stamina.current = stamina.capacity - 1.0
	_let_time_pass(2.0)
	assert_eq(stamina.current, stamina.capacity, "Never more than full")
	# With the player in the tree it comes on top of what comes back by itself.
	_smoking.stop()
	await wait_physics_frames(2 * TICKS)
	stamina.current = 10.0
	await wait_physics_frames(2 * TICKS)
	var alone := stamina.current - 10.0
	stamina.current = 10.0
	_smoking.light()
	_smoking.set_physics_process(true)
	await wait_physics_frames(2 * TICKS)
	gut.p("Two seconds of rest: %.1f alone, %.1f with a cigarette" % [alone, stamina.current - 10.0])
	assert_almost_eq(stamina.current - 10.0, alone + 2.0 * extra, 1.5)


func test_several_in_a_row_give_a_cough_and_short_breath() -> void:
	GameState.add_item(Smoking.ITEM)
	var stamina := _player.stamina
	var drain := _player.data.stamina_drain_rate
	_smoke_one()
	_smoke_one()
	assert_false(_smoking.is_short_of_breath())
	assert_does_not_have(_messages, tr("SMOKE_COUGH"))
	assert_eq(stamina.drain_rate, drain)
	assert_between(_smoking.get_load(), 1.5, 2.0)
	# The third one is too much.
	assert_true(_smoking.light())
	assert_gt(_smoking.get_load(), _smoking.get_number("cough_at"))
	_player.velocity = Vector3(0, 0, -2.0)
	stamina.current = 80.0
	_let_time_pass(_smoking.get_number("cough_delay") - 0.5)
	assert_does_not_have(_messages, tr("SMOKE_COUGH"))
	_let_time_pass(1.0)
	assert_has(_messages, tr("SMOKE_COUGH"))
	assert_almost_eq(stamina.current, 80.0 - _smoking.get_number("cough_stamina"), 0.0001)
	assert_true(_smoking.is_short_of_breath())
	assert_almost_eq(stamina.drain_rate, drain * _smoking.get_number("short_breath_drain"), 0.0001)
	assert_eq(_messages.count(tr("SMOKE_COUGH")), 1)
	_smoking.stop()
	# Sprinting costs more for a while, then the breath comes back.
	stamina.current = 80.0
	stamina.update(1.0, true)
	assert_almost_eq(stamina.current, 80.0 - drain * _smoking.get_number("short_breath_drain") * stamina.get_drain_factor(), 0.001)
	_let_time_pass(_smoking.get_number("short_breath_seconds") - 10.0)
	assert_true(_smoking.is_short_of_breath())
	_let_time_pass(11.0)
	assert_false(_smoking.is_short_of_breath())
	assert_eq(stamina.drain_rate, drain)
	assert_eq(_messages[-1], tr("SMOKE_BREATH_BACK"))


func test_a_cough_can_empty_the_stamina() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking._data["cough_at"] = 1.0
	_player.velocity = Vector3(0, 0, -2.0)
	_player.stamina.current = 10.0
	_smoking.light()
	_let_time_pass(_smoking.get_number("cough_delay") + 0.5)
	assert_eq(_player.stamina.current, 0.0)
	assert_true(_player.stamina.is_exhausted)


func test_one_now_and_then_gives_no_cough() -> void:
	GameState.add_item(Smoking.ITEM)
	for i in 5:
		_smoke_one()
		_let_time_pass(_smoking.get_number("recover_seconds"))
	assert_does_not_have(_messages, tr("SMOKE_COUGH"))
	assert_false(_smoking.is_short_of_breath())
	assert_lt(_smoking.get_load(), 0.2)


func test_the_state_is_kept_in_the_saved_game() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking._data["cough_at"] = 1.5
	_smoke_one()
	_smoking.light()
	_let_time_pass(_smoking.get_number("cough_delay") + 0.5)
	_smoking.stop()
	assert_true(_smoking.is_short_of_breath())
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	var breath := float(saved["extra"][Smoking.SAVE_KEY][Smoking.BREATH])
	GameState.reset()
	assert_eq(_smoking.get_cigarettes(), 0)
	assert_false(_smoking.is_short_of_breath())
	GameState.from_dictionary(saved)
	assert_eq(_smoking.get_cigarettes(), 18)
	assert_true(_smoking.is_short_of_breath())
	assert_almost_eq(float(GameState.extra[Smoking.SAVE_KEY][Smoking.BREATH]), breath, 0.001)
	assert_gt(_smoking.get_load(), 1.0)
	# The lungs of the loaded game count again.
	_let_time_pass(0.1)
	assert_almost_eq(_player.stamina.drain_rate, _player.data.stamina_drain_rate * _smoking.get_number("short_breath_drain"), 0.0001)


func test_a_pack_that_is_put_away_is_closed() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking.light()
	_smoking.stop()
	GameState.take_item(Smoking.ITEM)
	assert_eq(_smoking.get_cigarettes(), 0)
	assert_false(_smoking.light())
	GameState.add_item(Smoking.ITEM)
	assert_eq(_smoking.get_cigarettes(), 20)


func test_the_arm_lifts_it_now_and_then() -> void:
	GameState.add_item(Smoking.ITEM)
	_smoking.set_physics_process(true)
	_smoking.light()
	var forearm := _player.get_node("%Visual").find_child("ForearmRight", true, false) as Node3D
	var highest := 0.0
	var lifts := 0
	var was_up := false
	for i in roundi(_smoking.get_number("drag_interval") * 2.0 * TICKS) + 3 * TICKS:
		await get_tree().physics_frame
		highest = maxf(highest, forearm.rotation.x)
		var is_up := _smoking._look.lift > 0.9
		if is_up and not was_up:
			lifts += 1
		was_up = is_up
	assert_almost_eq(highest, SmokingLook.DRAG_ELBOW, 0.05)
	assert_eq(lifts, 3, "At lighting and after every interval")
	assert_almost_eq(forearm.rotation.x, SmokingLook.HOLD_ELBOW, 0.3, "Held low in between")


func test_sounds_are_short_and_cached() -> void:
	for sound: AudioStreamWAV in [SmokingSounds.get_lighter(), SmokingSounds.get_inhale(), SmokingSounds.get_cough()]:
		assert_between(sound.get_length(), 0.5, 1.5)
		assert_eq(sound.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	assert_same(SmokingSounds.get_cough(), SmokingSounds.get_cough())
