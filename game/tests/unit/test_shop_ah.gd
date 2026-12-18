extends GutTest
## The AH supermarket: its data, its interior as plain shapes, and a walk through it with the real player.

const SHOP: StringName = &"ah"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "fruit", "bread", "aisle", "dairy", "drinks", "service"]
const PLAYER_RADIUS: float = 0.35
## The room in meters from the entrance door: x0, z0, x1, z1 and the height.
const ROOM := Rect2(-10, -22, 24, 22)
const ROOM_HEIGHT: float = 3.6

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager


func before_each() -> void:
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


func after_each() -> void:
	Input.action_release("move_forward")


func _enter() -> void:
	_player.teleport(_homes.get_entrance(SHOP), 0.0)
	await _homes.enter(SHOP)
	await wait_physics_frames(10)


func _to_world(local: Vector3) -> Vector3:
	return _homes._get_interior_transform(SHOP) * local


func _get_local() -> Vector3:
	return _homes._get_interior_transform(SHOP).affine_inverse() * _player.global_position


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
			if ticks > 900:
				Input.action_release("move_forward")
				gut.p("Stuck at %s on the way to %s" % [_get_local(), point])
				return false
		Input.action_release("move_forward")
		await wait_physics_frames(5)
		if absf(_get_local().y) > 0.15:
			gut.p("At %s instead of %s" % [_get_local(), point])
			return false
	return true


func _spot(spot: String) -> Vector3:
	var at: Array = HomeManager.load_homes()[SHOP]["spots"][spot]
	return Vector3(at[0], at[1], at[2])


func test_the_shop_is_complete() -> void:
	var shop: Dictionary = HomeManager.load_homes()[SHOP]
	assert_true(shop["shop"])
	assert_eq(shop["sign"], "AH")
	assert_false(shop.has("save_point"))
	assert_true(ResourceLoader.exists(shop["plan"]))
	assert_eq(shop["texts"]["service"], "Servicebalie")
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	var door := HomeManager.get_door(shop)
	assert_true(door.origin.is_finite())
	assert_lt(door.origin.distance_to(WorldPoints.resolve("door_ah").origin), 5.0, "The door is at the point door_ah")


func test_goods_have_names_prices_and_effects() -> void:
	var goods: Array = HomeManager.load_homes()[SHOP]["goods"]
	var prices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://economy/data/prices.json"))["goods"]
	var snake_case := RegEx.create_from_string("^[a-z]+(_[a-z]+)*$")
	var items: Dictionary[String, bool] = {}
	var food := 0
	for good: Dictionary in goods:
		var item: String = good["item"]
		assert_not_null(snake_case.search(item), item)
		assert_false(items.has(item), item + " is listed once")
		items[item] = true
		assert_gt(str(good["name"]).length(), 2, item)
		assert_between(float(good["price"]), 0.3, 20.0, item)
		assert_between(float(good["health"]), 0.0, 50.0, item)
		assert_between(float(good["stamina"]), 0.0, 50.0, item)
		food += int(float(good["health"]) + float(good["stamina"]) > 0.0)
		if prices.has(item):
			assert_almost_eq(float(good["price"]), float(prices[item]["price"] if prices[item] is Dictionary else prices[item]), 0.001, item + " costs the same everywhere")
	assert_between(goods.size(), 10, 14)
	assert_gt(food, 7, "Enough to eat and drink")
	for item: String in ["bread", "cheese", "coffee", "sausage_roll", "cookies", "flowers", "jerrycan"]:
		assert_true(items.has(item), item)


func test_the_interior_is_cheap_to_build_and_draw() -> void:
	var plan: HomeFurniture
	var took := 100000
	for i in 3:
		var start := Time.get_ticks_msec()
		plan = HomeManager.create_plan(SHOP)
		took = mini(took, Time.get_ticks_msec() - start)
	gut.p("ah: %d triangles, %d colliders, %d lights, %d labels, %d surfaces, %d ms" % [plan.get_triangle_count(),
			plan.get_collider_count(), plan._lights.size(), plan._labels.size(), plan._surfaces.size(), took])
	assert_lt(plan.get_triangle_count(), 150000)
	assert_between(plan.get_collider_count(), 30, 80)
	assert_lt(plan._surfaces.size(), 5, "Few materials")
	assert_lt(plan._lights.size(), 16)
	assert_lt(took, 400)
	for data in plan._labels:
		var text: String = data["text"]
		assert_true(text == tr(text) and not text.contains("_") if not text.begins_with("SHOP_SIGN_") else tr(text) != text, text)
	var supermarket := HomeManager.create_plan(&"supermarket")
	var size := AABB()
	for data in plan._colliders:
		size = size.expand((data[0] as Transform3D).origin)
	var other := AABB()
	for data in supermarket._colliders:
		other = other.expand((data[0] as Transform3D).origin)
	assert_gt(size.size.x * size.size.z, other.size.x * other.size.z * 1.5, "Clearly bigger than the other supermarket")


func test_every_spot_is_free_and_on_the_floor() -> void:
	await _enter()
	assert_eq(_homes.get_current_home(), SHOP)
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = 1.8
	var space := _root.get_world_3d().direct_space_state
	for spot in SPOTS:
		var at := WorldPoints.resolve("home_ah_" + spot).origin
		assert_almost_eq(at.y, HomeManager.HEIGHT, 0.001, spot)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
		assert_false(hit.is_empty(), "Floor below " + spot)
		if not hit.is_empty():
			assert_almost_eq(float(hit["position"].y), at.y, 0.02, spot)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
		query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
		assert_true(space.intersect_shape(query, 1).is_empty(), spot + " is free")


func test_the_customer_faces_the_cashier_across_the_till() -> void:
	var manager := _homes
	var counter := manager.get_spot(SHOP, "counter")
	var cashier := manager.get_spot(SHOP, "cashier")
	var way := (cashier.origin - counter.origin)
	assert_between(way.length(), 1.5, 2.5)
	assert_gt((-counter.basis.z).dot(way.normalized()), 0.99, "The customer looks at the cashier")
	assert_gt((-cashier.basis.z).dot(-way.normalized()), 0.99, "The cashier looks at the customer")
	await _enter()
	var space := _root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(counter.origin + Vector3.UP * 0.5, cashier.origin + Vector3.UP * 0.5,
			PhysicsLayers.WORLD | PhysicsLayers.PROPS)
	assert_false(space.intersect_ray(query).is_empty(), "The till stands between them")
	query = PhysicsRayQueryParameters3D.create(counter.origin + Vector3.UP * 1.5, cashier.origin + Vector3.UP * 1.5,
			PhysicsLayers.WORLD | PhysicsLayers.PROPS)
	assert_true(space.intersect_ray(query).is_empty(), "The cashier can be seen and aimed at")


func test_the_room_is_closed() -> void:
	await _enter()
	var space := _root.get_world_3d().direct_space_state
	var misses := 0
	var rays := 0
	# From a grid of points at three heights straight to every side, up and down.
	for i in 12:
		for j in 11:
			var x := ROOM.position.x + 1.0 + i * 2.0
			var z := ROOM.position.y + 1.0 + j * 2.0
			for y: float in [0.3, 1.7, 3.2]:
				var from := Vector3(x, y, z)
				for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP, Vector3.DOWN]:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							_to_world(from), _to_world(from + way * 40.0), PhysicsLayers.WORLD))
					rays += 1
					var local := Vector3.INF
					if not hit.is_empty():
						local = _homes._get_interior_transform(SHOP).affine_inverse() * (hit["position"] as Vector3)
					var is_inside := local.x > ROOM.position.x - 0.2 and local.x < ROOM.end.x + 0.2 \
							and local.z > ROOM.position.y - 0.2 and local.z < 0.2 and local.y > -0.3 and local.y < ROOM_HEIGHT + 0.2
					misses += int(not is_inside)
	gut.p("%d rays" % rays)
	assert_eq(misses, 0, "No ray leaves the room")


func test_walk_from_the_entrance_through_the_aisles_to_the_counter() -> void:
	await _enter()
	assert_lt(_get_local().distance_to(_spot("entrance")), 0.3)
	var path: Array[Vector3] = [Vector3(0, 0, -6.2), _spot("aisle"), Vector3(-0.1, 0, -18.0), Vector3(0.3, 0, -20.45),
			_spot("dairy"), Vector3(11.6, 0, -20.45), Vector3(12.5, 0, -18.0), _spot("drinks"), Vector3(11.8, 0, -6.2),
			Vector3(4.5, 0, -6.0), _spot("counter"), Vector3(4.5, 0, -1.9), Vector3(0, 0, -0.6)]
	assert_true(await _walk(path), "Aisle, fridges, drinks, counter and back to the door")
	path = [_spot("service"), Vector3(-8.0, 0, -4.6), _spot("fruit"), Vector3(-8.0, 0, -12.5), _spot("bread"),
			Vector3(-4.2, 0, -19.0), Vector3(-4.2, 0, -6.3), Vector3(3.7, 0, -6.3), Vector3(3.7, 0, -17.0), Vector3(7.5, 0, -17.9),
			Vector3(7.5, 0, -6.3), _spot("entrance")]
	assert_true(await _walk(path), "Service desk, fruit, bread and the other aisles")


func test_closed_lanes_and_shelves_stop_the_player() -> void:
	await _enter()
	assert_true(await _walk([Vector3(7.95, 0, -6.2)] as Array[Vector3]))
	assert_false(await _walk([Vector3(7.95, 0, -2.0)] as Array[Vector3]), "The second checkout is closed")


func test_door_round_trip() -> void:
	var entered: Array[String] = []
	var on_event := func(event: StringName, data: Dictionary) -> void:
		if event == &"home_entered":
			entered.append(data["home"])
	EventBus.game_event.connect(on_event)
	await _enter()
	assert_true(_homes.is_inside())
	assert_true(_player.is_on_floor())
	assert_eq(entered, ["ah"] as Array[String])
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
	var distance := _camera.foot_distance
	await _homes.leave()
	EventBus.game_event.disconnect(on_event)
	assert_false(_homes.is_inside())
	assert_gt(_camera.foot_distance, distance, "The camera is back to normal")
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
