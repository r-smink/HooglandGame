extends GutTest
## The app from Rick on the phone: the game that switches an alarm off.

const SHOP: StringName = &"hamse"
const BIG_SHOP: StringName = &"ah"

var _homes: HomeManager
var _shops: NightShops
var _app: RickDoorsApp
var _crimes: Array[StringName] = []


func before_each() -> void:
	GameState.reset()
	_crimes.clear()
	_homes = load("res://homes/home_manager.tscn").instantiate()
	add_child_autofree(_homes)
	_shops = NightShops.new()
	_shops.homes = _homes
	add_child_autofree(_shops)
	_shops.set_physics_process(false)
	_app = RickDoorsApp.new()
	_app.night_shops = _shops
	_app.size = Phone.SCREEN_SIZE
	add_child_autofree(_app)
	EventBus.crime_committed.connect(_on_crime)


func after_each() -> void:
	EventBus.crime_committed.disconnect(_on_crime)
	GameState.reset()


func _on_crime(kind: StringName, _at: Vector3) -> void:
	_crimes.append(kind)


func _aim(game: LockGame, is_inside: bool) -> void:
	if is_inside:
		game.marker = game.zone_start + game.zone_size * 0.5
	else:
		game.marker = game.zone_start + game.zone_size + 0.01 if game.zone_start < 0.5 else game.zone_start - 0.01


func test_the_app_is_only_there_after_rick_installed_it() -> void:
	assert_eq(_app.get_id(), &"rick_doors")
	assert_eq(_app.get_title(), "Sleutelbos")
	assert_false(_app.is_installed())
	PhoneState.install_app(&"rick")
	assert_true(_app.is_installed())
	assert_true(_app.get_glyph().length() <= 2)
	assert_has(Phone.APPS, "res://phone/apps/rick_doors_app.gd")


func test_the_marker_runs_to_and_fro() -> void:
	var game := LockGame.new()
	game.start(3, 0.2, 1.0, 0.8, 1.2, 7)
	assert_eq(game.marker, 0.0)
	game.update(0.25)
	assert_almost_eq(game.marker, 0.25, 0.0001)
	game.update(0.5)
	assert_almost_eq(game.marker, 0.75, 0.0001)
	game.update(0.5)
	assert_almost_eq(game.marker, 0.75, 0.0001, "Bounced off the end")
	game.update(1.0)
	assert_almost_eq(game.marker, 0.25, 0.0001, "And off the start")
	for i in 500:
		game.update(0.013)
		assert_between(game.marker, 0.0, 1.0)


func test_hits_make_the_zone_smaller_and_the_marker_faster() -> void:
	var game := LockGame.new()
	game.start(3, 0.2, 1.0, 0.8, 1.2, 7)
	assert_false(game.is_in_zone(), "Never a free hit at the start")
	_aim(game, false)
	assert_false(game.press())
	assert_eq(game.misses, 1)
	assert_eq(game.hits, 0)
	assert_almost_eq(game.zone_size, 0.2, 0.0001, "A miss changes nothing")
	_aim(game, true)
	assert_true(game.press())
	assert_eq(game.hits, 1)
	assert_almost_eq(game.zone_size, 0.16, 0.0001)
	assert_almost_eq(game.speed, 1.2, 0.0001)
	assert_false(game.is_in_zone(), "The zone moved away from the marker")
	assert_between(game.zone_start, 0.0, 1.0 - game.zone_size)
	_aim(game, true)
	assert_true(game.press())
	assert_false(game.is_done())
	_aim(game, true)
	assert_true(game.press())
	assert_true(game.is_done())
	assert_false(game.press(), "Over")
	var before := game.marker
	game.update(0.3)
	assert_eq(game.marker, before)


func test_a_big_shop_has_a_harder_lock() -> void:
	var data := OpeningHours.DATA
	var small := LockGame.create(data, false, 3)
	var big := LockGame.create(data, true, 3)
	assert_gte(big.rounds, small.rounds)
	assert_lt(big.zone_size, small.zone_size)
	assert_gt(big.speed, small.speed)
	assert_true(_shops.is_big(BIG_SHOP))
	assert_false(_shops.is_big(SHOP))
	assert_gte(small.rounds, 3)
	assert_gt(data.alarm_seconds, small.rounds * 2.0 / small.speed, "Enough time for every round, with some misses")


func test_nothing_to_do_without_an_alarm() -> void:
	_app.tick(1.0)
	assert_null(_app.get_game())
	_app.press()
	assert_false(_app.get_node("List/Stop").visible)
	assert_eq(_app.get_badge(), 0)


func test_stopping_in_the_green_zone_switches_the_alarm_off() -> void:
	_shops.start_alarm(SHOP)
	_app.opened()
	assert_eq(_app.get_badge(), 1)
	var game := _app.get_game()
	assert_not_null(game)
	assert_eq(game.rounds, OpeningHours.DATA.rounds)
	assert_true(_app.get_node("List/Stop").visible)
	_aim(game, true)
	_app.press()
	assert_eq(game.hits, 0, "The first moment does not count, so a held button is no hit")
	_app.tick(OpeningHours.DATA.grace_seconds + 0.01)
	for i in game.rounds:
		assert_true(_shops.is_counting())
		_aim(game, true)
		_app.press()
	assert_false(_shops.is_counting())
	assert_false(_shops.is_ringing())
	assert_true(NightShopState.has(SHOP, NightShopState.OFF))
	assert_eq(_app.get_result(), RickDoorsApp.Result.OFF)
	assert_eq(_crimes.size(), 0)
	_app.tick(0.1)
	assert_null(_app.get_game())
	assert_eq(_app.get_result(), RickDoorsApp.Result.OFF, "Stays on screen for a moment")
	_app.tick(RickDoorsApp.RESULT_SECONDS)
	assert_eq(_app.get_result(), RickDoorsApp.Result.NONE)


func test_a_miss_costs_time() -> void:
	_shops.start_alarm(BIG_SHOP)
	_app.tick(1.0)
	var game := _app.get_game()
	assert_eq(game.rounds, OpeningHours.DATA.rounds_big)
	var left := _shops.get_alarm_left()
	_aim(game, false)
	_app.press()
	assert_almost_eq(_shops.get_alarm_left(), left - OpeningHours.DATA.miss_seconds, 0.001)
	assert_eq(game.hits, 0)
	assert_true(_shops.is_counting())


func test_too_late_is_shown_and_counts_as_a_crime() -> void:
	_shops.start_alarm(SHOP)
	_app.tick(1.0)
	_shops.update_alarm(_shops.get_alarm_seconds() + 1.0)
	assert_true(_shops.is_ringing())
	_app.tick(0.1)
	assert_eq(_app.get_result(), RickDoorsApp.Result.LATE)
	assert_null(_app.get_game())
	_app.press()
	assert_true(NightShopState.has(SHOP, NightShopState.LOCKED))
	assert_false(NightShopState.has(SHOP, NightShopState.OFF))
	assert_eq(_crimes, [OpeningHours.DATA.alarm_crime] as Array[StringName])


func test_misses_alone_can_set_the_alarm_off() -> void:
	_shops.start_alarm(SHOP)
	_app.tick(1.0)
	for i in 40:
		if _app.get_game() == null:
			break
		_aim(_app.get_game(), false)
		_app.press()
		_shops.update_alarm(0.0)
		_app.tick(0.0)
	assert_true(_shops.is_ringing())
