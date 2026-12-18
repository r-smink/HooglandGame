extends GutTest
## The Nettorama: its data, and a walk through the shop with the real player and camera.

const SHOP: StringName = &"nettorama"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "drinks", "bread", "aisle", "dairy", "freezer", "bottles"]
const HALF: float = 11.0
const DEPTH: float = 20.0
const TOP: float = 4.0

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


func _hits(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(_to_world(from), _to_world(to), PhysicsLayers.WORLD)
	return not _root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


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
		if absf(_get_local().y - point.y) > 0.15:
			gut.p("At %s instead of %s" % [_get_local(), point])
			return false
	return true


func test_the_shop_has_a_door_a_plan_and_all_spots() -> void:
	var homes := HomeManager.load_homes()
	assert_true(homes.has(SHOP))
	var shop: Dictionary = homes[SHOP]
	assert_true(shop["shop"])
	assert_eq(shop["sign"], "Nettorama")
	assert_true(ResourceLoader.exists(shop["plan"]))
	assert_false(shop.has("save_point"))
	assert_true(WorldPoints.resolve(shop["door"]).origin.is_finite())
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	# The customer stands 1 m in front of the till and looks at the cashier behind it.
	var counter: Array = shop["spots"]["counter"]
	var cashier: Array = shop["spots"]["cashier"]
	assert_almost_eq(float(cashier[0]) - float(counter[0]), 2.3, 0.3)
	assert_eq(float(counter[2]), float(cashier[2]))
	assert_eq(float(counter[3]), -90.0)
	assert_eq(float(cashier[3]), 90.0)


func test_goods_are_cheap_and_complete() -> void:
	var goods: Array = HomeManager.load_homes()[SHOP]["goods"]
	var prices: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://economy/data/prices.json"))["goods"]
	var id_form := RegEx.create_from_string("^[a-z]+(_[a-z]+)*$")
	var seen: Dictionary[String, bool] = {}
	assert_between(goods.size(), 9, 12)
	for good: Dictionary in goods:
		var item: String = good["item"]
		assert_not_null(id_form.search(item), item)
		assert_false(seen.has(item), item)
		seen[item] = true
		assert_false(str(good["name"]).is_empty(), item)
		assert_gt(float(good["price"]), 0.0, item)
		assert_between(float(good["health"]), 0.0, 40.0, item)
		assert_between(float(good["stamina"]), 0.0, 60.0, item)
		if prices.has(item):
			assert_lt(float(good["price"]), float(prices[item]["price"] if prices[item] is Dictionary else prices[item]), "%s is cheaper than elsewhere" % item)
	for item: String in ["bread", "cheese", "coffee", "sausage_roll", "cookies", "flowers", "jerrycan"]:
		assert_true(seen.has(item), item)


func test_the_plan_is_cheap_to_build() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	var spent := Time.get_ticks_msec() - start
	gut.p("%d triangles, %d colliders, %d lights, %d labels, %d surfaces, %d ms" % [plan.get_triangle_count(),
			plan.get_collider_count(), plan._lights.size(), plan._labels.size(), plan._surfaces.size(), spent])
	assert_lt(plan.get_triangle_count(), 200000)
	assert_gt(plan.get_collider_count(), 20)
	assert_lt(plan._surfaces.size(), 6, "Few materials")
	assert_lt(plan._lights.size(), 14)
	assert_lt(spent, 1500)


func test_every_spot_is_free_and_on_the_floor() -> void:
	await _enter()
	assert_eq(_homes.get_current_home(), SHOP)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var space := _root.get_world_3d().direct_space_state
	for spot in SPOTS:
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


func test_the_room_is_closed() -> void:
	await _enter()
	var open := 0
	for height: float in [0.2, 1.1, 2.0, 3.6]:
		var x := -HALF + 0.25
		while x < HALF:
			open += int(not _hits(Vector3(x, height, -0.5), Vector3(x, height, 0.6)))
			open += int(not _hits(Vector3(x, height, -DEPTH + 0.5), Vector3(x, height, -DEPTH - 0.6)))
			x += 0.5
		var z := -DEPTH + 0.25
		while z < 0.0:
			open += int(not _hits(Vector3(-HALF + 0.5, height, z), Vector3(-HALF - 0.6, height, z)))
			open += int(not _hits(Vector3(HALF - 0.5, height, z), Vector3(HALF + 0.6, height, z)))
			z += 0.5
	assert_eq(open, 0, "Holes in the walls")
	open = 0
	for i in 22:
		for j in 20:
			var at := Vector3(-HALF + 0.5 + i, 3.8, -0.5 - j)
			open += int(not _hits(at, at + Vector3.UP))
			open += int(not _hits(Vector3(at.x, 0.3, at.z), Vector3(at.x, -0.5, at.z)))
	assert_eq(open, 0, "Holes in the floor or the ceiling")


func test_walk_from_the_entrance_through_the_aisles_to_the_counter() -> void:
	await _enter()
	var path: Array[Vector3] = [Vector3(0, 0, -6.5), Vector3(0, 0, -17.5), Vector3(-8.3, 0, -17.5), Vector3(-8.3, 0, -6.5),
			Vector3(-4.0, 0, -6.5), Vector3(-4.0, 0, -17.5), Vector3(4.1, 0, -17.5), Vector3(4.1, 0, -6.5), Vector3(8.75, 0, -6.5),
			Vector3(8.75, 0, -17.5), Vector3(8.75, 0, -6.5), Vector3(1.25, 0, -6.5), Vector3(1.25, 0, -3.5)]
	assert_true(await _walk(path))
	var counter := _homes.get_spot(SHOP, "counter").origin
	assert_lt(_player.global_position.distance_to(counter), 0.4)
	# Past the till to the door, and out.
	assert_true(await _walk([Vector3(1.25, 0, -1.8), Vector3(0, 0, -0.5)] as Array[Vector3]))


func test_door_round_trip() -> void:
	await _enter()
	assert_true(_homes.is_inside())
	assert_true(_player.is_on_floor())
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
	var spot := _homes.get_spot(SHOP, "entrance").origin
	assert_lt(_player.global_position.distance_to(spot), 0.3)
	await _homes.leave()
	assert_false(_homes.is_inside())
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
	# The door looks at the building, away from the Hamseweg.
	var road := Vector3(-27.7, 0, 1051.4)
	var forward := -HomeManager.get_door(HomeManager.load_homes()[SHOP]).basis.z
	assert_lt(forward.dot((road - door).normalized()), -0.8)
