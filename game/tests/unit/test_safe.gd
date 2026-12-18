extends GutTest
## The safe of every home: storage per household, the menu, and where the safes and the ammo crate stand.

const HOUSEHOLDS: Array[StringName] = [&"rodel", &"degraaf", &"smink_koop", &"tolsma", &"vanleeuwen", &"smink_bik", &"kenn", &"vastenburg"]
## Width, height and depth of the furniture, and the room that the player needs in front of it.
const SAFE_SIZE := Vector3(0.46, 0.54, 0.38)
const CRATE_SIZE := Vector3(0.78, 0.5, 0.46)
const STANDING_ROOM: float = 0.7


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	get_tree().paused = false
	GameState.reset()


# Storage

func test_every_home_has_its_own_safe() -> void:
	GameState.add_item(&"cookies", 3.0)
	assert_eq(Safe.put_item(&"rodel", &"cookies", 2.0), 2.0)
	assert_eq(Safe.put_item(Safe.FARM, &"cookies", 5.0), 1.0, "Not more than the player has")
	assert_eq(GameState.count_item(&"cookies"), 0.0)
	assert_eq(Safe.count_item(&"rodel", &"cookies"), 2.0)
	assert_eq(Safe.count_item(Safe.FARM, &"cookies"), 1.0)
	assert_eq(Safe.get_items(&"kenn").size(), 0)
	assert_eq(Safe.take_item(&"rodel", &"cookies", 9.0), 2.0)
	assert_eq(Safe.take_item(&"rodel", &"cookies", 1.0), 0.0)
	assert_eq(GameState.count_item(&"cookies"), 2.0)
	assert_eq(Safe.get_items(&"rodel").size(), 0)


func test_money_goes_in_and_out_to_the_cent() -> void:
	GameState.earn(0.37)
	assert_almost_eq(Safe.put_euros(&"kenn", 20.0), 20.0, 0.001)
	assert_almost_eq(Safe.put_euros(&"kenn", INF), 30.37, 0.001)
	assert_eq(GameState.get_euros(), 0.0)
	assert_eq(Safe.put_euros(&"kenn", 10.0), 0.0)
	assert_almost_eq(Safe.get_euros(&"kenn"), 50.37, 0.001)
	assert_eq(Safe.get_euros(&"rodel"), 0.0)
	assert_almost_eq(Safe.take_euros(&"kenn", 10.0), 10.0, 0.001)
	assert_almost_eq(Safe.take_euros(&"kenn", INF), 40.37, 0.001)
	assert_almost_eq(GameState.get_euros(), 50.37, 0.001)
	assert_eq(Safe.get_euros(&"kenn"), 0.0)


func test_mission_goods_stay_with_the_player() -> void:
	GameState.add_item(&"pellets", 30.0)
	assert_eq(Safe.put_item(&"rodel", &"pellets", INF, 30.0), 0.0)
	assert_eq(Safe.put_item(&"rodel", &"pellets", INF, 20.0), 10.0, "Only the own ones")
	assert_eq(GameState.count_item(&"pellets"), 20.0)


func test_safes_survive_saving_and_old_saves_have_empty_ones() -> void:
	GameState.add_item(&"air_rifle")
	GameState.add_item(&"pellets", 42.0)
	Safe.put_item(&"smink_bik", &"air_rifle", 1.0)
	Safe.put_item(&"smink_bik", &"pellets", 40.0)
	Safe.put_euros(&"smink_bik", 12.5)
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	assert_eq(Safe.get_items(&"smink_bik").size(), 0)
	GameState.from_dictionary(data)
	assert_eq(Safe.get_items(&"smink_bik").size(), 2)
	assert_eq(Safe.count_item(&"smink_bik", &"air_rifle"), 1.0)
	assert_eq(Safe.count_item(&"smink_bik", &"pellets"), 40.0)
	assert_almost_eq(Safe.get_euros(&"smink_bik"), 12.5, 0.001)
	assert_eq(Safe.take_item(&"smink_bik", &"pellets", 1.0), 1.0)
	assert_almost_eq(Safe.take_euros(&"smink_bik", INF), 12.5, 0.001)
	assert_eq(GameState.count_item(&"pellets"), 3.0)
	data.erase("extra")
	GameState.from_dictionary(data)
	assert_eq(Safe.get_items(&"smink_bik").size(), 0, "An old save")
	assert_eq(Safe.get_euros(&"smink_bik"), 0.0)
	assert_eq(Safe.put_item(&"smink_bik", &"pellets", 1.0), 1.0)


# Menu

func _open_menu(locked: Dictionary[StringName, float] = {}) -> SafeMenu:
	var menu := SafeMenu.new()
	menu.get_locked = func(item: StringName) -> float: return locked.get(item, 0.0)
	add_child_autofree(menu)
	menu.open(&"rodel")
	return menu


func _get_rows(menu: SafeMenu, side: int) -> Array[String]:
	var rows: Array[String] = []
	var lists: Array = menu.get("_lists")
	for row: Node in lists[side].get_children():
		rows.append((row.get_child(0) as Button).text)
	return rows


func _get_button(menu: SafeMenu, side: int, row: int, takes_all: bool = false) -> Button:
	var lists: Array = menu.get("_lists")
	return lists[side].get_child(row).get_child(1 if takes_all else 0)


func _press(action: String) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)
		await wait_process_frames(2)


func test_menu_shows_both_sides_and_pauses_the_game() -> void:
	GameState.add_item(&"pellets", 50.0)
	GameState.add_item(&"air_rifle")
	Safe.put_euros(&"rodel", 20.0)
	var menu := _open_menu()
	assert_true(menu.visible and get_tree().paused)
	assert_eq(_get_rows(menu, 0), ["%s   € 30,00" % tr("SAFE_MONEY"), "Kogeltjes   50", "Luchtbuks   1"] as Array[String])
	assert_eq(_get_rows(menu, 1), ["%s   € 20,00" % tr("SAFE_MONEY")] as Array[String])
	assert_true(_get_button(menu, 0, 0).has_focus(), "Ready for keys and controller")
	menu.close()
	assert_false(menu.visible or get_tree().paused)


func test_one_or_all_can_be_moved() -> void:
	GameState.add_item(&"pellets", 50.0)
	var menu := _open_menu()
	_get_button(menu, 0, 1).pressed.emit()
	assert_eq(GameState.count_item(&"pellets"), 49.0)
	assert_eq(Safe.count_item(&"rodel", &"pellets"), 1.0)
	_get_button(menu, 0, 1, true).pressed.emit()
	assert_eq(GameState.count_item(&"pellets"), 0.0)
	assert_eq(_get_rows(menu, 0).size(), 1, "Only the money is left")
	_get_button(menu, 1, 1).pressed.emit()
	assert_eq(GameState.count_item(&"pellets"), 1.0)
	_get_button(menu, 0, 0).pressed.emit()
	assert_almost_eq(Safe.get_euros(&"rodel"), Safe.MONEY_STEP, 0.001, "Money moves per note")
	_get_button(menu, 0, 0, true).pressed.emit()
	assert_eq(GameState.get_euros(), 0.0)
	assert_true(_get_button(menu, 0, 0).disabled, "Nothing left to put in")
	_get_button(menu, 1, 0, true).pressed.emit()
	assert_almost_eq(GameState.get_euros(), GameState.START_EUROS, 0.001)
	menu.close()


func test_menu_works_with_keys_and_controller_actions() -> void:
	GameState.add_item(&"pellets", 3.0)
	var menu := _open_menu()
	# The test itself must go on.
	get_tree().paused = false
	await wait_process_frames(2)
	await _press("ui_down")
	assert_true(_get_button(menu, 0, 1).has_focus())
	await _press("ui_accept")
	assert_eq(Safe.count_item(&"rodel", &"pellets"), 1.0)
	assert_true(_get_button(menu, 0, 1).has_focus(), "The focus stays on the row")
	await _press("ui_right")
	assert_true(_get_button(menu, 0, 1, true).has_focus())
	await _press("ui_accept")
	assert_eq(Safe.count_item(&"rodel", &"pellets"), 3.0)
	await _press("ui_right")
	await _press("ui_right")
	var focused := menu.get_viewport().gui_get_focus_owner()
	assert_true(_get_button(menu, 1, 0).get_parent().get_parent().is_ancestor_of(focused), "The safe side can be reached")
	await _press("ui_cancel")
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_mission_goods_are_locked_in_the_menu() -> void:
	GameState.add_item(&"air_rifle")
	GameState.add_item(&"pellets", 50.0)
	var menu := _open_menu({&"air_rifle": 1.0, &"pellets": 50.0})
	assert_true(_get_button(menu, 0, 1).disabled and _get_button(menu, 0, 2).disabled)
	assert_true(_get_rows(menu, 0)[2].ends_with(tr("SAFE_MISSION")))
	assert_eq(menu.move(0, &"air_rifle", true), 0.0)
	assert_eq(menu.move(0, &"pellets", false), 0.0)
	assert_eq(Safe.get_items(&"rodel").size(), 0)
	menu.close()


func test_running_mission_locks_its_goods_through_the_homes() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	var people := PeopleManager.new()
	root.add_child(people)
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = player
	missions.homes = homes
	missions.people = people
	root.add_child(missions)
	GameState.add_item(&"pellets", 5.0)
	missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {}, "steps": [
		{"type": "talk", "person": "kevin", "text": "Praat", "give": {"pellets": 20, "air_rifle": 1}}]})
	homes.open_safe(&"kenn")
	var menu := homes.get_safe_menu()
	assert_true(menu.visible)
	assert_eq(menu.household, &"kenn")
	assert_eq(menu.move(0, &"air_rifle", true), 0.0, "The lent rifle stays")
	assert_eq(menu.move(0, &"pellets", true), 5.0, "The own pellets can go in")
	menu.close()
	missions.call("_fail", "MISSION_CANCELLED")
	assert_eq(GameState.count_item(&"pellets"), 0.0)
	assert_eq(Safe.count_item(&"kenn", &"pellets"), 5.0)


# Places

func test_every_home_has_a_safe_and_only_roy_sells_pellets() -> void:
	var homes := HomeManager.load_homes()
	for household in homes:
		assert_eq(homes[household].has("safe"), household in HOUSEHOLDS or household == Safe.FARM, household)
		assert_eq(homes[household].has("ammo_crate"), household == &"smink_bik", household)
	assert_eq(str(PeopleManager.load_people()[AirGun.SELLER]["household"]), "smink_bik")


func test_safes_and_the_crate_stand_free_near_the_notebook() -> void:
	var homes := HomeManager.load_homes()
	for household: StringName in HOUSEHOLDS + [Safe.FARM]:
		var plan := HomeManager.create_plan(household)
		var at: Array = homes[household]["safe"]
		var save: Array = homes[household]["save_point"]
		assert_lt(Vector3(at[0], at[1], at[2]).distance_to(Vector3(save[0], save[1], save[2])), 2.6, "%s: near the notebook" % household)
		_check_free(plan, at, SAFE_SIZE, household + " safe")
		if homes[household].has("ammo_crate"):
			_check_free(plan, homes[household]["ammo_crate"], CRATE_SIZE, household + " crate")


func test_safe_at_the_farm_stands_beside_the_notebook() -> void:
	var farm: Dictionary = HomeManager.load_homes()[Safe.FARM]
	var save: Array = farm["save_point"]
	var safe: Array = farm["safe"]
	var distance := Vector3(save[0], save[1], save[2]).distance_to(Vector3(safe[0], safe[1], safe[2]))
	assert_between(distance, 0.52, 1.0)
	assert_eq(safe[3], save[3], "Against the same wall")


## The farm safe moved from the yard into the farmhouse, its key stayed: what an old save had in it is still there.
func test_the_farm_safe_keeps_what_an_old_save_had_in_it() -> void:
	var old := {"safe": {"farm": {"cents": 1250, "items": {"cookies": 3.0}}}}
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	data["extra"] = old
	GameState.from_dictionary(data)
	assert_eq(Safe.count_item(Safe.FARM, &"cookies"), 3.0)
	assert_almost_eq(Safe.get_euros(Safe.FARM), 12.5, 0.001)
	assert_eq(Safe.take_item(Safe.FARM, &"cookies", 1.0), 1.0)
	data = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	GameState.from_dictionary(data)
	assert_eq(Safe.count_item(Safe.FARM, &"cookies"), 2.0, "And survives the next save")


func test_zones_open_the_safe_and_sell_pellets() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	player.global_position = homes.get_spot(Safe.FARM, "entrance").origin + Vector3.UP * 0.1
	homes.call("_update_inside")
	assert_eq(homes.get_current_home(), Safe.FARM)
	var farm_zone: Interactable = homes.get_node("Interior/SafeZone")
	assert_eq(farm_zone.prompt_key, "PROMPT_SAFE")
	farm_zone.interact(player)
	assert_true(homes.get_safe_menu().visible)
	assert_eq(homes.get_safe_menu().household, Safe.FARM)
	homes.get_safe_menu().close()
	var farm_interior := homes.get_interior()
	homes.call("_set_outside")
	homes.call("_remove_interior")
	homes.remove_child(farm_interior)
	player.global_position = homes.get_spot(&"smink_bik", "entrance").origin + Vector3.UP * 0.1
	homes.call("_update_inside")
	assert_eq(homes.get_current_home(), &"smink_bik")
	var interior: Node3D = homes.get_node("Interior")
	var safe_zone: Interactable = interior.get_node("SafeZone")
	var save_zone: Interactable = interior.get_node("SaveZone")
	assert_gt(safe_zone.position.distance_to(save_zone.position), 0.5, "Each has its own place to stand")
	safe_zone.interact(player)
	assert_eq(homes.get_safe_menu().household, &"smink_bik")
	homes.get_safe_menu().close()
	var ammo_zone: Interactable = interior.get_node("AmmoZone")
	assert_eq(ammo_zone.prompt_key, "PROMPT_BUY_PELLETS")
	watch_signals(EventBus)
	ammo_zone.interact(player)
	assert_signal_emitted_with_parameters(EventBus, "game_event", [&"pellets_requested", {}])


## Nothing else stands in the box of the furniture, and the player can stand in front of it.
func _check_free(plan: HomeFurniture, at: Array, size: Vector3, label: String) -> void:
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))
	var own := AABB(Vector3(-size.x * 0.5, 0.0, 0.0), size).grow(-0.03)
	var room := AABB(Vector3(-0.25, 0.1, size.z), Vector3(0.5, 1.6, STANDING_ROOM)).grow(-0.03)
	var colliders: Array = plan.get("_colliders")
	var found_own := false
	for data: Array in colliders:
		var shape: Transform3D = data[0]
		var extent: Vector3 = data[1]
		var other := place.affine_inverse() * shape * AABB(-extent * 0.5, extent)
		if other.get_center().distance_to(own.get_center()) < 0.08 and other.size.distance_to(size) < 0.1:
			found_own = true
			continue
		assert_false(other.intersects(own), "%s stands in something at %s" % [label, shape.origin])
		assert_false(other.intersects(room), "%s cannot be reached, %s is in the way" % [label, shape.origin])
	assert_true(found_own, label + " is built")
