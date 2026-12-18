extends GutTest
## Prices, shops, the saved game and the texts about money.

const FOLDER: String = "user://test_saves"
const FILE: String = "user://test_saves/auto.json"

var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_events.clear()
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	GameState.reset()
	for ending: String in ["", ".tmp", ".broken"]:
		if FileAccess.file_exists(FILE + ending):
			DirAccess.remove_absolute(FILE + ending)
	if DirAccess.dir_exists_absolute(FOLDER):
		DirAccess.remove_absolute(FOLDER)


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func test_prices_follow_the_contract() -> void:
	assert_eq(PriceList.get_fuel_price(&"petrol"), 2.09)
	assert_eq(PriceList.get_fuel_price(&"diesel"), 1.79)
	assert_eq(PriceList.get_fuel_price(&"red_diesel"), 1.09)
	assert_eq(PriceList.get_price(&"coffee"), 2.5)
	assert_eq(PriceList.get_price(&"jerrycan"), 15.0)


func test_every_shop_item_has_a_price_and_a_name() -> void:
	for shop: StringName in [&"peut", &"supermarket"]:
		assert_gt(PriceList.get_shop_goods(shop).size(), 0)
		for item in PriceList.get_shop_goods(shop):
			assert_gt(PriceList.get_price(item), 0.0, item)
			assert_false(Shop.get_item_name(item).begins_with("ITEM_"), "%s has a Dutch name" % item)
	for food in PriceList.get_food():
		assert_gt(PriceList.get_price(food), 0.0, food)
		assert_true(PriceList.is_old_food(food), food)
		assert_false(Shop.get_effect_text(food).is_empty(), food)
	assert_eq(Shop.get_effect_text(&"jerrycan"), "")


func test_dutch_format() -> void:
	assert_eq(DutchFormat.euros(1234567.5), "€ 1.234.567,50")
	assert_eq(DutchFormat.euros(0.0), "€ 0,00")
	assert_eq(DutchFormat.change(60.0), "+ € 60,00")
	assert_eq(DutchFormat.change(-12.3), "- € 12,30")
	assert_eq(DutchFormat.liters(14.04), "14,0 l")
	assert_eq(DutchFormat.number(999.0, 0), "999")


func test_fuel_price_is_rounded_to_cents() -> void:
	var sale := FuelSale.new(&"petrol", 2.09)
	sale.add(1.234, 100.0)
	assert_almost_eq(sale.get_euros(), 2.58, 0.00001)


func test_sale_never_costs_more_than_the_wallet_holds() -> void:
	for cents: int in [1, 99, 1234, 4999]:
		var sale := FuelSale.new(&"diesel", 1.79)
		while sale.add(0.07, cents / 100.0) >= 0.0699:
			pass
		assert_eq(roundi(sale.get_euros() * 100.0), cents)


func test_red_diesel_is_only_for_the_tractor_with_permission() -> void:
	var car := VehicleData.new()
	var tractor := VehicleData.new()
	tractor.type_id = &"tractor"
	tractor.fuel_type = &"diesel"
	assert_eq(FuelSale.choose_fuel(car, true), &"petrol")
	assert_eq(FuelSale.choose_fuel(tractor, false), &"diesel")
	assert_eq(FuelSale.choose_fuel(tractor, true), &"red_diesel")
	var diesel_car := VehicleData.new()
	diesel_car.fuel_type = &"diesel"
	assert_eq(FuelSale.choose_fuel(diesel_car, true), &"diesel")


func test_buying_takes_money_and_reports_it() -> void:
	var shop: Shop = autofree(Shop.new())
	assert_true(shop.buy(&"cheese"))
	assert_eq(GameState.get_euros(), 44.0)
	assert_eq(GameState.count_item(&"cheese"), 1.0)
	assert_eq(_events, [{"event": &"bought", "data": {"item": &"cheese", "count": 1, "euros": 6.0}}] as Array[Dictionary])


func test_buying_without_money_does_nothing() -> void:
	var shop: Shop = autofree(Shop.new())
	GameState.pay(45.0)
	assert_false(shop.buy(&"cheese"))
	assert_eq(GameState.get_euros(), 5.0)
	assert_eq(GameState.count_item(&"cheese"), 0.0)
	assert_eq(_events.size(), 0)


func test_shop_menu_buys_and_restores_the_mouse() -> void:
	var scene: PackedScene = load("res://economy/shop_menu.tscn")
	var menu: ShopMenu = add_child_autofree(scene.instantiate())
	var shop: Shop = autofree(Shop.new())
	var mouse_mode := Input.mouse_mode
	menu.open(shop)
	assert_true(get_tree().paused)
	var goods: VBoxContainer = menu.get_node("%Goods")
	assert_eq(goods.find_children("*", "Button", false, false).size(), shop.get_goods().size())
	var first: Button = goods.get_child(0)
	assert_true(first.has_focus())
	first.pressed.emit()
	assert_eq(GameState.count_item(shop.get_goods()[0]), 1.0)
	menu.close()
	assert_false(get_tree().paused)
	assert_false(menu.visible)
	assert_eq(Input.mouse_mode, mouse_mode)


func test_wallet_shows_balance_and_changes() -> void:
	var scene: PackedScene = load("res://economy/wallet_display.tscn")
	var wallet: WalletDisplay = add_child_autofree(scene.instantiate())
	var balance: Label = wallet.get_node("%Balance")
	assert_eq(balance.text, "€ 50,00")
	GameState.earn(60.0, "Kratje kwijt")
	assert_eq(balance.text, "€ 110,00")
	var line: Label = wallet.get_node("%Changes").get_child(0)
	assert_eq(line.text, "+ € 60,00  Kratje kwijt")


func _get_save_data() -> Dictionary:
	GameState.earn(12.34)
	GameState.add_item(&"milk", 12.5)
	GameState.set_flag(&"red_diesel")
	GameState.finished_missions[&"story_01"] = true
	GameState.extra["farm"] = {"cows": [1.5, 2.0]}
	return {
		"version": SaveGame.VERSION, "state": GameState.to_dictionary(),
		"player": {"position": [1.0, 0.0, 2.0], "yaw": 0.5, "vehicle": ""},
		"vehicles": {"Hatchback": {"position": [5.0, 0.0, 2.0], "yaw": 0.0, "fuel": 7.5}},
	}


func test_state_survives_the_file() -> void:
	assert_true(SaveGame.write_file(_get_save_data(), FILE))
	assert_false(FileAccess.file_exists(FILE + ".tmp"))
	# The second save replaces the first one.
	assert_true(SaveGame.write_file(_get_save_data(), FILE))
	GameState.reset()
	var state: Dictionary = SaveGame.read_file(FILE)["state"]
	GameState.from_dictionary(state)
	assert_almost_eq(GameState.get_euros(), 74.68, 0.0001)
	assert_eq(GameState.count_item(&"milk"), 25.0)
	assert_true(GameState.has_flag(&"red_diesel"))
	assert_true(GameState.is_finished(&"story_01"))
	assert_eq(GameState.extra["farm"], {"cows": [1.5, 2.0]})


func test_broken_saves_start_fresh_and_are_kept() -> void:
	var wrong_items := _get_save_data()
	wrong_items["state"]["items"] = {"milk": "lots"}
	var wrong_position := _get_save_data()
	wrong_position["player"]["position"] = [1.0]
	var texts: Array[String] = [
		"", "{\"version\": 1, \"sta", "[]", "{}", JSON.stringify(wrong_items), JSON.stringify(wrong_position)]
	for text in texts:
		DirAccess.make_dir_recursive_absolute(FOLDER)
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		assert_eq(SaveGame.read_file(FILE), {}, text.left(30))
		assert_false(FileAccess.file_exists(FILE))
		assert_true(FileAccess.file_exists(FILE + ".broken"))


func test_missing_and_deleted_saves() -> void:
	assert_eq(SaveGame.read_file(FILE), {})
	SaveGame.write_file(_get_save_data(), FILE)
	assert_true(SaveGame.has_save(FILE))
	SaveGame.delete(FILE)
	assert_false(SaveGame.has_save(FILE))


func test_tests_never_touch_the_real_save() -> void:
	assert_false(SaveGame.is_allowed(get_tree()))
