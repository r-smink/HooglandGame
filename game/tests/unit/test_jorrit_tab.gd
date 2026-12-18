extends GutTest
## The kept LSD-zegel, taken from the action menu outside a mission: one tab is gone and the triphole opens; a win
## or a loss ends the trip (a loss leaves the hero a bit dizzy for a moment). Never during a mission.

const TAB: StringName = &"lsd_tab"


class FakeMissions:
	extends Missions


var _root: Node3D = null
var _player: Player = null
var _host: MinigameHost = null
var _missions: FakeMissions = null
var _trip: TabTrip = null


func before_each() -> void:
	GameState.reset()
	_root = add_child_autofree(Node3D.new())
	_player = load("res://player/player.tscn").instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(_player)
	_host = MinigameHost.new()
	_host.player = _player
	_root.add_child(_host)
	# Stays outside the tree, the real one wants a HUD, homes and people.
	_missions = autofree(FakeMissions.new())
	_trip = TabTrip.new()
	_trip.player = _player
	_trip.missions = _missions
	_trip.host = _host
	_trip.numbers = JorritEvening.get_section("free_trip")
	_root.add_child(_trip)
	watch_signals(EventBus)


func after_each() -> void:
	_host.close()
	GameState.reset()


func _get_game() -> Minigame:
	return _host.get_child(0).get_child(0) as Minigame


func test_taking_a_tab_starts_the_trip_and_uses_one_tab() -> void:
	GameState.add_item(TAB, 2.0)
	assert_true(_trip.take())
	assert_eq(GameState.count_item(TAB), 1.0, "one tab is gone")
	assert_true(_host.is_playing())
	assert_eq(_host.get_game_id(), &"trip_hole")
	assert_true(_trip.is_tripping())
	assert_false(_trip.take(), "one trip at a time")
	assert_eq(GameState.count_item(TAB), 1.0)


func test_a_won_trip_just_ends() -> void:
	GameState.add_item(TAB, 1.0)
	_trip.take()
	var game := _get_game()
	for i in int(game.call("get_hits")):
		game.call("press_key", game.get("current"))
	assert_false(_host.is_playing())
	assert_false(_trip.is_tripping())
	assert_false(_trip.is_dizzy())
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("TAB_TRIP_WON")])
	assert_eq(GameState.count_item(TAB), 0.0)


func test_a_lost_trip_ends_softer_and_the_dizziness_fades() -> void:
	GameState.add_item(TAB, 1.0)
	_trip.take()
	_get_game().end(false)
	assert_false(_host.is_playing())
	assert_false(_trip.is_tripping())
	assert_true(_trip.is_dizzy(), "a bit dizzy")
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("TAB_TRIP_LOST")])
	await wait_seconds(float(_trip.numbers.get("dizzy_seconds", 6.0)) + 0.3)
	assert_false(_trip.is_dizzy(), "and it fades")


func test_not_during_a_mission_nor_without_a_tab_nor_while_driving() -> void:
	assert_false(_trip.take())
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("TAB_NONE")])
	GameState.add_item(TAB, 1.0)
	_missions.run = MissionRun.new({"id": "story_16", "steps": []})
	assert_false(_trip.take())
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("TAB_NOT_IN_MISSION")])
	assert_false(_host.is_playing())
	assert_eq(GameState.count_item(TAB), 1.0, "the tab is kept")
	_missions.run = null
	assert_eq(_trip.get_refusal(), "")


func test_the_menu_entry_is_only_there_with_a_tab_and_choosing_it_takes_one() -> void:
	var wheel := ActionWheel.new()
	wheel.needs_mouse = false
	add_child_autofree(wheel)
	assert_false(_ids(wheel).has(&"tab"), "no tab, no entry")
	GameState.add_item(TAB, 1.0)
	assert_true(_ids(wheel).has(&"tab"))
	assert_true(wheel.open())
	assert_true(wheel.pick(&"tab"))
	assert_true(wheel.choose())
	await wait_process_frames(4)
	assert_true(_host.is_playing(), "the menu sends take_tab, the trip starts")
	assert_eq(GameState.count_item(TAB), 0.0)


func _ids(wheel: ActionWheel) -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry in wheel.get_entries():
		ids.append(StringName(str(entry.get("id", ""))))
	return ids


func test_the_trip_numbers_are_data_and_nothing_flashes() -> void:
	var numbers := JorritEvening.get_section("free_trip")
	assert_true(numbers.has("params"))
	assert_gt(float(numbers.get("dizzy_seconds", 0.0)), 0.0)
	assert_lte(float(numbers.get("dizzy_opacity", 1.0)), 0.5, "the dizziness is faint")
	GameState.add_item(TAB, 1.0)
	_trip.take()
	var swirl := _get_game().get_node("Swirl") as TripSwirl
	assert_lte(swirl.speed, 0.25, "the same slow spiral as in the garden")
