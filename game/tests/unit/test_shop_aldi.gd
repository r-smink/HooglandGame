extends GutTest
## The discount supermarket below Wouter: its goods, its spots and the way to the checkouts and the offers.

const GOODS_FILE: String = "res://economy/data/aldi_goods.json"
const SHOP: StringName = &"supermarket"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "fruit", "bread", "aisle", "dairy", "drinks", "offers"]
const OLD_GOODS: Array[String] = ["bread", "cheese", "coffee", "sausage_roll", "cookies", "flowers", "jerrycan"]

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager


func _enter() -> void:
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
	_player.teleport(_homes.get_entrance(SHOP), 0.0)
	await _homes.enter(SHOP)
	await wait_physics_frames(10)


func after_each() -> void:
	Input.action_release("move_forward")


func _get_local() -> Vector3:
	return _homes._get_interior_transform(SHOP).affine_inverse() * _player.global_position


## Walks straight to each point, in meters from the entrance door. Returns false when the player gets stuck.
func _walk(points: Array[Vector3]) -> bool:
	for point in points:
		var target := _homes._get_interior_transform(SHOP) * point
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
	return true


func _get_spot(spot: String) -> Vector3:
	var at: Array = HomeManager.load_homes()[SHOP]["spots"][spot]
	return Vector3(at[0], at[1], at[2])


func test_goods_keep_the_old_prices_and_add_cheap_food() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GOODS_FILE))
	var goods: Array = data[String(SHOP)]["goods"]
	var prices: Dictionary = {}
	var cheap_food := 0
	for good: Dictionary in goods:
		for field: String in ["item", "name", "price", "health", "stamina"]:
			assert_true(good.has(field), "%s has %s" % [good.get("item", "?"), field])
		assert_false(prices.has(good["item"]), "%s is listed once" % good["item"])
		prices[good["item"]] = float(good["price"])
		if good["item"] not in OLD_GOODS and good["item"] != "corn":
			assert_lt(float(good["price"]), 2.5, good["item"])
			assert_gt(float(good["health"]) + float(good["stamina"]), 0.0, good["item"])
			cheap_food += 1
	for item in OLD_GOODS:
		assert_almost_eq(float(prices.get(item, -1.0)), PriceList.get_price(StringName(item)), 0.001, item)
	assert_between(cheap_food, 4, 5)


func test_the_goods_file_is_not_a_shop_of_its_own() -> void:
	var home: Dictionary = HomeManager.load_homes()[SHOP]
	assert_true(home.has("door"), "The goods must not replace the supermarket in homes.json")
	assert_true(home.get("shop", false))
	for spot in SPOTS:
		assert_true(home["spots"].has(spot), spot)


func test_spots_have_floor_and_are_free() -> void:
	await _enter()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var space := _root.get_world_3d().direct_space_state
	for spot in SPOTS:
		if not HomeManager.load_homes()[SHOP]["spots"].has(spot):
			continue
		var at := WorldPoints.resolve("home_%s_%s" % [SHOP, spot]).origin
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
		assert_false(hit.is_empty(), "Floor below " + spot)
		if not hit.is_empty():
			assert_almost_eq(float(hit["position"].y), at.y, 0.02, spot)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
		query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
		assert_true(space.intersect_shape(query, 1).is_empty(), spot + " is free")


func test_the_customer_stands_in_front_of_the_till_and_the_cashier_behind_it() -> void:
	var counter := _get_spot("counter")
	var cashier := _get_spot("cashier")
	assert_almost_eq(counter.x, cashier.x, 0.01)
	assert_almost_eq(absf(counter.z - cashier.z), 2.0, 0.01)


func test_walk_from_the_entrance_to_both_checkouts_and_the_offers() -> void:
	await _enter()
	var path: Array[Vector3] = [_get_spot("entrance"), Vector3(1.6, 0, -3.6), _get_spot("counter"), Vector3(1.6, 0, -3.6),
			Vector3(1.6, 0, -6.95), Vector3(4.6, 0, -6.95), Vector3(1.6, 0, -6.95), Vector3(-0.9, 0, -7.2),
			Vector3(-0.35, 0, -10.05), Vector3(-0.9, 0, -12.9), _get_spot("dairy"), Vector3(7.2, 0, -13.2), Vector3(7.2, 0, -12.6)]
	if HomeManager.load_homes()[SHOP]["spots"].has("offers"):
		path.append_array([_get_spot("drinks"), Vector3(5.6, 0, -13.2), Vector3(5.6, 0, -7.0), Vector3(7.8, 0, -7.0),
				Vector3(7.8, 0, -3.5), _get_spot("counter"), _get_spot("entrance")] as Array[Vector3])
	assert_true(await _walk(path), "Entrance, checkouts, offers, fridge, drinks and back")
	assert_almost_eq(_get_local().y, 0.0, 0.1)


func test_the_shop_stays_light_to_build() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	gut.p("%d triangles, %d colliders, %d ms" % [plan.get_triangle_count(), plan.get_collider_count(), Time.get_ticks_msec() - start])
	assert_lt(plan.get_triangle_count(), 120000)
	assert_gt(plan.get_collider_count(), 30)
