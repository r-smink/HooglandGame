extends GutTest
## The shop of the Esso at the Bunschoterstraat: the data, the closed room, a walk through it with the real player,
## and what it sells.

const SHOP: StringName = &"esso"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "coffee", "fridge", "car"]
const ITEMS: Array[String] = ["coffee", "sausage_roll", "toastie", "soda_can", "energy_drink", "water", "chocolate", "cookies",
		"flowers", "jerrycan", "cigarettes"]
## The room in meters from the entrance door: x0, z0, x1, z1 and the ceiling.
const ROOM: Array[float] = [-4.0, -9.0, 5.0, 0.0, 2.75]

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager
var _events: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	PriceList.reload()
	_events.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera
	_root.add_child(_player)
	_camera.follow_player(_player)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	_root.add_child(_homes)
	EventBus.game_event.connect(_on_game_event)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	Input.action_release("move_forward")
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append({"event": event, "data": data})


func _enter() -> void:
	_player.teleport(_homes.get_entrance(SHOP), 0.0)
	await _homes.enter(SHOP)
	await wait_physics_frames(10)


func _to_world(local: Vector3) -> Vector3:
	return _homes._get_interior_transform(SHOP) * local


func _get_local() -> Vector3:
	return _homes._get_interior_transform(SHOP).affine_inverse() * _player.global_position


func _get_spot(spot: String) -> Vector3:
	var at: Array = HomeManager.load_homes()[SHOP]["spots"][spot]
	return Vector3(at[0], at[1], at[2])


## Walks straight to each point, in meters from the entrance door. Returns false when the player gets stuck.
func _walk(points: Array[Vector3]) -> bool:
	for point in points:
		var target := _to_world(point)
		var ticks := 0
		Input.action_press("move_forward")
		while Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z).length() > 0.2:
			var way := target - _player.global_position
			_camera.yaw = atan2(-way.x, -way.z)
			await get_tree().physics_frame
			ticks += 1
			if ticks > 600:
				Input.action_release("move_forward")
				gut.p("Stuck at %s on the way to %s" % [_get_local(), point])
				return false
		Input.action_release("move_forward")
		await wait_physics_frames(5)
		if absf(_get_local().y - point.y) > 0.15:
			gut.p("At %s instead of %s" % [_get_local(), point])
			return false
	return true


func test_the_shop_file_follows_the_contract() -> void:
	var homes := HomeManager.load_homes()
	assert_true(homes.has(SHOP))
	var shop: Dictionary = homes[SHOP]
	assert_true(shop["shop"])
	assert_eq(shop["sign"], "Esso", "The real name as plain text, at the owner's request")
	assert_eq(shop["door"], "door_esso")
	assert_eq(shop["hours"], [6.0, 23.0])
	assert_false(shop.has("save_point"))
	assert_true(ResourceLoader.exists(shop["plan"]))
	assert_true(WorldPoints.has_point(shop["door"]))
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	# The customer stands 1 m in front of the counter and looks at the cashier behind it.
	var customer := _get_spot("counter")
	var cashier := _get_spot("cashier")
	assert_almost_eq(customer.z, cashier.z, 0.01)
	assert_almost_eq(customer.x, 1.55, 0.01)
	assert_between(cashier.x - customer.x, 2.0, 2.6)
	assert_eq(float(shop["spots"]["counter"][3]), -90.0)
	assert_eq(float(shop["spots"]["cashier"][3]), 90.0)
	# A fictional cashier of the economy works here.
	assert_eq(PriceList.get_shop(SHOP)["staff"], &"")
	assert_false(shop.has("staff"))
	# No house number and no colors of a house style: the name on a dark grey door.
	assert_null(RegEx.create_from_string("[0-9]").search(str(shop["sign"])))
	assert_eq(shop["color"], "3b4046")


func test_the_door_stands_at_the_station() -> void:
	var door := WorldPoints.resolve("door_esso").origin
	var pumps := WorldPoints.resolve("esso_pump").origin
	assert_between(door.distance_to(pumps), 6.0, 15.0)
	assert_eq(FuelStations.get_shop(FuelStations.get_info(&"esso")), SHOP)
	# Looking at the door is looking away from the pumps: the shop stands behind the forecourt.
	var forward := -HomeManager.get_door(HomeManager.load_homes()[SHOP]).basis.z
	assert_gt(forward.dot((door - pumps).normalized()), 0.8)


func test_goods_have_dutch_names_and_fair_prices() -> void:
	assert_true(SHOP in PriceList.get_home_shops())
	var ids: Array[String] = []
	for item in PriceList.get_shop_goods(SHOP):
		ids.append(String(item))
		var price := PriceList.get_shop_price(SHOP, item)
		assert_between(price, 1.0, 20.0, item)
		assert_false(Shop.get_item_name(item).begins_with("ITEM_"), "%s has a Dutch name" % item)
		assert_gt(Shop.get_item_name(item).length(), 3, item)
		assert_false(PriceList.get_shop_group(SHOP, item).is_empty(), item)
	assert_eq(ids, ITEMS)
	# What Peut sells costs the same here.
	for item: StringName in [&"coffee", &"sausage_roll", &"cookies", &"flowers", &"jerrycan", &"cigarettes"]:
		assert_true(item in PriceList.get_shop_goods(&"peut"), item)
		assert_eq(PriceList.get_shop_price(SHOP, item), PriceList.get_shop_price(&"peut", item), item)
	# Things of other shops keep their name and what they do.
	assert_eq(Shop.get_item_name(&"soda_can"), "Blikje fris")
	assert_eq(Shop.get_effect_text(&"energy_drink"), "+45 energie")
	assert_eq(Shop.get_item_name(&"coffee"), "Koffie")
	assert_true(PriceList.is_old_food(&"coffee"))


func test_cigarettes_are_sold_here_and_at_peut() -> void:
	assert_eq(PriceList.get_price(&"cigarettes"), 11.0)
	assert_eq(Shop.get_item_name(&"cigarettes"), "Pakje sigaretten")
	assert_eq(Shop.get_effect_text(&"cigarettes"), "", "Nothing to eat")
	assert_false(&"cigarettes" in PriceList.get_edible())
	for id: StringName in [SHOP, &"peut"]:
		GameState.reset()
		_events.clear()
		var shop: Shop = autofree(Shop.new())
		shop.shop_id = id
		assert_true(&"cigarettes" in shop.get_goods(), id)
		assert_true(shop.buy(&"cigarettes"), id)
		assert_eq(GameState.get_euros(), 39.0)
		assert_eq(GameState.count_item(&"cigarettes"), 1.0)
		assert_eq(_events, [{"event": &"bought", "data": {"item": &"cigarettes", "count": 1, "euros": 11.0}}] as Array[Dictionary])
	assert_false(&"cigarettes" in PriceList.get_shop_goods(&"supermarket"))


func test_the_plan_is_small_and_shows_its_texts() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	gut.p("%d triangles, %d colliders, %d lamps, %d texts, %d ms" % [plan.get_triangle_count(), plan.get_collider_count(),
			plan._lights.size(), plan._labels.size(), Time.get_ticks_msec() - start])
	assert_gt(plan.get_collider_count(), 15)
	assert_lt(plan.get_triangle_count(), 60000)
	assert_lt(plan._lights.size(), 12)
	var text := ""
	for data in plan._labels:
		text += str(data["text"]) + "\n"
	for key: String in ["counter", "tobacco", "age", "coffee", "car", "cold", "news", "can"]:
		assert_string_contains(text, str(HomeManager.load_homes()[SHOP]["texts"][key]))


func test_every_spot_is_free_and_on_the_floor() -> void:
	await _enter()
	assert_eq(_homes.get_current_home(), SHOP)
	assert_true(_homes.is_in_shop())
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var space := _root.get_world_3d().direct_space_state
	for spot: String in HomeManager.load_homes()[SHOP]["spots"]:
		var at := WorldPoints.resolve("home_%s_%s" % [SHOP, spot]).origin
		assert_almost_eq(at, _to_world(_get_spot(spot)), Vector3.ONE * 0.01, spot)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
		assert_false(hit.is_empty(), "Floor below " + spot)
		if not hit.is_empty():
			assert_almost_eq(float(hit["position"].y), at.y, 0.02, spot)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
		query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
		assert_true(space.intersect_shape(query, 1).is_empty(), spot + " is free")


func test_the_room_is_closed() -> void:
	await _enter()
	var space := _root.get_world_3d().direct_space_state
	var to_local := _homes._get_interior_transform(SHOP).affine_inverse()
	var holes := 0
	var rays := 0
	# Floor and ceiling, every half meter.
	for i in 17:
		for j in 17:
			var at := Vector3(ROOM[0] + 0.5 + i * 0.5, 1.9, ROOM[1] + 0.5 + j * 0.5)
			for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(at), _to_world(at + way * 6.0), PhysicsLayers.WORLD))
				rays += 1
				var y := 1000.0 if hit.is_empty() else (to_local * (hit["position"] as Vector3)).y
				if y < -0.01 or y > ROOM[4] + 0.01:
					holes += 1
					gut.p("Hole %s from %s" % [way, at])
	# Walls, from a few places and heights, all around.
	for from: Vector3 in [Vector3(0, 0, -1.5), Vector3(-2.3, 0, -7.0), Vector3(1.4, 0, -7.4), Vector3(4.0, 0, -3.0)]:
		for height: float in [0.2, 1.4, 2.6]:
			for step in 72:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
				var start := from + Vector3.UP * height
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(start), _to_world(start + way * 30.0), PhysicsLayers.WORLD))
				rays += 1
				var is_inside := false
				if not hit.is_empty():
					var at: Vector3 = to_local * (hit["position"] as Vector3)
					is_inside = at.x > ROOM[0] - 0.1 and at.x < ROOM[2] + 0.1 and at.z > ROOM[1] - 0.1 and at.z < ROOM[3] + 0.1
				if not is_inside:
					holes += 1
					gut.p("Hole %s from %s" % [way, start])
	gut.p("%d rays" % rays)
	assert_eq(holes, 0)


func test_walk_from_the_door_past_the_shelves_to_the_counter() -> void:
	await _enter()
	assert_almost_eq(_get_local(), _get_spot("entrance"), Vector3(0.1, 0.1, 0.1))
	var path: Array[Vector3] = [_get_spot("car"), _get_spot("fridge"), Vector3(-2.3, 0, -7.4), Vector3(0.6, 0, -7.4),
			_get_spot("coffee"), Vector3(0.6, 0, -7.4), _get_spot("counter"), Vector3(1.0, 0, -1.6), Vector3(3.9, 0, -1.6),
			_get_spot("cashier"), Vector3(3.9, 0, -1.6), Vector3(0, 0, -0.6)]
	assert_true(await _walk(path))
	assert_true(_player.is_on_floor())


func test_door_round_trip() -> void:
	await _enter()
	assert_true(_homes.is_inside())
	assert_true(_player.is_on_floor())
	assert_has(_events, {"event": &"home_entered", "data": {"home": String(SHOP)}})
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
	await _homes.leave()
	assert_false(_homes.is_inside())
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
	# The door stands against the real facade and the player looks away from it.
	var out := _homes._get_door(SHOP).basis.z
	assert_gt(Vector3.FORWARD.rotated(Vector3.UP, _camera.yaw).dot(out), 0.9)
