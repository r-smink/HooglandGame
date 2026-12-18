extends GutTest
## Training in a gym: the small games, a session with the real player, the limits and what fitness does.

const STEP: float = 1.0 / 60.0
const ACTIONS: Array[String] = ["jump", "move_left", "move_right", "interact"]

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _gym: Gym
var _extra: Dictionary


func before_each() -> void:
	_extra = GameState.extra.duplicate(true)
	for key: String in [Skills.KEY, Gym.KEY, DayNight.DAY_KEY, DayNight.CLOCK_KEY, Player.STAMINA_KEY, Player.HEALTH_KEY,
			WillemBuddy.KEY]:
		GameState.extra.erase(key)
	_root = Node3D.new()
	add_child_autofree(_root)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera
	_root.add_child(_player)
	_camera.follow_player(_player)
	_gym = load("res://gym/gym.tscn").instantiate()
	_gym.player = _player
	_gym.data = _gym.data.duplicate()
	_root.add_child(_gym)
	# A floor far away from the gyms, so the hero really has to be moved to a machine.
	var ground := StaticBody3D.new()
	ground.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(3, 39.5, 5)
	_root.add_child(ground)
	_player.global_position = Vector3(3, 40.02, 5)
	await wait_physics_frames(10)


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	GameState.extra = _extra


func _find(kind: StringName) -> int:
	for i in _gym.get_machine_count():
		if _gym.get_machine(i)["kind"] == kind:
			return i
	return -1


## Plays one game without a scene. `play` gets the game and returns [tap, hold, left, right].
func _play(kind: StringName, play: Callable) -> GymGame:
	var game := GymGame.new(kind, load("res://gym/data/gym.tres"))
	while not game.is_over():
		var keys: Array = play.call(game)
		game.update(STEP, keys[0], keys[1], keys[2], keys[3])
	return game


## Presses the buttons of a good player for the running session, until it ends.
## A button is only pressed or released when that changes, as a real finger does.
func _train_well() -> void:
	var side := "move_left"
	var tap_frames := 0
	while _gym.is_training():
		var game := _gym.get_game()
		var wanted := ""
		match game.kind:
			GymGame.TREADMILL:
				if game.beat_at - game.elapsed <= STEP * 2.0 and tap_frames <= -3:
					tap_frames = 3
				tap_frames -= 1
				wanted = "jump" if tap_frames >= 0 else ""
			GymGame.BIKE:
				if game.speed < game.band_center:
					side = "move_right" if side == "move_left" else "move_left"
				wanted = side
			GymGame.BENCH:
				wanted = "jump" if not game.is_lowering and game.lift < 0.9 else ""
			GymGame.BAG:
				wanted = "" if game.cue == 0 else ("move_left" if game.cue < 0 else "move_right")
		for action in ACTIONS:
			if action == wanted and not Input.is_action_pressed(action):
				Input.action_press(action)
			elif action != wanted and Input.is_action_pressed(action):
				Input.action_release(action)
		await get_tree().physics_frame


func test_the_treadmill_rewards_steps_on_the_beat() -> void:
	var on_beat := _play(GymGame.TREADMILL, func(game: GymGame) -> Array:
		return [game.beat_at - game.elapsed <= STEP * 0.5, false, false, false])
	assert_gt(on_beat.get_quality(), 0.95)
	assert_gt(on_beat.count, 45)
	var idle := _play(GymGame.TREADMILL, func(_game: GymGame) -> Array: return [false, false, false, false])
	assert_eq(idle.get_quality(), 0.0)
	assert_eq(idle.feedback, GymGame.MISS)
	# Hammering the button does not work.
	var ticks: Array[int] = [0]
	var mash := _play(GymGame.TREADMILL, func(_game: GymGame) -> Array:
		ticks[0] += 1
		return [ticks[0] % 4 == 0, false, false, false])
	assert_lt(mash.get_quality(), 0.5)


func test_the_bike_rewards_a_steady_pace_in_the_band() -> void:
	var side: Array[int] = [1]
	var steady := _play(GymGame.BIKE, func(game: GymGame) -> Array:
		var wants := game.speed < game.band_center
		if wants:
			side[0] = -side[0]
		return [false, false, wants and side[0] < 0, wants and side[0] > 0])
	assert_gt(steady.get_quality(), 0.9)
	assert_between(steady.effort, 0.3, 0.8)
	# One key alone does not turn the pedals.
	var one_leg := _play(GymGame.BIKE, func(game: GymGame) -> Array: return [false, false, int(game.elapsed * 60.0) % 2 == 0, false])
	assert_lt(one_leg.speed, 0.15)
	assert_eq(one_leg.get_quality(), 0.0)


func test_the_bench_rewards_letting_go_at_the_top() -> void:
	var good := _play(GymGame.BENCH, func(game: GymGame) -> Array: return [false, not game.is_lowering and game.lift < 0.9, false, false])
	assert_gt(good.get_quality(), 0.95)
	assert_gte(good.count, good.data.lift_target)
	var short := _play(GymGame.BENCH, func(game: GymGame) -> Array: return [false, not game.is_lowering and game.lift < 0.5, false, false])
	assert_eq(short.get_quality(), 0.0)
	var frozen := _play(GymGame.BENCH, func(_game: GymGame) -> Array: return [false, true, false, false])
	assert_eq(frozen.count, 0)


func test_the_bag_rewards_the_side_that_lights_up() -> void:
	var right := _play(GymGame.BAG, func(game: GymGame) -> Array: return [false, false, game.cue < 0, game.cue > 0])
	assert_gt(right.get_quality(), 0.95)
	assert_gt(right.count, 20)
	var wrong := _play(GymGame.BAG, func(game: GymGame) -> Array: return [false, false, game.cue > 0, game.cue < 0])
	assert_eq(wrong.get_quality(), 0.0)
	var slow := _play(GymGame.BAG, func(_game: GymGame) -> Array: return [false, false, false, false])
	assert_eq(slow.get_quality(), 0.0)


func test_every_game_takes_twenty_to_forty_seconds() -> void:
	assert_between(_gym.data.session_seconds, 20.0, 40.0)
	for kind in GymGame.KINDS:
		assert_true(GymHud.TITLES.has(kind) and GymHud.HELP.has(kind) and GymHud.COUNTS.has(kind), kind)


func test_a_full_session_gives_experience_and_costs_stamina_and_time() -> void:
	var events: Array[Dictionary] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == Gym.EVENT:
			events.append(data)
	EventBus.game_event.connect(listen)
	watch_signals(_gym)
	var place := _player.global_position
	var hour := DayNight.get_hour()
	assert_eq(_gym.get_sessions_left(), _gym.data.sessions_per_day)
	assert_true(_gym.start(_find(GymGame.TREADMILL)))
	assert_true(_gym.is_training())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_gt(_player.global_position.distance_to(place), 5.0, "The hero stands on the machine")
	await _train_well()
	EventBus.game_event.disconnect(listen)
	assert_false(_gym.is_training())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_almost_eq(_player.global_position, place, Vector3.ONE * 0.01)
	var xp := Skills.get_xp(Skills.FITNESS)
	gut.p("A good treadmill session gives %.0f experience" % xp)
	assert_between(xp, _gym.data.xp_full * 0.85, _gym.data.xp_full)
	assert_eq(events.size(), 1)
	assert_eq(events[0]["machine"], "treadmill")
	assert_eq(float(events[0]["xp"]), xp)
	assert_signal_emitted(_gym, "session_finished")
	assert_eq(_gym.get_sessions_left(), _gym.data.sessions_per_day - 1)
	assert_between(_player.stamina.get_ratio(), 0.3, 0.5)
	assert_gt(DayNight.get_hour(), hour + 0.3, "Training takes time")
	assert_true(_gym.hud.is_showing_result())


func test_every_machine_can_be_trained_on_and_the_body_gets_up_again() -> void:
	_gym.data.session_seconds = 20.0
	_gym.data.stamina_cost = 10.0
	for kind in GymGame.KINDS:
		var before := Skills.get_xp(Skills.FITNESS)
		assert_true(_gym.start(_find(kind)), kind)
		await wait_physics_frames(30)
		var body := _gym._get_body()
		if kind == GymGame.BENCH:
			assert_almost_eq(body.rotation.x, PI * 0.5, 0.01, "Lies on the bench")
		await _train_well()
		gut.p("%s: %.0f experience" % [kind, Skills.get_xp(Skills.FITNESS) - before])
		assert_gt(Skills.get_xp(Skills.FITNESS) - before, _gym.data.xp_full * 20.0 / 30.0 * 0.8, kind)
		assert_eq(body.rotation, Vector3.ZERO, kind)
		assert_eq(body.position, Vector3.ZERO, kind)
		_player.stamina.refill()


func test_the_bar_follows_the_hands_and_goes_back_in_the_hooks() -> void:
	var index := _find(GymGame.BENCH)
	var bar: Node3D = _gym.get_machine(index)["prop"]
	var rest := bar.global_position
	assert_true(_gym.start(index))
	await wait_physics_frames(3)
	var low := bar.global_position.y
	Input.action_press("jump")
	await wait_physics_frames(60)
	assert_gt(bar.global_position.y, low + 0.2)
	Input.action_release("jump")
	_gym.stop()
	assert_almost_eq(bar.global_position, rest, Vector3.ONE * 0.001)


func test_a_level_up_is_told_on_screen() -> void:
	_gym.data.session_seconds = 20.0
	Skills.add_xp(Skills.FITNESS, Skills.get_xp_for(Skills.FITNESS, 2) - 5.0)
	watch_signals(EventBus)
	assert_true(_gym.start(_find(GymGame.BAG)))
	await _train_well()
	assert_eq(Skills.get_level(Skills.FITNESS), 2)
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GYM_LEVEL_UP") % 2])
	assert_eq(tr("GYM_LEVEL_UP") % 3, "Conditie niveau 3")


func test_stopping_at_once_gives_nothing_and_does_not_count() -> void:
	assert_true(_gym.start(0))
	await wait_physics_frames(20)
	_gym.stop()
	assert_false(_gym.is_training())
	assert_eq(Skills.get_xp(Skills.FITNESS), 0.0)
	assert_eq(_gym.get_sessions_left(), _gym.data.sessions_per_day)
	# The interact button stops a session after a moment.
	assert_true(_gym.start(0))
	await wait_physics_frames(60)
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	assert_false(_gym.is_training())


func test_training_stops_when_the_hero_is_tired() -> void:
	watch_signals(EventBus)
	_player.stamina.current = _player.stamina.capacity * 0.2
	assert_false(_gym.start(0), "Too tired to start")
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GYM_TOO_TIRED")])
	_player.stamina.current = _player.stamina.capacity * 0.5
	assert_true(_gym.start(0))
	await _train_well()
	assert_true(_player.stamina.is_exhausted)
	assert_between(Skills.get_xp(Skills.FITNESS), 5.0, _gym.data.xp_full * 0.9)


## A friend who trains along makes the same session worth more, and the board tells it.
func test_training_together_gives_more_experience() -> void:
	_gym.data.session_seconds = 1.0
	_gym.data.stamina_cost = 1.0
	_gym.data.xp_full = 100.0
	var gains: Array[float] = []
	for is_together: bool in [false, true]:
		if is_together:
			GameState.extra[WillemBuddy.KEY] = {"invite_day": DayNight.get_day()}
		var before := Skills.get_xp(Skills.FITNESS)
		assert_true(_gym.start(_find(GymGame.BENCH)))
		assert_eq(_gym.hud.note, "Met Willem: x1,3" if is_together else "")
		while _gym.is_training():
			await get_tree().physics_frame
		gains.append(Skills.get_xp(Skills.FITNESS) - before)
		assert_eq(_gym.hud.get("_result")[3], "Met Willem: x1,3" if is_together else "")
		assert_eq(_gym.hud.note, "")
	assert_eq(gains[0], roundf(_gym.data.xp_full * _gym.data.xp_lowest_share))
	assert_eq(gains[1], roundf(gains[0] * WillemBuddy.DATA.xp_factor))


func test_the_number_of_sessions_per_day_is_limited() -> void:
	_gym.data.session_seconds = 1.0
	_gym.data.stamina_cost = 1.0
	for i in _gym.data.sessions_per_day:
		assert_true(_gym.start(i % _gym.get_machine_count()), "Session %d" % i)
		while _gym.is_training():
			await get_tree().physics_frame
	assert_eq(_gym.get_sessions_left(), 0)
	var xp := Skills.get_xp(Skills.FITNESS)
	watch_signals(EventBus)
	assert_false(_gym.start(0))
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("GYM_DAY_DONE")])
	assert_eq(Skills.get_xp(Skills.FITNESS), xp)
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	assert_eq(_gym.get_sessions_left(), _gym.data.sessions_per_day)
	assert_true(_gym.start(0))


func test_fitness_makes_stamina_drain_slower() -> void:
	var data := PlayerData.new()
	var stamina := Stamina.new(data)
	assert_eq(stamina.get_drain_factor(), 1.0)
	stamina.update(1.0, true)
	assert_eq(stamina.current, data.stamina_capacity - data.stamina_drain_rate, "Level 1 is as before")
	stamina.refill()
	stamina.spend(10.0)
	assert_eq(stamina.current, data.stamina_capacity - 10.0)
	var last := 1.0
	for level in range(2, Skills.get_max_level() + 1):
		GameState.extra[Skills.KEY] = {String(Skills.FITNESS): Skills.get_xp_for(Skills.FITNESS, level)}
		var factor := stamina.get_drain_factor()
		assert_almost_eq(factor, maxf(1.0 - data.stamina_fitness_saving * (level - 1), data.stamina_lowest_drain), 0.0001)
		assert_lt(factor, last, "Level %d" % level)
		last = factor
	assert_gte(last, data.stamina_lowest_drain)
	GameState.extra[Skills.KEY] = {String(Skills.FITNESS): Skills.get_xp_for(Skills.FITNESS, 3)}
	stamina.refill()
	stamina.update(1.0, true)
	var saved := 1.0 - 2.0 * data.stamina_fitness_saving
	assert_almost_eq(stamina.current, data.stamina_capacity - data.stamina_drain_rate * saved, 0.0001)
	stamina.refill()
	stamina.spend(10.0)
	assert_almost_eq(stamina.current, data.stamina_capacity - 10.0 * saved, 0.0001, "Work costs less too")
	# The numbers of the game itself.
	var real: PlayerData = load("res://player/data/player_default.tres")
	assert_between(real.stamina_fitness_saving, 0.03, 0.1)
	assert_gt(Stamina.new(real).get_drain_factor_at(Skills.get_max_level()), 0.3)


func test_the_real_player_sprints_longer_at_a_higher_level() -> void:
	var seconds: Array[float] = []
	for level: int in [1, 5]:
		GameState.extra[Skills.KEY] = {String(Skills.FITNESS): Skills.get_xp_for(Skills.FITNESS, level)}
		_player.stamina.refill()
		var ticks := 0
		while not _player.stamina.is_exhausted and ticks < 3000:
			_player.stamina.update(STEP, true)
			ticks += 1
		seconds.append(ticks * STEP)
	gut.p("Sprinting until tired: %.1f s at level 1, %.1f s at level 5" % [seconds[0], seconds[1]])
	assert_almost_eq(seconds[0], _player.data.stamina_capacity / _player.data.stamina_drain_rate, 0.05)
	assert_gt(seconds[1], seconds[0] * 1.25)


func test_a_session_ends_when_the_hero_is_taken_away() -> void:
	assert_true(_gym.start(0))
	await wait_physics_frames(5)
	# As the game does when it brings the hero somewhere else: asleep, moved, awake.
	_player.teleport(Vector3(3, 40.02, 5), 0.0)
	await wait_physics_frames(2)
	assert_false(_gym.is_training())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_DISABLED, "The game wakes the player up itself")
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	assert_eq(Skills.get_xp(Skills.FITNESS), 0.0)
	assert_eq(_gym._get_body().rotation, Vector3.ZERO)


func test_the_gym_costs_little_script_time_per_step() -> void:
	var start := Time.get_ticks_usec()
	for i in 1000:
		_gym._physics_process(STEP)
		_gym._process(STEP)
	var idle := (Time.get_ticks_usec() - start) / 1000.0
	_gym.data.stamina_cost = 0.0
	assert_true(_gym.start(_find(GymGame.BENCH)))
	start = Time.get_ticks_usec()
	for i in 1000:
		_gym._physics_process(STEP)
		_gym._process(STEP)
	var busy := (Time.get_ticks_usec() - start) / 1000.0
	_gym.stop()
	gut.p("Script time per step: %.1f microseconds without a session, %.1f during one" % [idle, busy])
	assert_lt(idle, 50.0)
	assert_lt(busy, 400.0)
