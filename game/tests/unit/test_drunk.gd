extends GutTest
## Drinking at a bar, the level in glasses and what it does to the screen, the legs and the steering wheel.

const BAR: Dictionary = {
	"door": "peut_pump", "yaw": 0, "wall": 1.2, "sign": "Testkroeg", "color": "5a3a22", "shop": true,
	"spots": {"entrance": [0, 0, -1, 0], "counter": [0, 0, -2, 0], "cashier": [0, 0, -4, 180]},
	"goods": [
		{"item": "test_beer", "name": "Biertje", "group": "Tap", "price": 1.0, "alcohol": 1.0, "stamina": 5},
		{"item": "test_wine", "name": "Wijn", "group": "Tap", "price": 1.0, "alcohol": 1.2},
		{"item": "test_strong", "name": "Borrel", "group": "Tap", "price": 1.0, "alcohol": 1.5},
		{"item": "test_water", "name": "Glas water", "group": "Fris", "price": 0.5, "sober": 0.6},
		{"item": "test_toast", "name": "Tosti", "group": "Eten", "price": 1.0, "health": 20},
	],
}
const HOME := Vector3(40, 0, 10)

var _root: Node3D
var _player: Player
var _economy: Economy
var _drunk: Drunk
var _shop: Shop
var _events: Array[Dictionary] = []
var _crimes: Array[StringName] = []
var _messages: Array[String] = []
var _amounts: Array[float] = []


func before_each() -> void:
	GameState.reset()
	Drunk.reduced_motion = false
	PriceList.reload()
	PriceList.add_shop(&"testbar", BAR)
	GameState.earn(450.0)
	_events.clear()
	_crimes.clear()
	_messages.clear()
	_amounts.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	_shop = Shop.new()
	_shop.shop_id = &"testbar"
	_root.add_child(_shop)
	EventBus.game_event.connect(_on_game_event)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.message_requested.connect(_on_message)
	EventBus.drunk_changed.connect(_on_drunk_changed)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.crime_committed.disconnect(_on_crime)
	EventBus.message_requested.disconnect(_on_message)
	EventBus.drunk_changed.disconnect(_on_drunk_changed)
	for action: String in ["move_forward", "sprint", "vehicle_accelerate"]:
		Input.action_release(action)
	Drunk.reduced_motion = false
	PriceList.reload()
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _on_crime(kind: StringName, _at: Vector3) -> void:
	_crimes.append(kind)


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_drunk_changed(amount: float) -> void:
	_amounts.append(amount)


func _add_world(with_economy: bool = false) -> void:
	_player = load("res://player/player.tscn").instantiate()
	_root.add_child(_player)
	if with_economy:
		_economy = load("res://economy/economy.tscn").instantiate()
		_economy.player = _player
		_root.add_child(_economy)
	_drunk = load("res://drunk/drunk.tscn").instantiate()
	_drunk.player = _player
	_root.add_child(_drunk)
	await wait_physics_frames(10)


func _has_message(key: String) -> bool:
	return tr(key) in _messages


func _get_blur(parameter: String) -> float:
	return float(((_drunk.get_node("%Blur") as ColorRect).material as ShaderMaterial).get_shader_parameter(parameter))


# --- The bar --------------------------------------------------------------------------------

func test_a_glass_is_paid_and_drunk_at_the_counter() -> void:
	assert_true(_shop.buy(&"test_beer"))
	assert_eq(GameState.get_euros(), 499.0)
	assert_eq(GameState.count_item(&"test_beer"), 0.0, "Never in the pockets")
	assert_eq(_events[0], {"event": &"drank", "data": {"item": &"test_beer", "alcohol": 1.0, "shop": "testbar"}})
	assert_eq(_events[1]["event"], &"bought")
	assert_true(_shop.buy(&"test_water"))
	assert_eq(GameState.count_item(&"test_water"), 1.0, "Everything else is carried as before")
	assert_eq(_events.size(), 3)
	assert_false(&"test_beer" in PriceList.get_edible())
	assert_true(&"test_water" in PriceList.get_edible())


func test_glasses_differ_per_drink() -> void:
	assert_eq(PriceList.get_alcohol(&"test_beer"), 1.0)
	assert_eq(PriceList.get_alcohol(&"test_wine"), 1.2)
	assert_eq(PriceList.get_alcohol(&"test_strong"), 1.5)
	assert_eq(PriceList.get_alcohol(&"test_water"), 0.0)
	assert_eq(PriceList.get_alcohol(&"coffee"), 0.0)


func test_health_and_stamina_of_a_glass_still_count() -> void:
	await _add_world(true)
	_player.stamina.current = 50.0
	_shop.buy(&"test_beer")
	assert_almost_eq(_player.stamina.current, 55.0, 0.01)
	assert_almost_eq(Drunk.get_glasses(), 1.0, 0.001)


func test_menu_says_that_it_is_drunk_here_and_the_bartender_talks_now_and_then() -> void:
	await _add_world()
	var menu: ShopMenu = add_child_autofree(load("res://economy/shop_menu.tscn").instantiate())
	menu.open(_shop)
	var goods: Node = menu.get_node("%Goods")
	var status: Label = menu.get_node("%Status")
	var beer: Button = goods.get_child(1)
	assert_eq(beer.text, "€ 1,00   Biertje   (+5 energie, drink je hier op)")
	assert_eq((goods.get_child(2) as Button).text, "€ 1,00   Wijn   (drink je hier op)")
	assert_eq((goods.get_child(5) as Button).text, "€ 0,50   Glas water")
	beer.pressed.emit()
	assert_eq(status.text, "Biertje: proost!")
	assert_eq(beer.text, "€ 1,00   Biertje   (+5 energie, drink je hier op)", "No count of what is owned")
	beer.pressed.emit()
	assert_string_starts_with(status.text, "Biertje: proost! '")
	beer.pressed.emit()
	assert_eq(status.text, "Biertje: proost!", "Not every time")
	menu.close()
	assert_false(get_tree().paused)
	assert_almost_eq(Drunk.get_glasses(), 3.0, 0.001)


func test_bartender_refuses_who_has_had_enough() -> void:
	await _add_world()
	Drunk.set_glasses(Drunk.DATA.refuse_from - 0.5)
	assert_false(Drunk.is_cut_off())
	assert_true(_shop.buy(&"test_beer"))
	assert_true(Drunk.is_cut_off())
	var euros := GameState.get_euros()
	assert_false(_shop.buy(&"test_beer"))
	assert_eq(GameState.get_euros(), euros, "Nothing is paid")
	assert_true(_shop.buy(&"test_water"), "Water is still sold")
	var menu: ShopMenu = add_child_autofree(load("res://economy/shop_menu.tscn").instantiate())
	menu.open(_shop)
	(menu.get_node("%Goods").get_child(1) as Button).pressed.emit()
	assert_string_contains((menu.get_node("%Status") as Label).text, "Jij hebt genoeg gehad")
	menu.close()


# --- The level ------------------------------------------------------------------------------

func test_level_is_saved_and_falls_with_time() -> void:
	await _add_world()
	_shop.buy(&"test_strong")
	_shop.buy(&"test_wine")
	assert_almost_eq(float(GameState.extra["drunk"]), 2.7, 0.001)
	var saved := GameState.to_dictionary()
	GameState.reset()
	assert_eq(Drunk.get_glasses(), 0.0)
	GameState.from_dictionary(JSON.parse_string(JSON.stringify(saved)))
	assert_almost_eq(Drunk.get_glasses(), 2.7, 0.001)
	await wait_physics_frames(120)
	assert_almost_eq(Drunk.get_glasses(), 2.7 - 2.0 / Drunk.DATA.glass_seconds, 0.0005)
	assert_eq(Drunk.DATA.glass_seconds, 720.0, "One glass per twelve minutes")
	Drunk.set_glasses(0.001)
	await wait_physics_frames(60)
	assert_eq(Drunk.get_glasses(), 0.0)
	assert_eq(_amounts[-1], 0.0)
	assert_true(_has_message("DRUNK_SOBER"))
	GameState.extra["drunk"] = "broken"
	assert_eq(Drunk.get_glasses(), 0.0, "A broken save is sober")


func test_amount_is_told_from_zero_to_one() -> void:
	await _add_world()
	assert_eq(_amounts, [0.0] as Array[float])
	_shop.buy(&"test_beer")
	await wait_physics_frames(2)
	assert_almost_eq(_amounts[-1], 1.0 / Drunk.DATA.pass_out_from, 0.01)
	Drunk.set_glasses(100.0)
	assert_eq(Drunk.get_amount(), 1.0)


func test_tipsy_is_only_a_line() -> void:
	await _add_world()
	_shop.buy(&"test_beer")
	_shop.buy(&"test_beer")
	await wait_physics_frames(5)
	assert_true(_has_message("DRUNK_TIPSY"))
	assert_false(_has_message("DRUNK_WOBBLY"))
	assert_eq(Drunk.get_effect(), 0.0)
	assert_false((_drunk.get_node("%Blur") as ColorRect).visible)
	assert_true((_drunk.get_node("%Gauge") as Control).visible, "The glass shows the level")
	assert_eq((_drunk.get_node("%Text") as Label).text, "2,0 glazen")
	assert_eq(_player.steer_offset, 0.0)
	assert_eq(_player.speed_factor, 1.0)
	assert_eq(_player.sprint_factor, 1.0)
	assert_eq(_player.drive_steer_offset, 0.0)


func test_gauge_hides_when_sober() -> void:
	await _add_world()
	assert_false((_drunk.get_node("%Gauge") as Control).visible)
	Drunk.set_glasses(4.0)
	await wait_physics_frames(2)
	assert_true((_drunk.get_node("%Gauge") as Control).visible)
	assert_almost_eq((_drunk.get_node("%Glass") as DrunkGlass).amount, 4.0 / Drunk.DATA.pass_out_from, 0.01)


# --- Effects --------------------------------------------------------------------------------

func test_screen_effect_grows_and_stays_gentle() -> void:
	await _add_world()
	Drunk.set_glasses(4.0)
	await wait_frames(3)
	assert_true((_drunk.get_node("%Blur") as ColorRect).visible)
	var mild := _get_blur("blur")
	var mild_turn := _get_blur("turn")
	assert_gt(mild, 0.0)
	Drunk.set_glasses(8.5)
	await wait_frames(3)
	assert_gt(_get_blur("blur"), mild)
	assert_gt(_get_blur("turn"), mild_turn)
	assert_gt(_get_blur("sway"), 0.0)
	assert_gt(_get_blur("double_vision"), 0.0)
	Drunk.set_glasses(50.0)
	await wait_frames(3)
	assert_lt(_get_blur("turn"), deg_to_rad(2.0), "The image never turns far")
	assert_lt(_get_blur("sway"), 0.02)
	assert_lt(_get_blur("blur"), 0.006)
	assert_lt(Drunk.DATA.sway_speed, 1.5, "And never fast")
	assert_true(_has_message("DRUNK_WOBBLY") or _has_message("DRUNK_VERY"))


func test_reduced_motion_is_blur_only() -> void:
	await _add_world()
	Drunk.set_glasses(8.0)
	await wait_frames(3)
	var blur := _get_blur("blur")
	Drunk.reduced_motion = true
	await wait_frames(3)
	assert_eq(_get_blur("sway"), 0.0)
	assert_eq(_get_blur("turn"), 0.0)
	assert_eq(_get_blur("double_vision"), 0.0)
	assert_gt(_get_blur("blur"), blur)


func test_walking_drifts_swings_and_stumbles() -> void:
	await _add_world()
	Drunk.set_glasses(8.5)
	Input.action_press("move_forward")
	var lowest := 0.0
	var highest := 0.0
	var stumbles := 0
	var was_stumbling := false
	var slowest := 1.0
	for i in 60 * 20:
		await wait_physics_frames(1)
		lowest = minf(lowest, _player.steer_offset)
		highest = maxf(highest, _player.steer_offset)
		slowest = minf(slowest, _player.speed_factor)
		stumbles += int(_drunk.is_stumbling() and not was_stumbling)
		was_stumbling = _drunk.is_stumbling()
	assert_lt(lowest, -0.25, "Swings to one side")
	assert_gt(highest, 0.25, "And to the other")
	assert_between(stumbles, 2, 8)
	assert_lt(slowest, 0.6, "A stumble costs speed")
	assert_gt(absf(_player.global_position.x), 0.5, "The path is not straight")
	assert_lt(_player.global_position.z, -20.0, "But the player still gets somewhere")


func test_sprinting_is_slower() -> void:
	await _add_world()
	Drunk.set_glasses(8.9)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var fastest := 0.0
	for i in 120:
		await wait_physics_frames(1)
		fastest = maxf(fastest, Vector2(_player.velocity.x, _player.velocity.z).length())
	assert_almost_eq(_player.sprint_factor, Drunk.DATA.sprint_factor, 0.02)
	assert_lt(fastest, _player.data.sprint_speed * 0.7)
	assert_gt(fastest, _player.data.walk_speed)


func test_effects_end_when_sober_or_removed() -> void:
	await _add_world()
	Drunk.set_glasses(8.0)
	await wait_physics_frames(3)
	assert_lt(_player.sprint_factor, 1.0)
	Drunk.set_glasses(1.0)
	await wait_physics_frames(3)
	assert_eq(_player.sprint_factor, 1.0)
	assert_eq(_player.steer_offset, 0.0)
	Drunk.set_glasses(8.0)
	await wait_physics_frames(3)
	_drunk.free()
	assert_eq(_player.sprint_factor, 1.0)
	assert_eq(_player.drive_steer_offset, 0.0)


func _add_car() -> RaycastVehicle:
	var car: RaycastVehicle = load("res://vehicles/hatchback.tscn").instantiate()
	car.position = Vector3(6.0, 0.6, 0.0)
	_root.add_child(car)
	await wait_physics_frames(30)
	return car


func test_steering_drifts_while_driving() -> void:
	await _add_world()
	var car := await _add_car()
	Drunk.set_glasses(8.5)
	_player.enter_vehicle(car)
	var lowest := 0.0
	var highest := 0.0
	for i in 60 * 8:
		await wait_physics_frames(1)
		lowest = minf(lowest, car.steer)
		highest = maxf(highest, car.steer)
	assert_lt(lowest, -0.1)
	assert_gt(highest, 0.1)
	assert_lt(maxf(highest, -lowest), 0.35, "The car can still be steered")
	assert_almost_eq(_drunk.get_steer_drift(), _player.drive_steer_offset, 0.05)
	_player.exit_vehicle()


func test_drunk_driving_is_reckless_once_per_ride() -> void:
	await _add_world()
	var car := await _add_car()
	Drunk.set_glasses(Drunk.DATA.drive_limit - 0.5)
	_player.enter_vehicle(car)
	Input.action_press("vehicle_accelerate")
	await wait_seconds(2.0)
	assert_gt(car.get_speed_kmh(), Drunk.DATA.drive_speed_kmh)
	assert_eq(_crimes.count(&"reckless"), 0, "Below the limit")
	Drunk.set_glasses(Drunk.DATA.drive_limit + 1.0)
	await wait_seconds(1.5)
	assert_eq(_crimes.count(&"reckless"), 1)
	assert_true(_has_message("DRUNK_DRIVING"))
	Input.action_release("vehicle_accelerate")
	car.linear_velocity = Vector3.ZERO
	await wait_physics_frames(5)
	assert_true(_player.exit_vehicle())
	await wait_physics_frames(5)
	assert_eq(_crimes.count(&"reckless"), 1, "Sitting drunk next to a car is fine")
	_player.enter_vehicle(car)
	await wait_physics_frames(20)
	assert_eq(_crimes.count(&"reckless"), 1, "Standing still is fine too")
	Input.action_press("vehicle_accelerate")
	await wait_seconds(2.0)
	assert_eq(_crimes.count(&"reckless"), 2, "A new ride counts again")
	Input.action_release("vehicle_accelerate")
	_player.leave_vehicle()


# --- Too much -------------------------------------------------------------------------------

func test_passes_out_and_wakes_up_at_home_with_a_headache() -> void:
	await _add_world()
	var pass_out: PassOut = load("res://player/pass_out.tscn").instantiate()
	pass_out.player = _player
	pass_out.get_home = func() -> Transform3D: return Transform3D(Basis.IDENTITY, HOME)
	_root.add_child(pass_out)
	Drunk.set_glasses(Drunk.DATA.refuse_from - 0.1)
	assert_true(_shop.buy(&"test_strong"), "The last one was one too many")
	assert_gte(Drunk.get_glasses(), Drunk.DATA.pass_out_from)
	watch_signals(_player)
	await wait_physics_frames(3)
	assert_true(_player.is_down)
	assert_signal_emit_count(_player, "passed_out", 1)
	assert_true(_has_message("DRUNK_LIGHTS_OUT"))
	await wait_until(func() -> bool: return not _player.is_down, 10.0)
	await wait_physics_frames(3)
	assert_lt(_player.global_position.distance_to(HOME), 1.0)
	assert_almost_eq(Drunk.get_glasses(), Drunk.DATA.wake_glasses, 0.01, "A little is left")
	assert_eq(_player.health.get_ratio(), 1.0)
	assert_signal_emit_count(_player, "passed_out", 1)
	assert_false(_has_message("DRUNK_HEADACHE"))
	await wait_seconds(Drunk.DATA.headache_seconds + 0.3)
	assert_true(_has_message("DRUNK_HEADACHE"))
	assert_false(_has_message("DRUNK_SOBER"))
	assert_false(_player.is_down)


# --- Sobering up ----------------------------------------------------------------------------

func test_water_coffee_and_food_lower_the_level() -> void:
	await _add_world(true)
	assert_gt(Drunk.get_sobering(&"test_water"), Drunk.get_sobering(&"test_toast"))
	assert_gt(Drunk.get_sobering(&"coffee"), Drunk.get_sobering(&"test_toast"))
	assert_gt(Drunk.get_sobering(&"test_toast"), 0.0)
	assert_eq(Drunk.get_sobering(&"test_beer"), 0.0)
	assert_eq(Drunk.get_sobering(&"jerrycan"), 0.0)
	assert_gt(Drunk.DATA.sober_items[&"water"], Drunk.DATA.sober_food, "Water from any shop helps")
	Drunk.set_glasses(5.0)
	GameState.add_item(&"test_water")
	GameState.add_item(&"test_toast")
	assert_eq(_economy.choose_food(), &"test_water", "With full health the water helps most")
	assert_true(_economy.eat())
	assert_eq(GameState.count_item(&"test_water"), 0.0)
	assert_almost_eq(Drunk.get_glasses(), 5.0 - Drunk.get_sobering(&"test_water"), 0.01)
	assert_string_contains(_messages[-1], "knap")
	assert_true(_economy.eat(), "The sandwich helps a bit too")
	assert_almost_eq(Drunk.get_glasses(), 5.0 - Drunk.get_sobering(&"test_water") - Drunk.get_sobering(&"test_toast"), 0.01)
	assert_eq(_events[-1], {"event": &"ate", "data": {"item": &"test_toast"}})


func test_sober_player_keeps_the_water() -> void:
	await _add_world(true)
	GameState.add_item(&"test_water")
	assert_false(_economy.eat())
	assert_eq(GameState.count_item(&"test_water"), 1.0)


func test_sleeping_resets_the_level() -> void:
	await _add_world()
	DayNight.set_hour(23.0)
	Drunk.set_glasses(6.0)
	DayNight.advance(60.0)
	assert_gt(Drunk.get_glasses(), 5.0, "Time just passing is no sleep")
	DayNight.sleep_until_morning()
	assert_eq(Drunk.get_glasses(), 0.0)
	Drunk.set_glasses(6.0)
	EventBus.game_event.emit(&"slept", {})
	assert_eq(Drunk.get_glasses(), 0.0)
	await wait_physics_frames(3)
	assert_false(_has_message("DRUNK_SOBER"))
