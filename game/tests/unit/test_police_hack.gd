extends GutTest
## The hack of the police system: the game with the locks, when it can start, what it does to the wanted level
## and the app on the phone.

const SCENE: PackedScene = preload("res://police/police.tscn")
const STEP: float = 1.0 / 60.0

var _player: Player
var _police: Police
var _scanner: PoliceScanner
var _results: Array[bool] = []


func before_each() -> void:
	GameState.reset()
	_results.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_police = SCENE.instantiate()
	_police.player = _player
	add_child_autofree(_police)
	# Robert does not give up during a test.
	_police.data = _police.data.duplicate()
	_police.wanted.data = _police.data
	_police.data.respond_seconds = 100000.0
	_scanner = PoliceScanner.new()
	_scanner.police = _police
	_scanner.data = _police.data
	_scanner.streets = StreetIndex.new()
	add_child_autofree(_scanner)
	_scanner.set_process(false)
	_scanner.hack_finished.connect(func(is_won: bool) -> void: _results.append(is_won))
	await wait_physics_frames(3)


func after_each() -> void:
	GameState.reset()


func _get_data() -> PoliceData:
	return load("res://police/police_data.tres")


## Plays a hack without a mistake: waits for the opening and presses. Returns the seconds it took.
func _play_well(hack: PoliceHack, press: Callable, step: Callable) -> float:
	var seconds := 0.0
	while hack.is_running() and seconds < 120.0:
		if hack.is_in_gap() and not hack.is_pausing():
			press.call()
		else:
			step.call(STEP)
			seconds += STEP
	return seconds


func _make_wanted(level: int) -> void:
	EventBus.crime_committed.emit(&"officer" if level == 1 else &"robbery", Vector3(0, 300, 0))
	if level == 3:
		_police.wanted.update(5.0)
		EventBus.crime_committed.emit(&"robbery", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), level)


# The game

func test_same_seed_gives_the_same_game() -> void:
	var first := PoliceHack.new(_get_data(), 2, 7)
	var second := PoliceHack.new(_get_data(), 2, 7)
	var other := PoliceHack.new(_get_data(), 2, 8)
	assert_eq(first.angle, second.angle)
	assert_eq(first.gap_angle, second.gap_angle)
	assert_ne(first.gap_angle, other.gap_angle)
	assert_false(first.is_in_gap(), "The opening is ahead of the dot")


func test_perfect_play_wins_at_every_level() -> void:
	for level: int in [2, 3]:
		for random_seed in 6:
			var hack := PoliceHack.new(_get_data(), level, random_seed)
			var seconds := _play_well(hack, hack.press, hack.update)
			assert_eq(hack.state, PoliceHack.State.WON, "level %d seed %d" % [level, random_seed])
			assert_eq(hack.opened, hack.lock_count)
			assert_eq(hack.misses, 0)
			assert_between(seconds, 4.0, hack.get_trace_seconds() * 0.8, "Time to spare for somebody who plays well")


func test_waiting_loses_when_the_trace_is_complete() -> void:
	var hack := PoliceHack.new(_get_data(), 2, 1)
	hack.update(hack.get_trace_seconds() - 0.5)
	assert_true(hack.is_running())
	assert_almost_eq(hack.get_time_left(), 0.5, 0.001)
	hack.update(1.0)
	assert_eq(hack.state, PoliceHack.State.LOST)
	assert_eq(hack.get_trace_share(), 1.0)
	assert_false(hack.press(), "Nothing happens after the end")
	assert_eq(hack.opened, 0)


func test_miss_costs_time_and_hit_opens_a_lock() -> void:
	var data := _get_data()
	var hack := PoliceHack.new(data, 2, 3)
	assert_false(hack.press())
	assert_eq(hack.feedback, PoliceHack.MISS)
	assert_eq(hack.misses, 1)
	assert_almost_eq(hack.trace, data.hack_miss_seconds[1], 0.001)
	while not hack.is_in_gap():
		hack.update(STEP)
	var direction := hack.direction
	assert_true(hack.press())
	assert_eq(hack.feedback, PoliceHack.HIT)
	assert_eq(hack.opened, 1)
	assert_true(hack.is_pausing())
	assert_false(hack.press(), "The open lock is shown first")
	assert_eq(hack.misses, 1)
	hack.update(data.hack_pause_seconds + STEP)
	assert_false(hack.is_pausing())
	assert_eq(hack.direction, -direction, "The next lock turns the other way")
	assert_false(hack.is_in_gap())


func test_only_misses_lose() -> void:
	var hack := PoliceHack.new(_get_data(), 3, 5)
	var presses := 0
	while hack.is_running() and presses < 100:
		if not hack.is_in_gap():
			hack.press()
			presses += 1
		hack.update(STEP)
	assert_eq(hack.state, PoliceHack.State.LOST)
	assert_lt(presses, 12, "A handful of misses is enough")


func test_higher_level_is_harder() -> void:
	var data := _get_data()
	var easy := PoliceHack.new(data, 2, 1)
	var hard := PoliceHack.new(data, 3, 1)
	assert_gt(hard.lock_count, easy.lock_count)
	assert_gt(hard.get_turn_speed(), easy.get_turn_speed())
	assert_lt(hard.get_gap_size(), easy.get_gap_size())
	assert_lte(hard.get_trace_seconds(), easy.get_trace_seconds())
	var first := hard.get_turn_speed()
	hard.opened = 3
	assert_gt(hard.get_turn_speed(), first, "Every next lock is faster")
	for list_size: int in [data.hack_locks.size(), data.hack_turns_per_second.size(), data.hack_gap_share.size(),
			data.hack_trace_seconds.size(), data.hack_miss_seconds.size()]:
		assert_eq(list_size, WantedLevel.MAX_LEVEL)


# The police

func test_lower_wanted_never_ends_or_raises_the_level() -> void:
	assert_false(_police.lower_wanted(1), "Nobody is wanted")
	_make_wanted(3)
	assert_false(_police.lower_wanted(0), "Not to free")
	assert_false(_police.lower_wanted(3))
	assert_eq(_police.get_level(), 3)
	_police._unseen = 25.0
	assert_true(_police.lower_wanted(1, &"hack"))
	assert_eq(_police.get_level(), 1)
	assert_almost_eq(_police.wanted.heat, 1.0, 0.001)
	assert_lte(_police._unseen, _police.data.blink_seconds, "Robert is not shaken off by the lower level alone")
	assert_false(_police.lower_wanted(1))
	_police.wanted.update(5.0)
	EventBus.crime_committed.emit(&"assault", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), 1, "Nobody saw that")
	EventBus.crime_committed.emit(&"robbery", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), 3, "New crimes count from one star")


# The scanner

func test_hack_only_from_two_stars() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	assert_false(_scanner.can_hack())
	assert_eq(_scanner.get_hack_block(), &"level")
	assert_null(_scanner.start_hack(1))
	_make_wanted(1)
	assert_false(_scanner.can_hack(), "One star is what is left after a hack")
	_police.wanted.update(5.0)
	EventBus.crime_committed.emit(&"robbery", Vector3(0, 300, 0))
	assert_eq(_police.get_level(), 3)
	assert_true(_scanner.can_hack())
	var hack := _scanner.start_hack(1)
	assert_not_null(hack)
	assert_eq(hack.level, 3)
	assert_eq(_scanner.get_hack_block(), &"busy")
	assert_null(_scanner.start_hack(1), "One at a time")


func test_winning_sets_one_star_and_never_zero() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	for level: int in [2, 3]:
		_police.clear_wanted()
		_police.wanted.update(5.0)
		_scanner._cooldown_left = 0.0
		_results.clear()
		_make_wanted(level)
		var hack := _scanner.start_hack(level)
		_play_well(hack, _scanner.press_hack, _scanner.step)
		assert_eq(_results, [true] as Array[bool])
		assert_eq(_police.get_level(), 1, "From %d stars" % level)
		assert_null(_scanner.get_hack())
		assert_false(_scanner.can_hack())
		assert_almost_eq(_scanner.get_cooldown_left(), _scanner.data.hack_cooldown_seconds, 0.1)
	_scanner.flush()
	var said := JSON.stringify(_scanner.get_log())
	assert_true(said.contains("geit") or said.contains("korter") or said.contains("fietsbel") or said.contains("aangepast"),
			"Robert notices it on the radio")


func test_losing_changes_nothing_and_costs_time() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	_make_wanted(2)
	var hack := _scanner.start_hack(2)
	_scanner.step(hack.get_trace_seconds() + 0.1)
	assert_eq(_results, [false] as Array[bool])
	assert_eq(_police.get_level(), 2)
	assert_eq(_scanner.get_hack_block(), &"cooldown")
	assert_null(_scanner.start_hack(2))
	assert_almost_eq(_scanner.get_cooldown_left(), _scanner.data.hack_fail_cooldown_seconds, 0.1)
	_scanner.step(_scanner.data.hack_fail_cooldown_seconds - 1.0)
	assert_false(_scanner.can_hack())
	_scanner.step(1.1)
	assert_true(_scanner.can_hack(), "Another try after the wait")
	assert_lt(_scanner.data.hack_fail_cooldown_seconds, _scanner.data.hack_cooldown_seconds)


func test_breaking_off_counts_as_a_loss() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	_make_wanted(2)
	_scanner.start_hack(2)
	_scanner.abort_hack()
	assert_eq(_results, [false] as Array[bool])
	assert_eq(_police.get_level(), 2)
	assert_eq(_scanner.get_hack_block(), &"cooldown")
	_scanner.abort_hack()
	assert_eq(_results.size(), 1)


func test_hack_ends_when_the_stars_are_gone() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	_make_wanted(2)
	_scanner.start_hack(2)
	_police.clear_wanted(&"lost")
	_scanner.step(STEP)
	assert_eq(_results, [false] as Array[bool])
	assert_null(_scanner.get_hack())
	assert_eq(_police.get_level(), 0)


# The app

func test_app_is_there_with_the_app_of_rick() -> void:
	var app := RickPoliceApp.new()
	app.scanner = _scanner
	add_child_autofree(app)
	assert_eq(app.get_id(), &"rick_police")
	assert_false(app.is_installed())
	PhoneState.install_app(&"rick")
	assert_true(app.is_installed())
	assert_ne(app.get_title(), "SCANNER_TITLE")
	for key: String in ["HACK_BUTTON", "HACK_NEED_STARS", "HACK_READY", "HACK_COOLDOWN", "HACK_TITLE", "HACK_TRACE",
			"HACK_SECONDS", "HACK_HELP", "HACK_KEYS", "HACK_HIT", "HACK_MISS", "HACK_WON_TITLE", "HACK_WON_TEXT",
			"HACK_LOST_TITLE", "HACK_LOST_TEXT", "HACK_CONTINUE"]:
		assert_ne(tr(key), key)


func test_app_button_follows_the_wanted_level() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	var app := RickPoliceApp.new()
	app.scanner = _scanner
	app.size = Phone.SCREEN_SIZE
	add_child_autofree(app)
	app.opened()
	var button: Button = app.get_node("Main/HackButton")
	assert_true(button.disabled)
	assert_eq(app.get_hack_info(), tr("HACK_NEED_STARS") % 2)
	assert_string_contains(app.get_log_text(), tr("SCANNER_EMPTY"))
	assert_false(app.start_hack(1))
	_make_wanted(2)
	_scanner.flush()
	app._refresh()
	assert_false(button.disabled)
	assert_eq(app.get_hack_info(), tr("HACK_READY"))
	assert_string_contains(app.get_log_text(), "Robert")
	button.pressed.emit()
	assert_true(app.is_hacking())
	assert_not_null(_scanner.get_hack())
	assert_true(app.go_back(), "Back breaks the hack off and shows the result")
	assert_null(_scanner.get_hack())
	assert_true(app.is_hacking())
	assert_true(app.go_back())
	assert_false(app.is_hacking())
	assert_false(app.go_back(), "Now the phone may go to its home screen")
	app._refresh()
	assert_true(button.disabled)
	assert_string_contains(app.get_hack_info(), str(ceili(_scanner.get_cooldown_left())))


func test_app_plays_the_hack_to_the_end() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	var app := RickPoliceApp.new()
	app.scanner = _scanner
	app.size = Phone.SCREEN_SIZE
	add_child_autofree(app)
	app.opened()
	_make_wanted(3)
	assert_true(app.start_hack(4))
	var hack := _scanner.get_hack()
	_play_well(hack, app.press, _scanner.step)
	assert_eq(_police.get_level(), 1)
	assert_true(app.is_hacking(), "The result stays on screen")
	app.press()
	assert_true(app.is_hacking(), "Not clicked away by accident")
	app._result_age = RickPoliceApp.RESULT_HOLD
	app.press()
	assert_false(app.is_hacking())
	# Putting the phone away during a hack is a failed try.
	_police.clear_wanted()
	_police.wanted.update(5.0)
	_scanner._cooldown_left = 0.0
	_make_wanted(2)
	assert_true(app.start_hack(4))
	app.closed()
	assert_null(_scanner.get_hack())
	assert_eq(_police.get_level(), 2)
	assert_false(app.is_hacking())


func test_mute_button_switches_the_screen_line() -> void:
	PhoneState.install_app(PoliceScanner.APP)
	var app := RickPoliceApp.new()
	app.scanner = _scanner
	add_child_autofree(app)
	app.opened()
	var button: Button = app.get_node("Main/Mute")
	assert_eq(button.text, tr("SCANNER_SOUND_ON"))
	button.pressed.emit()
	assert_true(_scanner.is_muted)
	assert_eq(button.text, tr("SCANNER_SOUND_OFF"))
	button.pressed.emit()
	assert_false(_scanner.is_muted)
