extends GutTest
## Fishing: what bites on which bait, the level for pike, the records and a whole catch played with the buttons.
## The player stands on a floor at the place of a real ditch, the world itself is not loaded.

## Beside a ditch at Zeldert, see test_fishing_water.gd.
const BANK := Vector3(-1011.8, 0.0, -1396.2)
const DRAWS: int = 400

var _root: Node3D = null
var _player: Player = null
var _fishing: Fishing = null
var _data: FishingData = null
var _rng := RandomNumberGenerator.new()
var _events: Array[Dictionary] = []
var _prompts: Array[String] = []


func before_each() -> void:
	GameState.reset()
	_rng.seed = 7
	_events.clear()
	_prompts.clear()
	_root = add_child_autofree(Node3D.new())
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	var shape := CollisionShape3D.new()
	shape.shape = box
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.WORLD
	floor_body.add_child(shape)
	floor_body.position = BANK + Vector3.DOWN * 0.5
	_root.add_child(floor_body)
	var camera: FollowCamera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = camera
	_root.add_child(_player)
	camera.follow_player(_player)
	_player.teleport(BANK + Vector3.UP * 0.05, 0.0)
	_fishing = load("res://fishing/fishing.tscn").instantiate()
	_fishing.player = _player
	_fishing.needs_mouse = false
	_fishing.settings = _fishing.settings.duplicate()
	_data = _fishing.settings
	_data.junk_chance = 0.0
	_data.wait_seconds = Vector2(0.2, 0.3)
	_data.max_nibbles = 0
	_root.add_child(_fishing)
	_fishing.rng.seed = 11
	watch_signals(EventBus)
	EventBus.game_event.connect(_on_game_event)
	EventBus.interaction_prompt_changed.connect(_on_prompt)
	await wait_physics_frames(3)


func after_each() -> void:
	for action: String in ["attack", "interact", "aim"]:
		Input.action_release(action)
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.interaction_prompt_changed.disconnect(_on_prompt)
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _on_prompt(key: String) -> void:
	_prompts.append(key)


func _count_messages(key: String) -> int:
	var found := 0
	for i: int in get_signal_emit_count(EventBus, "message_requested"):
		found += int(str(get_signal_parameters(EventBus, "message_requested", i)[0]).begins_with(tr(key).get_slice("%", 0)))
	return found


func _find_events(event: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry in _events:
		if entry["event"] == event:
			found.append(entry["data"])
	return found


func _set_level(level: int) -> void:
	Skills.add_xp(Skills.FISHING, Skills.get_xp_for(Skills.FISHING, level) - Skills.get_xp(Skills.FISHING))


func _tap(action: String = "attack") -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func _wait_for(state: Fishing.State, frames: int = 600) -> bool:
	for i: int in frames:
		if _fishing.state == state:
			return true
		await wait_physics_frames(1)
	return _fishing.state == state


## Holds the button for a moment, lets go, and waits until the float is in the water and something bites.
func _cast_and_wait_for_bite() -> void:
	Input.action_press("attack")
	await wait_physics_frames(20)
	assert_eq(_fishing.state, Fishing.State.CHARGING)
	Input.action_release("attack")
	assert_true(await _wait_for(Fishing.State.WAITING), "the float lands")
	assert_true(await _wait_for(Fishing.State.BITE), "something bites")


## Reels like a careful player: pull while the line is calm, let go when it gets tight.
func _reel_in() -> void:
	var middle := (_data.tension_low + _data.tension_high) * 0.5
	for i: int in 3600:
		if _fishing.state != Fishing.State.REELING:
			break
		if _fishing.tension < middle:
			Input.action_press("attack")
		else:
			Input.action_release("attack")
		await wait_physics_frames(1)
	Input.action_release("attack")


# --- Bait -----------------------------------------------------------------------------------

func test_worms_catch_bream() -> void:
	for kind: StringName in [FishingWater.DITCH, FishingWater.LAKE]:
		for i: int in 50:
			assert_eq(FishingRules.pick_fish(_data, FishingRules.WORMS, kind, 1, _rng), FishingRules.BREAM)


func test_corn_and_bread_catch_carp_or_roach() -> void:
	for bait: StringName in [FishingRules.CORN, FishingRules.BREAD]:
		var found: Dictionary[StringName, int] = {}
		for i: int in DRAWS:
			var fish := FishingRules.pick_fish(_data, bait, FishingWater.POND, 1, _rng)
			found[fish] = found.get(fish, 0) + 1
		assert_eq(found.size(), 2, "%s: %s" % [bait, found])
		assert_gt(float(found.get(FishingRules.CARP, 0)), DRAWS * 0.25, String(bait))
		assert_gt(float(found.get(FishingRules.ROACH, 0)), DRAWS * 0.125, String(bait))


func test_small_ditches_hold_mostly_roach() -> void:
	var roach := 0
	for i: int in DRAWS:
		roach += int(FishingRules.pick_fish(_data, FishingRules.BREAD, FishingWater.DITCH, 1, _rng) == FishingRules.ROACH)
	assert_gt(float(roach), DRAWS * 0.75)


func test_a_roach_catches_pike_only_from_level_five() -> void:
	for level: int in range(1, 5):
		assert_false(FishingRules.can_use(_data, FishingRules.ROACH, level))
		assert_eq(FishingRules.pick_fish(_data, FishingRules.ROACH, FishingWater.LAKE, level, _rng), &"")
	for level: int in [5, 10]:
		assert_true(FishingRules.can_use(_data, FishingRules.ROACH, level))
		assert_eq(FishingRules.pick_fish(_data, FishingRules.ROACH, FishingWater.DITCH, level, _rng), FishingRules.PIKE)
	assert_true(FishingRules.can_use(_data, FishingRules.WORMS, 1))


func test_only_baits_in_the_pockets_are_offered() -> void:
	assert_eq(FishingRules.get_baits(), [] as Array[StringName])
	GameState.add_item(&"bread", 2.0)
	GameState.add_item(&"worms", 1.0)
	GameState.add_item(&"cheese", 1.0)
	assert_eq(FishingRules.get_baits(), [FishingRules.WORMS, FishingRules.BREAD] as Array[StringName])


func test_every_kind_of_fish_has_its_numbers() -> void:
	for fish in FishingRules.FISH:
		var kind := _data.get_species(fish)
		assert_not_null(kind, String(fish))
		assert_gt(kind.max_kilos, kind.min_kilos)
		assert_gt(kind.xp, 0.0)
		assert_false(kind.name_key.is_empty())


# --- Weight, level and experience -----------------------------------------------------------

func _average_kilos(fish: StringName, open_width: float, level: int) -> float:
	var total := 0.0
	var kind := _data.get_species(fish)
	for i: int in DRAWS:
		var kilos := FishingRules.pick_kilos(_data, fish, open_width, level, _rng)
		assert_between(kilos, kind.min_kilos - 0.05, kind.max_kilos + 0.05)
		total += kilos
	return total / DRAWS


func test_big_water_gives_bigger_fish() -> void:
	assert_gt(_average_kilos(FishingRules.CARP, 30.0, 1), _average_kilos(FishingRules.CARP, 2.4, 1) * 1.5)
	var heaviest := 0.0
	for i: int in DRAWS:
		heaviest = maxf(heaviest, FishingRules.pick_kilos(_data, FishingRules.CARP, 2.4, 10, _rng))
	assert_lt(heaviest, _data.get_species(FishingRules.CARP).max_kilos * 0.5, "no giants in a ditch")


func test_weights_vary_in_steps_of_100_grams() -> void:
	var seen: Dictionary[float, bool] = {}
	for i: int in 60:
		var kilos := FishingRules.pick_kilos(_data, FishingRules.BREAM, 20.0, 3, _rng)
		assert_almost_eq(kilos * 10.0, roundf(kilos * 10.0), 0.001)
		seen[kilos] = true
	assert_gt(seen.size(), 8)


func test_level_helps() -> void:
	assert_gt(_average_kilos(FishingRules.CARP, 30.0, 10), _average_kilos(FishingRules.CARP, 30.0, 1))
	assert_gt(FishingRules.get_bite_window(_data, 6), FishingRules.get_bite_window(_data, 1))
	var slow := RandomNumberGenerator.new()
	var fast := RandomNumberGenerator.new()
	slow.seed = 3
	fast.seed = 3
	assert_lt(FishingRules.get_wait(_data, FishingRules.CORN, FishingWater.POND, 8, fast),
			FishingRules.get_wait(_data, FishingRules.CORN, FishingWater.POND, 1, slow))


func test_bigger_and_rarer_fish_give_more_experience() -> void:
	assert_gt(FishingRules.get_xp(_data, FishingRules.CARP, 12.0), FishingRules.get_xp(_data, FishingRules.CARP, 2.0))
	assert_gt(FishingRules.get_xp(_data, FishingRules.PIKE, 3.0), FishingRules.get_xp(_data, FishingRules.CARP, 3.0))
	assert_gt(FishingRules.get_xp(_data, FishingRules.BREAM, 1.0), FishingRules.get_xp(_data, FishingRules.ROACH, 0.3))


func test_records_and_totals_are_kept() -> void:
	assert_eq(FishingRules.get_record(FishingRules.CARP), 0.0)
	assert_true(FishingRules.record(FishingRules.CARP, 4.2))
	assert_false(FishingRules.record(FishingRules.CARP, 3.0))
	assert_true(FishingRules.record(FishingRules.CARP, 6.5))
	assert_true(FishingRules.record(FishingRules.ROACH, 0.3))
	assert_eq(FishingRules.get_record(FishingRules.CARP), 6.5)
	assert_eq(FishingRules.get_record(FishingRules.ROACH), 0.3)
	assert_eq(FishingRules.get_count(FishingRules.CARP), 3)
	assert_almost_eq(FishingRules.get_total_kilos(), 14.0, 0.001)
	# The save file is JSON.
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.from_dictionary(saved)
	assert_eq(FishingRules.get_record(FishingRules.CARP), 6.5)
	assert_eq(FishingRules.get_count(FishingRules.CARP), 3)
	assert_false(FishingRules.record(FishingRules.CARP, 6.0))


# --- At the water ---------------------------------------------------------------------------

func test_the_prompt_needs_the_rod_and_water() -> void:
	await wait_physics_frames(12)
	assert_false(_fishing.can_fish(), "no rod")
	assert_false(_prompts.has("FISHING_PROMPT"))
	GameState.add_item(FishingRules.ROD)
	await wait_physics_frames(12)
	assert_true(_fishing.can_fish())
	assert_eq(_prompts.back(), "FISHING_PROMPT")
	_fishing.is_busy = func() -> bool: return true
	await wait_physics_frames(12)
	assert_false(_fishing.can_fish(), "somebody talks")
	assert_eq(_prompts.back(), "")
	_fishing.is_busy = Callable()
	_player.teleport(BANK + Vector3(0, 0.05, -14), 0.0)
	await wait_physics_frames(12)
	assert_false(_fishing.can_fish(), "too far from the ditch")
	assert_eq(_prompts.back(), "")
	_player.teleport(BANK + Vector3(0, 300.0, 0), 0.0)
	assert_false(_fishing.can_fish(), "indoors")


func test_without_bait_a_message_says_where_to_get_it() -> void:
	GameState.add_item(FishingRules.ROD)
	assert_false(_fishing.start())
	assert_false(_fishing.is_active())
	assert_eq(_count_messages("FISHING_NO_BAIT"), 1)
	assert_eq(_find_events(Fishing.EVENT_STARTED).size(), 0)


func test_the_interact_button_starts_at_the_bank() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.CORN, 2.0)
	GameState.add_item(FishingRules.BREAD, 1.0)
	await wait_physics_frames(12)
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	assert_eq(_fishing.state, Fishing.State.MENU, "two baits, so a choice")
	assert_eq(_fishing.get_baits(), [FishingRules.CORN, FishingRules.BREAD] as Array[StringName])
	assert_eq(_find_events(Fishing.EVENT_STARTED), [{"water": "ditch"}] as Array[Dictionary])
	assert_eq(_player.data.walk_speed, 0.0, "the player stands still")
	assert_false(_player.can_punch.call(), "no punching with a rod in the hands")
	var release := InputEventAction.new()
	release.action = "interact"
	Input.parse_input_event(release)
	await wait_physics_frames(3)
	Input.action_press("move_back")
	await wait_physics_frames(2)
	Input.action_release("move_back")
	await _tap("interact")
	assert_eq(_fishing.state, Fishing.State.READY)
	assert_eq(_fishing.bait, FishingRules.BREAD)
	await _tap("aim")
	assert_false(_fishing.is_active(), "aim stops")
	assert_gt(_player.data.walk_speed, 0.0)
	assert_true(_player.can_punch.call())


func test_a_roach_as_bait_explains_the_level() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.ROACH, 1.0)
	assert_true(_fishing.start())
	assert_eq(_fishing.state, Fishing.State.MENU)
	assert_false(_fishing.choose(FishingRules.ROACH))
	assert_eq(_count_messages("FISHING_PIKE_LEVEL"), 1)
	assert_eq(_fishing.state, Fishing.State.MENU)
	assert_eq(GameState.count_item(FishingRules.ROACH), 1.0, "the roach is kept")
	_set_level(5)
	assert_true(_fishing.choose(FishingRules.ROACH))
	assert_eq(_fishing.state, Fishing.State.READY)


func test_a_whole_catch() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.WORMS, 2.0)
	assert_true(_fishing.start())
	assert_eq(_fishing.state, Fishing.State.READY, "one bait needs no choice")
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	assert_eq(GameState.count_item(FishingRules.WORMS), 1.0, "a bite takes the bait")
	await _tap()
	assert_eq(_fishing.state, Fishing.State.REELING, "struck in time")
	var line := _fishing.distance
	await _reel_in()
	assert_eq(_fishing.state, Fishing.State.RESULT, "landed after %.1f m of line" % line)
	assert_eq(GameState.count_item(FishingRules.BREAM), 1.0)
	var caught := _find_events(Fishing.EVENT_CAUGHT)
	assert_eq(caught.size(), 1)
	assert_eq(caught[0]["fish"], "bream")
	assert_eq(caught[0]["bait"], "worms")
	assert_eq(caught[0]["water"], "ditch")
	var kilos: float = caught[0]["kilos"]
	assert_between(kilos, 0.5, 3.8)
	assert_eq(FishingRules.get_record(FishingRules.BREAM), kilos)
	assert_eq(FishingRules.get_total_kilos(), kilos)
	assert_eq(Skills.get_xp(Skills.FISHING), FishingRules.get_xp(_data, FishingRules.BREAM, kilos))
	assert_eq(_count_messages("FISHING_CATCH"), 1)
	assert_true(await _wait_for(Fishing.State.READY), "on with the next worm")
	# The second and last worm.
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	await _tap()
	await _reel_in()
	assert_eq(GameState.count_item(FishingRules.BREAM), 2.0)
	assert_eq(FishingRules.get_count(FishingRules.BREAM), 2)
	await wait_seconds(_data.result_seconds + 0.3)
	assert_false(_fishing.is_active(), "no bait left")
	assert_eq(_count_messages("FISHING_BAIT_GONE"), 1)
	assert_gt(_player.data.walk_speed, 0.0, "free to walk again")


func test_a_late_strike_loses_fish_and_bait() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.CORN, 3.0)
	_fishing.start()
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	assert_true(await _wait_for(Fishing.State.READY), "the bite passes")
	assert_eq(_count_messages("FISHING_MISSED"), 1)
	assert_eq(GameState.count_item(FishingRules.CORN), 2.0)
	assert_eq(_find_events(Fishing.EVENT_CAUGHT).size(), 0)


func test_pulling_in_before_a_bite_keeps_the_bait() -> void:
	_data.wait_seconds = Vector2(30.0, 40.0)
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.CORN, 1.0)
	_fishing.start()
	await wait_physics_frames(2)
	Input.action_press("attack")
	await wait_physics_frames(10)
	Input.action_release("attack")
	assert_true(await _wait_for(Fishing.State.WAITING))
	await _tap()
	assert_eq(_fishing.state, Fishing.State.READY)
	assert_eq(GameState.count_item(FishingRules.CORN), 1.0)
	assert_true(await _wait_for(Fishing.State.READY))
	Input.action_press("attack")
	await wait_physics_frames(10)
	Input.action_release("attack")
	assert_true(await _wait_for(Fishing.State.WAITING))
	_fishing.stop()
	assert_eq(GameState.count_item(FishingRules.CORN), 1.0, "stopping keeps it too")


func test_a_line_that_stays_tight_snaps() -> void:
	_data.reel_speed = 0.01
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.WORMS, 2.0)
	_fishing.start()
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	await _tap()
	Input.action_press("attack")
	assert_true(await _wait_for(Fishing.State.READY), "back to the start")
	assert_eq(_count_messages("FISHING_SNAPPED"), 1)
	assert_eq(GameState.count_item(FishingRules.BREAM), 0.0)


func test_a_slack_line_lets_the_fish_go() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.WORMS, 2.0)
	_fishing.start()
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	await _tap()
	assert_true(await _wait_for(Fishing.State.READY), "back to the start")
	assert_eq(_count_messages("FISHING_ESCAPED"), 1)
	assert_eq(GameState.count_item(FishingRules.BREAM), 0.0)


func test_junk_is_no_fish() -> void:
	_data.junk_chance = 1.0
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.BREAD, 2.0)
	_fishing.start()
	await wait_physics_frames(2)
	await _cast_and_wait_for_bite()
	await _tap()
	await _reel_in()
	assert_eq(_fishing.state, Fishing.State.RESULT)
	assert_eq(_count_messages("FISHING_JUNK_BOOT") + _count_messages("FISHING_JUNK_BIKE_FRAME"), 1)
	assert_eq(_find_events(Fishing.EVENT_CAUGHT).size(), 0)
	assert_eq(GameState.count_item(FishingRules.BREAD), 1.0)
	for fish in FishingRules.FISH:
		assert_eq(GameState.count_item(fish), 0.0)


func test_walking_off_or_losing_the_rod_stops() -> void:
	GameState.add_item(FishingRules.ROD)
	GameState.add_item(FishingRules.CORN, 1.0)
	assert_true(_fishing.start())
	GameState.take_item(FishingRules.ROD)
	await wait_physics_frames(2)
	assert_false(_fishing.is_active(), "the rod is gone")
	GameState.add_item(FishingRules.ROD)
	assert_true(_fishing.start())
	_player.teleport(BANK + Vector3(20, 0.05, 0), 0.0)
	await wait_physics_frames(2)
	assert_false(_fishing.is_active(), "brought somewhere else")
