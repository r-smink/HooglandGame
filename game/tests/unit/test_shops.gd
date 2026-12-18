extends GutTest
## Shops that can be entered: goods with health and stamina, eating, the cashier and the robbery.

const SNACKS: Dictionary = {
	"door": "peut_pump", "yaw": 0, "wall": 1.2, "sign": "Testbar", "color": "aa3333", "shop": true, "till": 120,
	"spots": {"entrance": [0, 0, -1, 0], "counter": [0, 0, -2, 0], "cashier": [0, 0, -4, 180]},
	"goods": [
		{"item": "test_fries", "name": "Patat met", "group": "Eten", "price": 3.5, "health": 25, "stamina": 30},
		{"item": "test_soup", "name": "Soep", "group": "Eten", "price": 4.0, "health": 60},
		{"item": "test_cola", "name": "Cola", "group": "Drinken", "price": 2.0, "stamina": 40},
		{"item": "coffee", "name": "Bakkie", "group": "Drinken", "price": 1.5, "health": 5, "stamina": 30},
	],
}
const GOODS_FILE: String = "user://test_goods.json"

var _root: Node3D
var _player: Player
var _economy: Economy
var _gun: FakeGun
var _events: Array[Dictionary] = []
var _crimes: Array[Vector3] = []
var _messages: Array[String] = []


class FakeGun:
	extends Node
	var aims: bool = false

	func is_aiming() -> bool:
		return aims


func before_each() -> void:
	GameState.reset()
	PriceList.reload()
	PriceList.add_shop(&"snacks", SNACKS)
	_events.clear()
	_crimes.clear()
	_messages.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_root.add_child(ground)
	EventBus.game_event.connect(_on_game_event)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.message_requested.connect(_on_message)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.crime_committed.disconnect(_on_crime)
	EventBus.message_requested.disconnect(_on_message)
	if FileAccess.file_exists(GOODS_FILE):
		DirAccess.remove_absolute(GOODS_FILE)
	PriceList.reload()
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _on_crime(kind: StringName, at: Vector3) -> void:
	if kind == &"robbery":
		_crimes.append(at)


func _on_message(text: String) -> void:
	_messages.append(text)


## The player stands at the counter of the test shop and looks at the cashier.
func _add_world() -> void:
	WorldPoints.register(&"home_snacks_counter", Transform3D(Basis.IDENTITY, Vector3(0, 0, -2)))
	WorldPoints.register(&"home_snacks_cashier", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -4)))
	_player = load("res://player/player.tscn").instantiate()
	_root.add_child(_player)
	_economy = load("res://economy/economy.tscn").instantiate()
	_economy.player = _player
	_root.add_child(_economy)
	_gun = FakeGun.new()
	_gun.add_to_group(&"air_gun")
	_root.add_child(_gun)
	await wait_physics_frames(10)


func _aim(seconds: float) -> void:
	_gun.aims = true
	await wait_physics_frames(roundi(seconds * 60.0))
	_gun.aims = false
	await wait_physics_frames(2)


func test_shop_in_a_building_has_goods_from_its_own_data() -> void:
	assert_has(PriceList.get_home_shops(), &"snacks")
	assert_has(PriceList.get_home_shops(), &"supermarket", "Every home with shop: true")
	assert_does_not_have(PriceList.get_home_shops(), &"peut")
	assert_eq(PriceList.get_shop_goods(&"snacks"), [&"test_fries", &"test_soup", &"test_cola", &"coffee"] as Array[StringName])
	assert_eq(Shop.get_item_name(&"test_fries"), "Patat met")
	assert_eq(Shop.get_item_name(&"coffee"), "Koffie", "Old goods keep their name")
	assert_true(PriceList.is_old_food(&"coffee"), "And what they do")
	assert_eq(Shop.get_item_name(&"sausage_roll"), "Worstenbroodje")
	assert_eq(Shop.get_effect_text(&"cookies"), "+8 gezondheid, +10 energie")
	assert_eq(PriceList.get_shop_price(&"snacks", &"coffee"), 1.5, "A shop may ask its own price")
	assert_eq(PriceList.get_price(&"coffee"), 2.5)
	assert_eq(PriceList.get_shop_price(&"peut", &"coffee"), 2.5)
	assert_eq(Shop.get_effect_text(&"test_fries"), "+25 gezondheid, +30 energie")
	assert_eq(Shop.get_effect_text(&"test_cola"), "+40 energie")
	assert_eq(float(PriceList.get_shop(&"snacks")["till"]), 120.0)


func test_every_real_shop_can_be_used() -> void:
	PriceList.reload()
	for shop in PriceList.get_home_shops():
		assert_gt(PriceList.get_shop_goods(shop).size(), 0, shop)
		var till := float(PriceList.get_shop(shop)["till"])
		assert_between(till, 80.0, 250.0, "Till of %s" % shop)
		for item in PriceList.get_shop_goods(shop):
			assert_gt(PriceList.get_shop_price(shop, item), 0.0, "%s in %s" % [item, shop])
			assert_false(Shop.get_item_name(item).begins_with("ITEM_"), "%s has a Dutch name" % item)
			assert_lt(float(PriceList.get_good(item)["health"]), 100.1, item)


func test_goods_file_gives_a_shop_its_goods() -> void:
	var file := FileAccess.open(GOODS_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"till": 99, "goods": [{"item": "apple", "name": "Appel", "price": 0.6, "health": 8}, "bread"]}))
	file.close()
	PriceList._add_goods_file(GOODS_FILE, "supermarket")
	assert_eq(PriceList.get_shop_goods(&"supermarket"), [&"apple", &"bread"] as Array[StringName])
	assert_eq(PriceList.get_shop_price(&"supermarket", &"apple"), 0.6)
	assert_eq(float(PriceList.get_shop(&"supermarket")["till"]), 99.0)
	assert_true(PriceList.get_shop(&"supermarket")["is_home"])
	assert_has(PriceList.get_edible(), &"apple")


func test_goods_file_per_shop_id() -> void:
	var file := FileAccess.open(GOODS_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"snacks": {"goods": [{"item": "test_gum", "name": "Kauwgom", "price": 1.0, "stamina": 3}]}}))
	file.close()
	PriceList._add_goods_file(GOODS_FILE, "something_else")
	assert_eq(PriceList.get_shop_goods(&"snacks"), [&"test_gum"] as Array[StringName])
	assert_eq(float(PriceList.get_shop(&"snacks")["till"]), 120.0, "The rest of the shop stays")


func test_buying_in_a_shop_reports_item_and_own_price() -> void:
	var shop: Shop = autofree(Shop.new())
	shop.shop_id = &"snacks"
	assert_eq(shop.get_title(), "Testbar")
	assert_true(shop.buy(&"coffee"))
	assert_eq(GameState.get_euros(), 48.5)
	assert_eq(_events, [{"event": &"bought", "data": {"item": &"coffee", "count": 1, "euros": 1.5}}] as Array[Dictionary])


func test_menu_shows_what_a_good_does() -> void:
	var menu: ShopMenu = add_child_autofree(load("res://economy/shop_menu.tscn").instantiate())
	var shop: Shop = autofree(Shop.new())
	shop.shop_id = &"snacks"
	menu.open(shop)
	var goods: Node = menu.get_node("%Goods")
	assert_eq((goods.get_child(0) as Label).text, "Eten")
	assert_eq((goods.get_child(3) as Label).text, "Drinken")
	assert_eq((goods.get_child(5) as Button).text, "€ 1,50   Koffie   (gezondheid en 1 minuut volle energie)")
	var first: Button = goods.get_child(1)
	assert_true(first.has_focus())
	assert_eq(first.text, "€ 3,50   Patat met   (+25 gezondheid, +30 energie)")
	first.pressed.emit()
	assert_string_ends_with(first.text, "(je hebt er 1)")
	menu.close()
	assert_false(get_tree().paused)


func test_eating_takes_what_helps_most() -> void:
	await _add_world()
	for item: StringName in [&"test_fries", &"test_cola", &"test_soup"]:
		GameState.add_item(item)
	assert_false(_economy.eat(), "Nothing is missing")
	assert_eq(GameState.count_item(&"test_fries"), 1.0)
	assert_string_contains(_messages[-1], "vol")
	_player.stamina.current = 50.0
	assert_eq(_economy.choose_food(), &"test_cola")
	EventBus.player_hurt.emit(60.0, &"test")
	assert_eq(_economy.choose_food(), &"test_soup")
	assert_true(_economy.eat())
	assert_eq(_player.health.current, 100.0)
	assert_eq(GameState.count_item(&"test_soup"), 0.0)
	assert_string_contains(_messages[-1], "Soep")
	assert_true(_economy.eat())
	assert_eq(GameState.count_item(&"test_cola"), 0.0)
	assert_almost_eq(_player.stamina.current, 90.0, 2.0)


func test_stamina_food_ends_being_tired() -> void:
	await _add_world()
	EventBus.effort_spent.emit(100.0)
	assert_true(_player.stamina.is_exhausted)
	GameState.add_item(&"test_cola")
	assert_true(_economy.eat())
	assert_false(_player.stamina.is_exhausted)


func test_days_follow_the_clock_and_the_playing_time() -> void:
	assert_false(ShopDays.is_robbed_today(&"snacks"))
	ShopDays.mark_robbed(&"snacks")
	ShopDays.advance(ShopDays.DAY_SECONDS - 10.0)
	assert_true(ShopDays.is_robbed_today(&"snacks"), "No clock: still the same day")
	ShopDays.advance(20.0)
	assert_false(ShopDays.is_robbed_today(&"snacks"), "No clock: a day of playing later")
	GameState.extra["clock"] = 22.0
	ShopDays.advance(1.0)
	ShopDays.mark_robbed(&"snacks")
	GameState.extra["clock"] = 23.9
	ShopDays.advance(1.0)
	assert_true(ShopDays.is_robbed_today(&"snacks"))
	assert_false(ShopDays.is_robbed_today(&"ah"))
	GameState.extra["clock"] = 0.1
	ShopDays.advance(1.0)
	assert_false(ShopDays.is_robbed_today(&"snacks"), "Past midnight")


func test_days_survive_a_saved_game_and_a_broken_one() -> void:
	ShopDays.mark_robbed(&"snacks")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	GameState.from_dictionary(saved)
	assert_true(ShopDays.is_robbed_today(&"snacks"))
	GameState.extra["shops"] = "broken"
	assert_false(ShopDays.is_robbed_today(&"snacks"))
	ShopDays.advance(1.0)


func test_aim_line() -> void:
	assert_true(ShopCounter.is_aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(0.5, 0, -4), 0.9))
	assert_false(ShopCounter.is_aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(2, 0, -4), 0.9))
	assert_false(ShopCounter.is_aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, 4), 0.9), "Behind the player")


func test_counter_and_cashier_appear_at_their_points() -> void:
	await _add_world()
	var counter := _economy.counters.get_counter(&"snacks")
	assert_not_null(counter)
	assert_eq(counter.shop.global_position, Vector3(0, 0, -2))
	assert_eq(counter.shop.prompt_key, "PROMPT_BUY")
	assert_eq(tr("PROMPT_BUY"), "E - Kopen")
	assert_eq(counter.cashier.global_position, Vector3(0, 0, -4))
	assert_eq(ShopCashier.create_look(&"snacks", "aa3333"), ShopCashier.create_look(&"snacks", "aa3333"))
	assert_ne(ShopCashier.create_look(&"snacks", "aa3333")["skin"] + ShopCashier.create_look(&"snacks", "aa3333")["hair"],
			ShopCashier.create_look(&"ah", "aa3333")["skin"] + ShopCashier.create_look(&"ah", "aa3333")["hair"])
	assert_null(_economy.counters.get_counter(&"supermarket"), "Too far away")


func test_robbery_takes_three_seconds_of_aiming() -> void:
	await _add_world()
	var counter := _economy.counters.get_counter(&"snacks")
	await _aim(2.0)
	assert_eq(GameState.get_euros(), 50.0, "Too short")
	assert_eq(_crimes.size(), 0)
	await wait_physics_frames(90)
	assert_eq(counter.get_progress(), 0.0)
	_gun.aims = true
	await wait_physics_frames(190)
	assert_eq(GameState.get_euros(), 170.0)
	assert_true(counter.has_hands_up())
	assert_eq(_crimes.size(), 1)
	assert_eq(_crimes[0], HomeManager.get_door(SNACKS).origin, "Reported at the door on the street")
	assert_string_contains(_messages[-1], "Kassa")
	assert_eq(GameState.count_item(&"pellets"), 0.0, "Works without pellets")
	await wait_physics_frames(400)
	_gun.aims = false
	assert_eq(GameState.get_euros(), 170.0, "Once per day")
	assert_eq(_crimes.size(), 1)
	assert_true(_events.any(func(entry: Dictionary) -> bool: return entry["event"] == &"shop_robbed"))


func test_robbed_shop_refuses_until_the_next_day() -> void:
	await _add_world()
	var counter := _economy.counters.get_counter(&"snacks")
	await _aim(3.3)
	assert_eq(GameState.get_euros(), 170.0)
	assert_true(counter.shop.is_refusing())
	assert_false(counter.shop.buy(&"test_cola"))
	_messages.clear()
	counter.shop.interact(_player)
	assert_false(get_tree().paused, "No menu")
	assert_eq(_messages.size(), 1)
	assert_string_contains(_messages[0], "vandaag")
	await _aim(3.3)
	assert_eq(GameState.get_euros(), 170.0)
	assert_string_contains(_messages[-1], "leeg")
	GameState.extra["clock"] = 23.0
	await wait_physics_frames(2)
	GameState.extra["clock"] = 0.2
	await wait_physics_frames(2)
	assert_false(counter.shop.is_refusing())
	assert_true(counter.shop.buy(&"test_cola"))
	await _aim(3.3)
	assert_eq(GameState.get_euros(), 288.0)


func test_aiming_away_or_from_far_is_no_robbery() -> void:
	await _add_world()
	(_player.get_node("%Visual") as Node3D).rotation.y = PI
	await _aim(3.5)
	assert_eq(GameState.get_euros(), 50.0, "Looks the other way")
	(_player.get_node("%Visual") as Node3D).rotation.y = 0.0
	_player.teleport(Vector3(0, 0.1, 6), 0.0)
	await _aim(3.5)
	assert_eq(GameState.get_euros(), 50.0, "More than 6 m away")


func test_shop_with_staff_from_the_people_has_no_cashier_of_ours() -> void:
	var data := SNACKS.duplicate(true)
	data["staff"] = "ali"
	PriceList.add_shop(&"snacks", data)
	await _add_world()
	var counter := _economy.counters.get_counter(&"snacks")
	assert_null(counter.cashier)
	assert_eq(counter.staff, &"ali")
	await _aim(3.3)
	assert_eq(GameState.get_euros(), 170.0, "The counter can still be robbed")
	assert_string_contains(_messages[-1], "Ali")
	assert_string_contains(counter.get_refusal(), "Ali")


func test_eating_is_an_event() -> void:
	await _add_world()
	GameState.add_item(&"test_cola")
	_player.stamina.current = 20.0
	assert_true(_economy.eat())
	assert_eq(_events[-1], {"event": &"ate", "data": {"item": &"test_cola"}})


func test_a_good_can_hold_alcohol_or_help_to_sober_up() -> void:
	var bar := SNACKS.duplicate(true)
	bar["goods"] = [
		{"item": "test_pint", "name": "Pint", "price": 3.0, "alcohol": 1.0},
		{"item": "test_tea", "name": "Thee", "price": 2.0, "sober": 0.4},
	]
	PriceList.add_shop(&"testpub", bar)
	assert_eq(PriceList.get_alcohol(&"test_pint"), 1.0)
	assert_true(PriceList.is_alcohol(&"test_pint"))
	assert_false(PriceList.is_alcohol(&"test_tea"))
	assert_eq(float(PriceList.get_good(&"test_tea")["sober"]), 0.4)
	assert_true(&"test_tea" in PriceList.get_edible(), "Tea can be drunk from the pockets")
	assert_false(&"test_pint" in PriceList.get_edible())
	assert_eq(Shop.get_effect_text(&"test_pint"), "drink je hier op")
	var shop: Shop = autofree(Shop.new())
	shop.shop_id = &"testpub"
	assert_true(shop.buy(&"test_pint"))
	assert_eq(GameState.count_item(&"test_pint"), 0.0)
	assert_eq(_events[0], {"event": &"drank", "data": {"item": &"test_pint", "alcohol": 1.0, "shop": "testpub"}})
	assert_eq(_events[1], {"event": &"bought", "data": {"item": &"test_pint", "count": 1, "euros": 3.0}})
