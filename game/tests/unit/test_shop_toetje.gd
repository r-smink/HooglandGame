extends GutTest
## Cafetaria 't Toetje: the data, the closed room and a walk through it with the real player.

const SHOP: StringName = &"toetje"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "table", "fridge", "kitchen"]
const ITEMS: Array[String] = ["fries", "fries_mayo", "frikandel", "croquette", "cheese_souffle", "meatball_roll", "kebab_roll",
		"durum", "kapsalon", "turkish_pizza", "milkshake", "soda_can", "coffee"]
const KEBAB: Array[String] = ["Broodje kebab", "Dürüm", "Kapsalon", "Turkse pizza"]
## The room in meters from the entrance door: x0, z0, x1, z1 and the ceiling.
const ROOM: Array[float] = [-5.0, -9.0, 5.0, 0.0, 2.75]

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
	assert_eq(shop["sign"], "'t Toetje")
	assert_false(shop.has("save_point"))
	assert_true(ResourceLoader.exists(shop["plan"]))
	assert_true(WorldPoints.has_point(shop["door"]))
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	# The customer stands 1 m in front of the counter and looks at the cashier behind it.
	var customer := _get_spot("counter")
	var cashier := _get_spot("cashier")
	assert_almost_eq(customer.x, cashier.x, 0.01)
	assert_almost_eq(customer.z, -4.0, 0.01)
	assert_between(customer.z - cashier.z, 2.0, 2.6)
	assert_eq(float(shop["spots"]["counter"][3]), 0.0)
	assert_eq(float(shop["spots"]["cashier"][3]), 180.0)


func test_goods_have_dutch_names_fair_prices_and_effects() -> void:
	var goods: Array = HomeManager.load_homes()[SHOP]["goods"]
	var ids: Array[String] = []
	var snake := RegEx.create_from_string("^[a-z]+(_[a-z]+)*$")
	for good: Dictionary in goods:
		var item := str(good["item"])
		ids.append(item)
		assert_not_null(snake.search(item), item)
		assert_gt(str(good["name"]).length(), 3, item)
		assert_between(float(good["price"]), 1.5, 8.0, item)
		assert_between(float(good["health"]), 1.0, 60.0, item)
		assert_between(float(good["stamina"]), 1.0, 40.0, item)
		assert_false(str(good["group"]).is_empty(), item)
	assert_eq(ids, ITEMS)


func test_kebab_is_a_group_of_its_own_and_the_groups_stay_together() -> void:
	var goods: Array = HomeManager.load_homes()[SHOP]["goods"]
	var kebab: Array[String] = []
	var groups: Array[String] = []
	for good: Dictionary in goods:
		if good["group"] == "Kebab":
			kebab.append(str(good["name"]))
		if groups.is_empty() or groups[-1] != good["group"]:
			groups.append(str(good["group"]))
	assert_eq(kebab, KEBAB)
	assert_eq(groups, ["Patat", "Snacks", "Kebab", "Drinken"] as Array[String])
	# The shop sells them, and they can be eaten.
	PriceList.reload()
	for item: StringName in [&"kebab_roll", &"durum", &"kapsalon", &"turkish_pizza"]:
		assert_has(PriceList.get_shop_goods(SHOP), item)
		assert_true(PriceList.is_new_food(item), item)
		assert_eq(PriceList.get_shop_group(SHOP, item), "Kebab")
	assert_eq(PriceList.get_shop(SHOP)["staff"], &"ali")


func test_the_plan_is_small_and_shows_the_menu() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	gut.p("%d triangles, %d colliders, %d lamps, %d texts, %d ms" % [plan.get_triangle_count(), plan.get_collider_count(),
			plan._lights.size(), plan._labels.size(), Time.get_ticks_msec() - start])
	assert_gt(plan.get_collider_count(), 20)
	assert_lt(plan.get_triangle_count(), 60000)
	assert_lt(plan._lights.size(), 12)
	var text := ""
	for data in plan._labels:
		text += str(data["text"]) + "\n"
	assert_string_contains(text, "'t Toetje")
	for good: Dictionary in HomeManager.load_homes()[SHOP]["goods"]:
		assert_string_contains(text, str(good["name"]))
		assert_string_contains(text, DutchFormat.euros(float(good["price"])))
	# The boards hang between the left wall and the storage, side by side.
	var boards: Array[float] = []
	for data in plan._labels:
		if str(data["text"]) in ["Patat", "Snacks", "Kebab", "Drinken"]:
			boards.append((data["at"] as Transform3D).origin.x)
	assert_eq(boards.size(), 4)
	assert_gt(boards[0] - 0.88, ROOM[0] + 0.07)
	assert_lt(boards[3] + 0.88, 2.6)
	for i in 3:
		assert_gt(boards[i + 1] - boards[i], 1.8)


func test_the_kebab_spit_turns_behind_the_counter() -> void:
	var plan := HomeManager.create_plan(SHOP)
	var room := plan.commit()
	add_child_autofree(room)
	var spit := room.get_node_or_null("KebabSpit") as Node3D
	assert_not_null(spit)
	if spit == null:
		return
	# Against the back wall, beside the cashier and below the menu boards.
	assert_between(spit.position.z, ROOM[1] + 0.3, ROOM[1] + 0.7)
	assert_between(absf(spit.position.x - _get_spot("cashier").x), 0.6, 1.5)
	assert_between(spit.position.y, 0.9, 1.1)
	var mesh := (spit.get_child(0).get_node("Mesh") as MeshInstance3D).get_aabb()
	assert_gt(mesh.size.y, 0.7, "A tall cone of meat")
	assert_lt(spit.position.y + mesh.end.y, 1.95, "Below the menu boards")
	assert_lt(maxf(mesh.size.x, mesh.size.z), 0.55)
	var before := spit.rotation.y
	await wait_process_frames(10)
	assert_ne(spit.rotation.y, before)
	assert_almost_eq(spit.position, (plan.get("_meat_at") as Transform3D).origin, Vector3.ONE * 0.001, "It turns on the spot")


func test_every_spot_is_free_and_on_the_floor() -> void:
	await _enter()
	assert_eq(_homes.get_current_home(), SHOP)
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
	var holes := 0
	var rays := 0
	# Floor and ceiling, every half meter.
	for i in 19:
		for j in 17:
			var at := Vector3(ROOM[0] + 0.5 + i * 0.5, 1.9, ROOM[1] + 0.5 + j * 0.5)
			for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(at), _to_world(at + way * 6.0), PhysicsLayers.WORLD))
				rays += 1
				var y := 1000.0 if hit.is_empty() else (_homes._get_interior_transform(SHOP).affine_inverse() * hit["position"] as Vector3).y
				if y < -0.01 or y > ROOM[4] + 0.01:
					holes += 1
					gut.p("Hole %s from %s" % [way, at])
	# Walls, from a few places and heights, all around.
	for from: Vector3 in [Vector3(0, 0, -2.5), Vector3(-2.5, 0, -7.0), Vector3(3.6, 0, -7.0), Vector3(2.1, 0, -5.5)]:
		for height: float in [0.2, 1.4, 2.6]:
			for step in 72:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
				var start := from + Vector3.UP * height
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(start), _to_world(start + way * 30.0), PhysicsLayers.WORLD))
				rays += 1
				var is_inside := false
				if not hit.is_empty():
					var at: Vector3 = _homes._get_interior_transform(SHOP).affine_inverse() * hit["position"]
					is_inside = at.x > ROOM[0] - 0.1 and at.x < ROOM[2] + 0.1 and at.z > ROOM[1] - 0.1 and at.z < ROOM[3] + 0.1
				if not is_inside:
					holes += 1
					gut.p("Hole %s from %s" % [way, start])
	gut.p("%d rays" % rays)
	assert_eq(holes, 0)


func test_walk_from_the_door_to_the_counter_the_tables_and_the_kitchen() -> void:
	await _enter()
	assert_almost_eq(_get_local(), _get_spot("entrance"), Vector3(0.1, 0.1, 0.1))
	var path: Array[Vector3] = [_get_spot("counter"), _get_spot("table"), Vector3(2.6, 0, -3.8), _get_spot("fridge"),
			_get_spot("snack_wall"), Vector3(2.1, 0, -4.4), Vector3(2.1, 0, -6.3), _get_spot("cashier"), _get_spot("kitchen"),
			Vector3(3.6, 0, -7.0), Vector3(2.1, 0, -6.3), Vector3(2.1, 0, -4.4), Vector3(0, 0, -0.6)]
	assert_true(await _walk(path))
	assert_true(_player.is_on_floor())


func test_door_round_trip() -> void:
	var entered: Array[String] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == &"home_entered":
			entered.append(data["home"])
	EventBus.game_event.connect(listen)
	await _enter()
	EventBus.game_event.disconnect(listen)
	assert_true(_homes.is_inside())
	assert_true(_player.is_on_floor())
	assert_eq(entered, [String(SHOP)] as Array[String])
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
	var distance := _camera.foot_distance
	await _homes.leave()
	assert_false(_homes.is_inside())
	assert_gt(_camera.foot_distance, distance, "The camera is back to normal")
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
	# The door stands against the real facade and the player looks away from it.
	var out := _homes._get_door(SHOP).basis.z
	assert_gt(Vector3.FORWARD.rotated(Vector3.UP, _camera.yaw).dot(out), 0.9)
