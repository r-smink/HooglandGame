extends GutTest
## Shops that close for the night, and going in with the app from Rick: the door, the alarm and the till.

const SHOP: StringName = &"ah"
const BAR: StringName = &"noot"
const FRIEND: StringName = &"rodel"
const HOUSEHOLDS: Array[StringName] = [&"rodel", &"degraaf", &"smink_koop", &"tolsma", &"vanleeuwen", &"smink_bik", &"kenn", &"vastenburg"]

var _root: Node3D
var _player: Player
var _homes: HomeManager
var _shops: NightShops
var _missions: Missions = null
var _crimes: Array[Array] = []
var _messages: Array[String] = []
var _events: Array[StringName] = []
var _witness: Witness = null


## A resident who may stand near the door.
class Witness:
	extends Node
	var sees: bool = false

	func _ready() -> void:
		add_to_group(Police.WITNESS_GROUP)

	func has_witness(_at: Vector3, _distance: float) -> bool:
		return sees


func before_each() -> void:
	GameState.reset()
	PriceList.reload()
	_crimes.clear()
	_messages.clear()
	_events.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	var camera: FollowCamera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = camera
	_root.add_child(_player)
	camera.follow_player(_player)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	_root.add_child(_homes)
	_witness = Witness.new()
	_root.add_child(_witness)
	DayNight.set_hour(12.0)
	_shops = NightShops.new()
	_shops.homes = _homes
	_shops.player = _player
	_root.add_child(_shops)
	# The test moves the clock and the alarm itself.
	_shops.set_physics_process(false)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.message_requested.connect(_on_message)
	EventBus.game_event.connect(_on_event)


func after_each() -> void:
	EventBus.crime_committed.disconnect(_on_crime)
	EventBus.message_requested.disconnect(_on_message)
	EventBus.game_event.disconnect(_on_event)
	if _missions != null:
		_shops.missions = null
		_missions.run = null
		_missions.free()
		_missions = null
	GameState.reset()


func _on_crime(kind: StringName, at: Vector3) -> void:
	_crimes.append([kind, at])


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_event(event: StringName, _data: Dictionary) -> void:
	_events.append(event)


func _set_hour(hour: float) -> void:
	DayNight.set_hour(hour)
	_shops.refresh()


## A mission that runs, without the scene of the missions.
func _start_mission() -> void:
	_missions = Missions.new()
	_missions.run = MissionRun.new({"id": "test", "steps": []})
	_shops.missions = _missions


func _use_door(household: StringName) -> void:
	_player.teleport(_homes.get_entrance(household), 0.0)
	_homes._door_zones[household].interact(_player)
	await _wait_for_door()


func _wait_for_door() -> void:
	await wait_physics_frames(3)
	while _homes.is_moving():
		await get_tree().physics_frame
	await wait_physics_frames(3)
	_shops.refresh()


## Goes in at night with the app, with the alarm still counting.
func _break_in(shop: StringName = SHOP) -> void:
	PhoneState.install_app(NightShops.RICK_APP)
	_set_hour(23.0)
	await _use_door(shop)


func test_open_and_closed_by_the_hour() -> void:
	var day := Vector2i(8, 21)
	assert_false(OpeningHours.is_open(day, 7.9))
	assert_true(OpeningHours.is_open(day, 8.0))
	assert_true(OpeningHours.is_open(day, 20.99))
	assert_false(OpeningHours.is_open(day, 21.0))
	assert_false(OpeningHours.is_open(day, 2.0))
	assert_eq(OpeningHours.get_minutes_left(day, 20.5), 30.0)
	assert_eq(OpeningHours.get_minutes_left(day, 22.0), INF)
	assert_eq(OpeningHours.format(8), "08:00")


func test_a_bar_is_open_across_midnight() -> void:
	var bar := Vector2i(15, 2)
	assert_false(OpeningHours.is_open(bar, 14.9))
	assert_true(OpeningHours.is_open(bar, 15.0))
	assert_true(OpeningHours.is_open(bar, 23.9))
	assert_true(OpeningHours.is_open(bar, 0.0))
	assert_true(OpeningHours.is_open(bar, 1.9))
	assert_false(OpeningHours.is_open(bar, 2.0))
	assert_false(OpeningHours.is_open(bar, 10.0))
	assert_almost_eq(OpeningHours.get_minutes_left(bar, 23.0), 180.0, 0.01)
	assert_almost_eq(OpeningHours.get_minutes_left(bar, 1.5), 30.0, 0.01)


func test_hours_come_from_the_place_or_from_its_kind() -> void:
	var homes := HomeManager.load_homes()
	assert_eq(OpeningHours.get_hours(SHOP, homes[SHOP]), Vector2i(8, 21))
	assert_eq(OpeningHours.get_hours(BAR, homes[BAR]), Vector2i(15, 2))
	assert_eq(OpeningHours.get_hours(&"supermarket", homes[&"supermarket"]), OpeningHours.DATA.hours[&"supermarket"], "No field: its kind")
	assert_eq(OpeningHours.get_hours(&"new_shop", {"shop": true}), OpeningHours.DATA.hours[&"shop"])
	assert_eq(OpeningHours.get_hours(&"new_shop", {"shop": true, "hours": [6, 23]}), Vector2i(6, 23))
	assert_eq(OpeningHours.get_hours(&"new_shop", {"shop": true, "hours": [0, 24]}), OpeningHours.ALWAYS)
	assert_eq(OpeningHours.get_hours(&"new_shop", {"shop": true, "hours": "always"}), OpeningHours.DATA.hours[&"shop"], "Broken field")
	assert_eq(OpeningHours.get_hours(&"somebody", {}), OpeningHours.ALWAYS)
	for kind: StringName in OpeningHours.DATA.kinds.values():
		assert_true(OpeningHours.DATA.hours.has(kind), kind)


func test_every_shop_closes_and_no_home_does() -> void:
	var homes := HomeManager.load_homes()
	for household in homes:
		var is_home := household in HOUSEHOLDS or household == &"farm"
		assert_eq(OpeningHours.can_close(household, homes[household]), not is_home, household)
		assert_eq(_shops.can_close(household), not is_home, household)
	for hour: float in [0.0, 3.0, 4.5, 12.0, 23.0]:
		DayNight.set_hour(hour)
		for household in HOUSEHOLDS:
			assert_true(_shops.is_open_now(household), household)
	DayNight.set_hour(4.5)
	for household in homes:
		if household not in HOUSEHOLDS and household != &"farm":
			assert_false(_shops.is_open_now(household), "%s is closed in the dead of night" % household)


func test_an_open_door_lets_the_hero_in() -> void:
	_set_hour(12.0)
	assert_false(_homes.is_door_closed(SHOP))
	assert_eq(_homes._door_zones[SHOP].prompt_key, "PROMPT_ENTER_SHOP")
	assert_eq(_homes._door_signs[SHOP].text, "OPEN")
	await _use_door(SHOP)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_false(_shops.is_night_inside())
	assert_false(_shops.is_counting())
	assert_eq(_crimes.size(), 0)


func test_a_closed_door_refuses() -> void:
	_set_hour(23.0)
	assert_true(_homes.is_door_closed(SHOP))
	assert_eq(_homes._door_zones[SHOP].prompt_key, "Gesloten - open om 08:00")
	assert_eq(_homes._door_signs[SHOP].text, "GESLOTEN")
	assert_false(_homes.is_door_closed(BAR), "The bar is open until two")
	await _use_door(SHOP)
	assert_false(_homes.is_inside())
	assert_has(_messages, "Gesloten - open om 08:00")
	assert_eq(_crimes.size(), 0)
	_set_hour(3.0)
	assert_true(_homes.is_door_closed(BAR))
	assert_eq(_homes._door_zones[BAR].prompt_key, "Gesloten - open om 15:00")
	_set_hour(9.0)
	assert_false(_homes.is_door_closed(SHOP))
	assert_eq(_homes._door_zones[SHOP].prompt_key, "PROMPT_ENTER_SHOP")


func test_homes_of_friends_never_close_and_never_open_with_the_app() -> void:
	PhoneState.install_app(NightShops.RICK_APP)
	_set_hour(3.0)
	for household in HOUSEHOLDS:
		assert_false(_homes.is_door_closed(household), household)
		assert_false(_shops.can_break_in(household), household)
		assert_false(_homes._door_signs.has(household), "No board at a home")
	await _use_door(FRIEND)
	assert_eq(_homes.get_current_home(), FRIEND)
	assert_false(_shops.is_counting())
	assert_false(_shops.is_night_inside())
	assert_false(_homes.is_dark())
	assert_eq(_crimes.size(), 0)


func test_nothing_closes_during_a_mission() -> void:
	_start_mission()
	_set_hour(23.0)
	assert_true(_shops.is_open_now(SHOP))
	assert_false(_homes.is_door_closed(SHOP))
	await _use_door(SHOP)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_false(_shops.is_night_inside(), "The lights are on")
	_set_hour(23.9)
	await wait_physics_frames(40)
	assert_eq(_homes.get_current_home(), SHOP, "Nobody is walked out during a mission")
	assert_eq(_messages.size(), 0)


func test_the_hero_is_warned_and_walked_out_at_closing_time() -> void:
	_set_hour(20.0)
	await _use_door(SHOP)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_eq(_messages.size(), 0)
	_set_hour(20.7)
	assert_eq(_messages, ["We sluiten om 21:00. Rustig aan, je hebt nog even."] as Array[String])
	_set_hour(20.9)
	assert_eq(_messages.size(), 1, "Told once")
	_set_hour(21.01)
	assert_eq(_messages.size(), 2)
	await _wait_for_door()
	assert_false(_homes.is_inside(), "Walked out, never locked in")
	assert_lt(_player.global_position.distance_to(_homes.get_entrance(SHOP)), 2.0)
	assert_eq(_messages.size(), 2)
	assert_eq(_crimes.size(), 0)
	assert_true(_homes.is_door_closed(SHOP))


func test_a_start_inside_at_night_still_works() -> void:
	_set_hour(23.0)
	_player.teleport(_homes.get_entrance(SHOP), 0.0)
	await _homes.enter(SHOP)
	await _wait_for_door()
	assert_eq(_homes.get_current_home(), SHOP, "enter() always works, as the start option --home does")
	await wait_physics_frames(30)
	_shops.refresh()
	assert_eq(_homes.get_current_home(), SHOP, "Not walked out")
	assert_true(_shops.is_night_inside())
	assert_false(_shops.is_counting(), "No alarm without the door")
	assert_eq(_shops.take_till(SHOP), 0.0)
	await _homes.leave()
	assert_false(_homes.is_inside(), "Leaving is always possible")


func test_the_app_opens_a_closed_door() -> void:
	_set_hour(23.0)
	assert_false(_shops.can_break_in(SHOP), "Not without the app")
	PhoneState.install_app(NightShops.RICK_APP)
	_shops.refresh()
	assert_true(_shops.can_break_in(SHOP))
	assert_eq(_homes._door_zones[SHOP].prompt_key, "E - Openen met de telefoon")
	await _use_door(SHOP)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_true(_shops.is_night_inside())
	assert_true(_homes.is_dark())
	assert_true(_shops.is_counting())
	assert_eq(_shops.get_alarm_shop(), SHOP)
	assert_has(_events, NightShops.EVENT_OPENED)
	assert_has(_events, NightShops.EVENT_ALARM)
	assert_eq(_crimes.size(), 0, "Nobody saw it")
	_set_hour(13.0)
	assert_false(_shops.can_break_in(SHOP), "By day it is a shop like any other")


func test_a_dark_shop_gets_its_light_back() -> void:
	await _break_in()
	var lamps := _homes.get_interior().find_children("*", "OmniLight3D", true, false)
	var dimmed := 0
	for node in lamps:
		var lamp := node as OmniLight3D
		if lamp.has_meta(HomeManager.BASE_ENERGY):
			dimmed += 1
			assert_almost_eq(lamp.light_energy, float(lamp.get_meta(HomeManager.BASE_ENERGY)) * OpeningHours.DATA.lamp_share, 0.0001)
	assert_gt(dimmed, 0)
	assert_not_null(_homes.get_interior().get_node_or_null("NightTill"))
	await _homes.leave()
	_shops.refresh()
	assert_false(_homes.is_dark())
	assert_false(_shops.is_night_inside())
	for node in lamps:
		var lamp := node as OmniLight3D
		if is_instance_valid(lamp) and lamp.has_meta(HomeManager.BASE_ENERGY):
			assert_almost_eq(lamp.light_energy, float(lamp.get_meta(HomeManager.BASE_ENERGY)), 0.0001)


func test_the_alarm_counts_down_to_the_siren() -> void:
	await _break_in()
	var seconds := _shops.get_alarm_seconds()
	assert_eq(seconds, OpeningHours.DATA.alarm_seconds_big, "A supermarket is a big shop")
	_crimes.clear()
	_shops.update_alarm(10.0)
	assert_almost_eq(_shops.get_alarm_left(), seconds - 10.0, 0.001)
	_shops.add_penalty(2.0)
	assert_almost_eq(_shops.get_alarm_left(), seconds - 12.0, 0.001)
	assert_true(_shops.is_counting())
	assert_false(_shops.is_ringing())
	assert_eq(_crimes.size(), 0)
	watch_signals(_shops)
	_shops.update_alarm(seconds)
	assert_signal_emitted_with_parameters(_shops, "alarm_triggered", [SHOP])
	assert_false(_shops.is_counting())
	assert_true(_shops.is_ringing())
	assert_eq(_shops.get_siren_shop(), SHOP)
	assert_eq(_crimes, [[OpeningHours.DATA.alarm_crime, _homes.get_entrance(SHOP)]], "This one counts for sure")
	assert_has(_events, NightShops.EVENT_ALARM_TRIGGERED)
	_shops.update_alarm(OpeningHours.DATA.siren_seconds + 1.0)
	assert_false(_shops.is_ringing(), "The siren stops after a while")
	assert_eq(_crimes.size(), 1)


func test_an_alarm_that_went_off_locks_the_shop_for_the_night() -> void:
	await _break_in()
	_shops.update_alarm(_shops.get_alarm_seconds() + 1.0)
	assert_true(NightShopState.has(SHOP, NightShopState.LOCKED))
	assert_false(_shops.disarm(), "Too late")
	assert_false(_shops.is_silent(SHOP))
	assert_eq(_shops.take_till(SHOP), 0.0, "The till is locked")
	assert_eq(_shops.grab_goods(SHOP).size(), 0)
	assert_eq(_shops.get_till_prompt(SHOP), "De kassa zit op slot")
	assert_eq(GameState.get_euros(), 50.0)
	await _homes.leave()
	assert_false(_homes.is_inside(), "Leaving is always possible")
	_shops.refresh()
	assert_false(_shops.can_break_in(SHOP))
	assert_string_contains(_homes._door_zones[SHOP].prompt_key, "het alarm is afgegaan")
	await _use_door(SHOP)
	assert_false(_homes.is_inside())
	assert_true(_shops.can_break_in(&"nettorama"), "Other shops are still there")
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	_set_hour(2.0)
	assert_false(_shops.can_break_in(SHOP), "The same night after midnight")
	_set_hour(23.0)
	assert_true(_shops.can_break_in(SHOP), "The next night")


func test_switching_the_alarm_off_makes_the_shop_silent() -> void:
	await _break_in()
	_crimes.clear()
	assert_false(_shops.is_silent(SHOP))
	assert_eq(_shops.take_till(SHOP), 0.0, "Not while the alarm counts")
	assert_eq(_shops.get_till_prompt(SHOP), "E - Alarm uitzetten met de telefoon")
	watch_signals(_shops)
	assert_true(_shops.disarm())
	assert_signal_emitted_with_parameters(_shops, "alarm_stopped", [SHOP])
	assert_false(_shops.is_counting())
	assert_true(_shops.is_silent(SHOP))
	_shops.update_alarm(600.0)
	assert_false(_shops.is_ringing())
	assert_eq(_crimes.size(), 0, "No siren, no crime")
	assert_true(NightShopState.has(SHOP, NightShopState.OFF))
	await _homes.leave()
	_shops.refresh()
	assert_eq(_crimes.size(), 0, "Leaving with empty hands is nothing")
	await _use_door(SHOP)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_false(_shops.is_counting(), "It stays off for the night")


func test_the_till_gives_a_share_once_per_night() -> void:
	await _break_in()
	_shops.disarm()
	var till := float(PriceList.get_shop(SHOP)["till"])
	assert_eq(_shops.get_till(SHOP), floorf(till * OpeningHours.DATA.till_share))
	assert_gt(_shops.get_till(SHOP), 0.0)
	assert_lt(_shops.get_till(SHOP), till)
	assert_eq(_shops.get_till_prompt(SHOP), "E vasthouden - Kassa leeghalen")
	assert_eq(_shops.take_till(SHOP), _shops.get_till(SHOP))
	assert_eq(GameState.get_euros(), 50.0 + _shops.get_till(SHOP))
	assert_has(_events, NightShops.EVENT_BURGLED)
	assert_eq(_shops.take_till(SHOP), 0.0, "Once")
	assert_eq(GameState.get_euros(), 50.0 + _shops.get_till(SHOP))
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	_set_hour(1.0)
	assert_true(_shops.is_silent(SHOP), "Still the same night")
	assert_eq(_shops.take_till(SHOP), 0.0)
	_set_hour(23.0)
	assert_false(NightShopState.has(SHOP, NightShopState.TILL), "A new night")
	assert_eq(_shops.take_till(SHOP), 0.0, "But the alarm is on again")


func test_a_few_goods_can_be_grabbed_once() -> void:
	await _break_in()
	_shops.disarm()
	_shops.take_till(SHOP)
	assert_eq(_shops.get_till_prompt(SHOP), "E vasthouden - Wat spullen meenemen")
	var taken := _shops.grab_goods(SHOP)
	var count := 0
	for item in taken:
		assert_has(PriceList.get_shop_goods(SHOP), item)
		assert_eq(GameState.count_item(item), float(taken[item]))
		count += taken[item]
	assert_between(count, OpeningHours.DATA.grab_count.x, OpeningHours.DATA.grab_count.y)
	assert_eq(_shops.grab_goods(SHOP).size(), 0, "Once")
	assert_eq(_shops.get_till_prompt(SHOP), "Hier valt vannacht niets meer te halen")
	for item in _shops.get_grab_goods(BAR):
		assert_false(PriceList.is_alcohol(item), "A glass is never carried: %s" % item)
	assert_gt(_shops.get_grab_goods(BAR).size(), 0)


func test_the_till_needs_the_button_held() -> void:
	await _break_in()
	_shops.disarm()
	var counter := _homes.get_spot(SHOP, "counter")
	_player.teleport(counter.origin, 0.0)
	_shops.use_till()
	assert_true(_shops.is_holding())
	_shops.update_hold(OpeningHours.DATA.till_seconds * 0.5, true)
	assert_almost_eq(_shops.get_hold_share(), 0.5, 0.001)
	_shops.update_hold(0.1, false)
	assert_false(_shops.is_holding(), "Let go: all over again")
	assert_eq(GameState.get_euros(), 50.0)
	_shops.use_till()
	_shops.update_hold(OpeningHours.DATA.till_seconds * 0.6, true)
	_shops.update_hold(OpeningHours.DATA.till_seconds * 0.6, true)
	assert_false(_shops.is_holding())
	assert_eq(GameState.get_euros(), 50.0 + _shops.get_till(SHOP))
	_shops.use_till()
	assert_true(_shops.is_holding(), "Next: the shelves")
	_player.teleport(counter.origin + Vector3(0, 0, 9), 0.0)
	_shops.update_hold(0.1, true)
	assert_false(_shops.is_holding(), "Walked away")
	_player.teleport(counter.origin, 0.0)
	_shops.use_till()
	_shops.update_hold(OpeningHours.DATA.grab_seconds + 0.1, true)
	assert_true(NightShopState.has(SHOP, NightShopState.GOODS))


func test_going_in_is_a_crime_only_when_somebody_sees_it() -> void:
	_witness.sees = true
	await _break_in()
	assert_eq(_crimes, [[OpeningHours.DATA.burglary_crime, _homes.get_entrance(SHOP)]])
	_shops.disarm()
	await _homes.leave()
	_shops.refresh()
	assert_eq(_crimes.size(), 1, "Out with empty hands is nothing, also when seen")


func test_leaving_with_loot_is_a_crime_only_when_somebody_sees_it() -> void:
	await _break_in()
	_shops.disarm()
	_shops.take_till(SHOP)
	await _homes.leave()
	_shops.refresh()
	assert_eq(_crimes.size(), 0, "Unseen")
	_witness.sees = true
	await _use_door(SHOP)
	assert_eq(_crimes.size(), 1, "Seen going in")
	await _homes.leave()
	_shops.refresh()
	assert_eq(_crimes.size(), 1, "No loot this time")
	_witness.sees = false
	await _use_door(SHOP)
	_shops.grab_goods(SHOP)
	_witness.sees = true
	await _homes.leave()
	_shops.refresh()
	assert_eq(_crimes, [[OpeningHours.DATA.burglary_crime, _homes.get_entrance(SHOP)], [OpeningHours.DATA.burglary_crime, _homes.get_entrance(SHOP)]])
	_shops.refresh()
	assert_eq(_crimes.size(), 2)


func test_in_the_morning_the_hero_is_a_customer_again() -> void:
	await _break_in()
	_shops.disarm()
	_messages.clear()
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	_set_hour(8.1)
	assert_eq(_homes.get_current_home(), SHOP)
	assert_false(_shops.is_night_inside())
	assert_false(_homes.is_dark())
	assert_eq(_messages.size(), 1)
	assert_null(_homes.get_interior().get_node_or_null("NightTill"))
	await wait_physics_frames(40)
	_shops.refresh()
	assert_eq(_homes.get_current_home(), SHOP, "Not walked out")
	assert_eq(_shops.take_till(SHOP), 0.0)


func test_the_morning_ends_a_running_alarm() -> void:
	await _break_in()
	_crimes.clear()
	_set_hour(8.1)
	assert_false(_shops.is_counting())
	_shops.update_alarm(600.0)
	assert_false(_shops.is_ringing())
	assert_eq(_crimes.size(), 0)


func test_the_night_is_saved_and_a_broken_save_starts_clean() -> void:
	DayNight.set_hour(23.0)
	NightShopState.add(SHOP, NightShopState.OFF)
	NightShopState.add(SHOP, NightShopState.TILL)
	NightShopState.add(BAR, NightShopState.LOCKED)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	assert_false(NightShopState.has(SHOP, NightShopState.TILL))
	GameState.from_dictionary(saved)
	assert_true(NightShopState.has(SHOP, NightShopState.OFF))
	assert_true(NightShopState.has(SHOP, NightShopState.TILL))
	assert_false(NightShopState.has(SHOP, NightShopState.LOCKED))
	assert_eq(NightShopState.get_shops(NightShopState.LOCKED), [BAR] as Array[StringName])
	for broken: Variant in ["x", 4, [], {"night": "x"}, {"night": NightShopState.get_night(), "shops": []}]:
		GameState.extra[NightShopState.KEY] = broken
		assert_false(NightShopState.has(SHOP, NightShopState.OFF))
		NightShopState.add(SHOP, NightShopState.OFF)
		assert_true(NightShopState.has(SHOP, NightShopState.OFF))
