extends GutTest
## Restaurant Happy Garden: the data, the closed rooms on both floors and a walk up the stair with the real player.

const SHOP: StringName = &"happy_garden"
const OWNER: StringName = &"happy_garden_owner"
const SPOTS: Array[String] = ["entrance", "counter", "cashier", "table", "aquarium", "host", "stair_top"]
const ITEMS: Array[String] = ["babi_pangang", "nasi_goreng", "bami_goreng", "egg_foo_young", "chop_suey", "prawn_crackers",
		"spring_roll", "satay", "mini_spring_rolls", "jasmine_tea", "soda_can"]
## The whole interior in meters from the entrance door: x0, z0, x1, z1 and the top.
const ROOM: Array[float] = [-1.2, -11.0, 10.0, 0.0, 5.75]
const UP: float = 3.0
## Where the real building stands, from mapgen.locate.
const FACADE := Vector2(-123.97, 820.31)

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


func _to_local(world: Vector3) -> Vector3:
	return _homes._get_interior_transform(SHOP).affine_inverse() * world


func _get_local() -> Vector3:
	return _to_local(_player.global_position)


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


func test_the_shop_file_follows_the_contract() -> void:
	var homes := HomeManager.load_homes()
	assert_true(homes.has(SHOP))
	var shop: Dictionary = homes[SHOP]
	assert_true(shop["shop"])
	assert_eq(shop["sign"], "Happy Garden")
	assert_eq(shop["door"], "door_happy_garden")
	assert_false(shop.has("save_point"))
	assert_true(ResourceLoader.exists(shop["plan"]))
	assert_true(WorldPoints.has_point(shop["door"]))
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	# The customer stands 1 m in front of the counter and looks at the cashier behind it.
	var customer := _get_spot("counter")
	var cashier := _get_spot("cashier")
	assert_almost_eq(customer.x, cashier.x, 0.01)
	assert_between(customer.z - cashier.z, 2.0, 2.6)
	assert_eq(float(shop["spots"]["counter"][3]), 0.0)
	assert_eq(float(shop["spots"]["cashier"][3]), 180.0)
	# The restaurant is upstairs.
	assert_eq(_get_spot("entrance").y, 0.0)
	for spot: String in ["counter", "cashier", "table", "aquarium", "host", "stair_top"]:
		assert_eq(_get_spot(spot).y, UP, spot)
	assert_lt(_get_spot("host").distance_to(_get_spot("aquarium")), 2.5, "The host stands near the aquarium")


func test_the_door_stands_against_the_real_facade() -> void:
	var door := HomeManager.get_door(HomeManager.load_homes()[SHOP])
	var wall := door.origin - door.basis.z * float(HomeManager.load_homes()[SHOP]["wall"])
	assert_lt(Vector2(wall.x, wall.z).distance_to(FACADE), 0.15)


func test_goods_have_dutch_names_fair_prices_and_effects() -> void:
	var goods: Array = HomeManager.load_homes()[SHOP]["goods"]
	var ids: Array[String] = []
	var snake := RegEx.create_from_string("^[a-z]+(_[a-z]+)*$")
	var best := 0.0
	for good: Dictionary in goods:
		var item := str(good["item"])
		ids.append(item)
		assert_not_null(snake.search(item), item)
		assert_gt(str(good["name"]).length(), 3, item)
		assert_between(float(good["price"]), 1.5, 15.0, item)
		assert_between(float(good["health"]), 1.0, 75.0, item)
		assert_between(float(good["stamina"]), 1.0, 55.0, item)
		assert_false(str(good["group"]).is_empty(), item)
		best = maxf(best, float(good["health"]))
	assert_eq(ids, ITEMS)
	assert_gt(best, 60.0, "A big meal gives a lot")
	PriceList.reload()
	assert_has(PriceList.get_home_shops(), SHOP)
	assert_eq(PriceList.get_shop_goods(SHOP).size(), ITEMS.size())
	assert_between(float(PriceList.get_shop(SHOP)["till"]), 80.0, 250.0)
	assert_eq(PriceList.get_shop(SHOP)["staff"], &"", "The cashier is fictional")


func test_the_owner_has_no_name_and_five_lines() -> void:
	var people := PeopleManager.load_people()
	assert_true(people.has(OWNER))
	var host: Dictionary = people[OWNER]
	assert_eq(host["name"], "Eigenaar")
	assert_eq(str(host.get("nickname", "")), "")
	assert_eq(host["at"], "home_happy_garden_host")
	assert_eq(host["household"], String(SHOP))
	assert_false(host.get("playable", false))
	var lines: Array = host["chatter"]
	assert_eq(lines.size(), 5)
	for line: String in lines:
		assert_between(line.length(), 20, 100, line)
		assert_false(line.contains("\u2013") or line.contains("\u2014"), line)


func test_the_plan_is_small_and_shows_the_menu() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	gut.p("%d triangles, %d colliders, %d lamps, %d texts, %d ms" % [plan.get_triangle_count(), plan.get_collider_count(),
			plan._lights.size(), plan._labels.size(), Time.get_ticks_msec() - start])
	assert_gt(plan.get_collider_count(), 30)
	assert_lt(plan.get_triangle_count(), 60000)
	assert_lt(plan._lights.size(), 12)
	var text := ""
	for data in plan._labels:
		text += str(data["text"]) + "\n"
	assert_string_contains(text, "Happy Garden")
	assert_string_contains(text, "Afhalen")
	for good: Dictionary in HomeManager.load_homes()[SHOP]["goods"]:
		assert_string_contains(text, str(good["name"]))
		assert_string_contains(text, DutchFormat.euros(float(good["price"])))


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


func test_both_floors_are_closed() -> void:
	await _enter()
	var space := _root.get_world_3d().direct_space_state
	var holes := 0
	var rays := 0
	# Floor and ceiling of the first floor and the stairwell, every half meter.
	for i in 22:
		for j in 21:
			var at := Vector3(ROOM[0] + 0.35 + i * 0.5, UP + 1.9, ROOM[1] + 0.5 + j * 0.5)
			for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(at), _to_world(at + way * 9.0), PhysicsLayers.WORLD))
				rays += 1
				var y := 1000.0 if hit.is_empty() else _to_local(hit["position"]).y
				if y < -0.01 or y > ROOM[4] + 0.01:
					holes += 1
					gut.p("Hole %s from %s" % [way, at])
	# The hall below.
	for i in 4:
		for j in 5:
			var at := Vector3(-0.9 + i * 0.6, 1.9, -0.4 - j * 0.55)
			for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(at), _to_world(at + way * 6.0), PhysicsLayers.WORLD))
				rays += 1
				var y := 1000.0 if hit.is_empty() else _to_local(hit["position"]).y
				if y < -0.01 or y > 2.76:
					holes += 1
					gut.p("Hole %s from %s" % [way, at])
	# Walls, from a few places and heights on both floors, all around.
	var places: Array[Vector3] = [Vector3(0, 0, -1.5), Vector3(5.5, UP, -3.4), Vector3(0, UP, -9.0), Vector3(0, UP, -1.2),
			Vector3(4.4, UP, -9.05), Vector3(8.5, UP, -6.6)]
	for from in places:
		for height: float in [0.2, 1.4, 2.6]:
			for step in 72:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
				var start := from + Vector3.UP * height
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(start), _to_world(start + way * 30.0), PhysicsLayers.WORLD))
				rays += 1
				var is_inside := false
				if not hit.is_empty():
					var at := _to_local(hit["position"])
					is_inside = at.x > ROOM[0] - 0.1 and at.x < ROOM[2] + 0.1 and at.z > ROOM[1] - 0.1 and at.z < ROOM[3] + 0.1
				if not is_inside:
					holes += 1
					gut.p("Hole %s from %s" % [way, start])
	gut.p("%d rays" % rays)
	assert_eq(holes, 0)


func test_walk_up_the_stair_to_the_counter_a_table_and_the_aquarium_and_back_out() -> void:
	await _enter()
	assert_almost_eq(_get_local(), _get_spot("entrance"), Vector3(0.1, 0.1, 0.1))
	var up: Array[Vector3] = [_get_spot("stair_top"), Vector3(2.4, UP, -8.5), _get_spot("counter"), _get_spot("table"),
			Vector3(5.8, UP, -7.0), Vector3(2.4, UP, -8.5), _get_spot("aquarium")]
	assert_true(await _walk(up), "Up the stair and around the restaurant")
	assert_eq(_homes.get_current_home(), SHOP)
	# Behind the counter, to the host and to the corner above the front door.
	var around: Array[Vector3] = [Vector3(2.4, UP, -8.5), Vector3(4.4, UP, -8.0), Vector3(4.4, UP, -9.05), _get_spot("cashier"),
			Vector3(4.4, UP, -9.05), Vector3(4.4, UP, -8.0), Vector3(2.5, UP, -9.3), Vector3(1.8, UP, -7.0), Vector3(1.9, UP, -1.2),
			Vector3(0.2, UP, -1.4), Vector3(1.9, UP, -1.2), Vector3(1.8, UP, -7.0), Vector3(1.8, UP, -8.5)]
	assert_true(await _walk(around), "Around the counter and the stairwell")
	var down: Array[Vector3] = [_get_spot("stair_top"), Vector3(0, 0, -2.0), Vector3(0, 0, -0.6)]
	assert_true(await _walk(down), "Down the stair")
	assert_true(_player.is_on_floor())
	await _homes.leave()
	assert_false(_homes.is_inside())
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)


func test_the_stairwell_cannot_be_fallen_into() -> void:
	await _enter()
	assert_true(await _walk([_get_spot("stair_top"), Vector3(2.0, UP, -8.5), Vector3(2.0, UP, -5.4)] as Array[Vector3]))
	# Walks and jumps against the railing for two seconds.
	var target := _to_world(Vector3(0, UP, -5.4))
	var highest := 0.0
	Input.action_press("move_forward")
	for i in 120:
		if i % 40 == 0:
			var jump := InputEventAction.new()
			jump.action = &"jump"
			jump.pressed = true
			Input.parse_input_event(jump)
		var way := target - _player.global_position
		_camera.yaw = atan2(-way.x, -way.z)
		await get_tree().physics_frame
		highest = maxf(highest, _get_local().y)
	Input.action_release("move_forward")
	Input.action_release("jump")
	assert_gt(highest, UP + 0.3, "The player did jump")
	await wait_physics_frames(20)
	assert_gt(_get_local().x, 1.2, "Still beside the stairwell")
	assert_almost_eq(_get_local().y, UP, 0.15)


func test_door_round_trip() -> void:
	var entered: Array[String] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == &"home_entered":
			entered.append(data["home"])
	EventBus.game_event.connect(listen)
	await _enter()
	EventBus.game_event.disconnect(listen)
	assert_true(_homes.is_inside())
	assert_true(_homes.is_in_shop())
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
	var out := _homes._get_door(SHOP).basis.z
	assert_gt(Vector3.FORWARD.rotated(Vector3.UP, _camera.yaw).dot(out), 0.9)
