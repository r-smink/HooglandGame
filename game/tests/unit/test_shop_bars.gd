extends GutTest
## The three bars: Cafe de Noot, De Faam and De Kolk. The data, the goods with alcohol, the closed rooms
## and a walk through each of them with the real player.

const ALCOHOL: Array[float] = [1.0, 1.2, 1.5, 1.6]
## Per bar: the name, the room in meters from the entrance door (x0, z0, x1, z1 and the ceiling), the spots of its
## own, and the walk: names of spots and loose points.
const BARS: Dictionary = {
	&"noot": {
		"sign": "Cafe de Noot", "room": [-6.0, -10.0, 6.0, 0.0, 2.75], "spots": ["pool", "darts", "toilet"],
		"walk": ["counter", "table", Vector3(0.5, 0, -3.0), "pool", Vector3(2.1, 0, -6.2), "darts", "toilet",
				Vector3(2.6, 0, -8.5), "cashier", Vector3(2.6, 0, -8.5), Vector3(2.4, 0, -6.4), Vector3(0, 0, -0.6)],
	},
	&"faam": {
		"sign": "De Faam", "room": [-8.0, -13.0, 8.0, 0.0, 3.3], "spots": ["terrace", "stage", "toilet"],
		"walk": ["counter", "table", "terrace", Vector3(1.2, 0, -6.3), "stage", Vector3(0, 0, -10.0), "toilet",
				Vector3(-3.2, 0, -10.4), Vector3(-5.2, 0, -11.35), Vector3(-6.9, 0, -11.35), "cashier", Vector3(-6.8, 0, -4.3),
				Vector3(-1.5, 0, -4.4), Vector3(0, 0, -0.8)],
	},
	&"kolk": {
		"sign": "De Kolk", "room": [-7.0, -14.0, 7.0, 0.0, 3.1], "spots": ["tv", "trophies", "foosball", "toilet"],
		"walk": ["counter", "table", Vector3(1.6, 0, -1.4), "foosball", Vector3(-1.8, 0, -1.4), Vector3(-5.3, 0, -1.3),
				"trophies", "tv", Vector3(-5.4, 0, -10.55), Vector3(4.5, 0, -10.55), "toilet", Vector3(3.6, 0, -12.55), "cashier",
				Vector3(3.6, 0, -12.55), Vector3(4.5, 0, -10.55), Vector3(0.3, 0, -10.55), Vector3(0, 0, -0.8)],
	},
}

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager


func before_each() -> void:
	PriceList.reload()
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


func _enter(bar: StringName) -> void:
	_player.teleport(_homes.get_entrance(bar), 0.0)
	await _homes.enter(bar)
	await wait_physics_frames(10)


func _to_world(bar: StringName, local: Vector3) -> Vector3:
	return _homes._get_interior_transform(bar) * local


func _to_local(bar: StringName, world: Vector3) -> Vector3:
	return _homes._get_interior_transform(bar).affine_inverse() * world


func _get_spot(bar: StringName, spot: String) -> Vector3:
	var at: Array = HomeManager.load_homes()[bar]["spots"][spot]
	return Vector3(at[0], at[1], at[2])


## Walks straight to each point, in meters from the entrance door. Returns false when the player gets stuck.
func _walk(bar: StringName, points: Array[Vector3]) -> bool:
	for point in points:
		var target := _to_world(bar, point)
		var ticks := 0
		Input.action_press("move_forward")
		while Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z).length() > 0.2:
			var way := target - _player.global_position
			_camera.yaw = atan2(-way.x, -way.z)
			await get_tree().physics_frame
			ticks += 1
			if ticks > 700:
				Input.action_release("move_forward")
				gut.p("%s: stuck at %s on the way to %s" % [bar, _to_local(bar, _player.global_position), point])
				return false
		Input.action_release("move_forward")
		await wait_physics_frames(5)
		if absf(_to_local(bar, _player.global_position).y - point.y) > 0.15:
			gut.p("%s: at %s instead of %s" % [bar, _to_local(bar, _player.global_position), point])
			return false
	return true


func test_the_bar_files_follow_the_contract() -> void:
	var homes := HomeManager.load_homes()
	for bar: StringName in BARS:
		assert_true(homes.has(bar), bar)
		var shop: Dictionary = homes[bar]
		assert_true(shop["shop"], bar)
		assert_eq(shop["sign"], BARS[bar]["sign"])
		assert_eq(shop["door"], "door_" + bar)
		assert_false(shop.has("save_point"), bar)
		assert_true(ResourceLoader.exists(shop["plan"]), bar)
		assert_true(WorldPoints.has_point(shop["door"]), bar)
		for spot: String in ["entrance", "counter", "cashier", "table"] + BARS[bar]["spots"]:
			assert_true(shop["spots"].has(spot), "%s has %s" % [bar, spot])
		# The customer stands 1 m in front of the bar and looks at the cashier behind it.
		var customer := _get_spot(bar, "counter")
		var cashier := _get_spot(bar, "cashier")
		assert_almost_eq(customer.distance_to(cashier), 2.35, 0.01, bar)
		var look := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(shop["spots"]["counter"][3])))
		assert_gt(look.dot((cashier - customer).normalized()), 0.99, bar + " customer looks at the cashier")
		look = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(shop["spots"]["cashier"][3])))
		assert_gt(look.dot((customer - cashier).normalized()), 0.99, bar + " cashier looks at the customer")
		# The economy knows the bar as a shop inside a building.
		assert_has(PriceList.get_home_shops(), bar)
		assert_eq(PriceList.get_shop(bar)["title"], BARS[bar]["sign"])
		assert_eq(PriceList.get_shop_goods(bar).size(), (shop["goods"] as Array).size(), bar)


func test_goods_have_dutch_names_fair_prices_and_effects() -> void:
	var homes := HomeManager.load_homes()
	var snake := RegEx.create_from_string("^[a-z]+(_[a-z]+)*$")
	var known: Dictionary[String, Dictionary] = {}
	var menus: Array[String] = []
	for bar: StringName in BARS:
		var goods: Array = homes[bar]["goods"]
		var ids: Array[String] = []
		var drinks := 0
		var others := 0
		var groups: Dictionary[String, int] = {}
		for good: Dictionary in goods:
			var item := str(good["item"])
			var where := "%s %s" % [bar, item]
			assert_does_not_have(ids, item, where)
			ids.append(item)
			assert_not_null(snake.search(item), where)
			assert_gt(str(good["name"]).length(), 3, where)
			assert_between(float(good["price"]), 1.0, 10.0, where)
			assert_almost_eq(PriceList.get_shop_price(bar, StringName(item)), float(good["price"]), 0.001, where)
			assert_false(str(good["group"]).is_empty(), where)
			groups[str(good["group"])] = int(groups.get(str(good["group"]), 0)) + 1
			if good.has("alcohol"):
				drinks += 1
				assert_has(ALCOHOL, float(good["alcohol"]), where)
				assert_eq(float(good["health"]), 0.0, where)
				assert_eq(float(good["stamina"]), 0.0, where)
			else:
				others += 1
				assert_between(float(good["health"]), 1.0, 40.0, where)
				assert_between(float(good["stamina"]), 1.0, 40.0, where)
			# An item is the same thing in every bar.
			if known.has(item):
				for key: String in ["name", "health", "stamina"]:
					assert_eq(good[key], known[item][key], where + " " + key)
				assert_eq(good.get("alcohol", 0.0), known[item].get("alcohol", 0.0), where)
			known[item] = good
		assert_has(ids, "beer", bar)
		assert_gte(drinks, 3, bar + " sells alcohol")
		assert_gte(others, 6, bar + " sells food and drinks without alcohol")
		for group in groups:
			assert_lte(groups[group], 4, "%s: %s fits on its board" % [bar, group])
		menus.append(",".join(ids))
	assert_ne(menus[0], menus[1])
	assert_ne(menus[1], menus[2])
	assert_ne(menus[0], menus[2])
	assert_eq(str(known["beer"]["name"]), "Biertje")
	assert_eq(float(known["beer"]["alcohol"]), 1.0)
	assert_eq(float(known["wine"]["alcohol"]), 1.2)
	assert_eq(float(known["jenever"]["alcohol"]), 1.5)
	assert_eq(float(known["shot"]["alcohol"]), 1.5)
	assert_eq(float(known["special_beer"]["alcohol"]), 1.6)


func test_the_plans_are_small_and_show_the_menu() -> void:
	for bar: StringName in BARS:
		var start := Time.get_ticks_msec()
		var plan := HomeManager.create_plan(bar)
		gut.p("%s: %d triangles, %d colliders, %d lamps, %d texts, %d ms" % [bar, plan.get_triangle_count(),
				plan.get_collider_count(), plan._lights.size(), plan._labels.size(), Time.get_ticks_msec() - start])
		assert_gt(plan.get_collider_count(), 20, bar)
		assert_lt(plan.get_triangle_count(), 60000, bar)
		assert_lt(plan._lights.size(), 13, bar)
		assert_eq(plan.pen, Transform3D.IDENTITY, bar)
		var text := ""
		for data in plan._labels:
			text += str(data["text"]) + "\n"
		assert_string_contains(text, BARS[bar]["sign"])
		for good: Dictionary in HomeManager.load_homes()[bar]["goods"]:
			assert_string_contains(text, str(good["name"]))
			assert_string_contains(text, DutchFormat.euros(float(good["price"])))
			assert_string_contains(text, str(good["group"]))


func test_every_spot_is_free_and_on_the_floor() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	for bar: StringName in BARS:
		await _enter(bar)
		assert_eq(_homes.get_current_home(), bar)
		var space := _root.get_world_3d().direct_space_state
		for spot: String in HomeManager.load_homes()[bar]["spots"]:
			var where := "%s %s" % [bar, spot]
			var at := WorldPoints.resolve("home_%s_%s" % [bar, spot]).origin
			assert_almost_eq(at, _to_world(bar, _get_spot(bar, spot)), Vector3.ONE * 0.01, where)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
			assert_false(hit.is_empty(), "Floor below " + where)
			if not hit.is_empty():
				assert_almost_eq(float(hit["position"].y), at.y, 0.02, where)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
			query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
			assert_true(space.intersect_shape(query, 1).is_empty(), where + " is free")
		await _homes.leave()


func test_the_rooms_are_closed() -> void:
	for bar: StringName in BARS:
		await _enter(bar)
		var room: Array = BARS[bar]["room"]
		var space := _root.get_world_3d().direct_space_state
		var holes := 0
		var rays := 0
		# Floor and ceiling, every half meter.
		var x := float(room[0]) + 0.5
		while x < float(room[2]):
			var z := float(room[1]) + 0.5
			while z < float(room[3]):
				var at := Vector3(x, 1.9, z)
				for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							_to_world(bar, at), _to_world(bar, at + way * 6.0), PhysicsLayers.WORLD))
					rays += 1
					var y := 1000.0 if hit.is_empty() else _to_local(bar, hit["position"]).y
					if y < -0.01 or y > float(room[4]) + 0.01:
						holes += 1
						gut.p("%s: hole %s from %s" % [bar, way, at])
				z += 0.5
			x += 0.5
		# Walls, from the spots and at a few heights, all around.
		for spot: String in ["entrance", "counter", "cashier", "table", "toilet"]:
			for height: float in [0.2, 1.4, float(room[4]) - 0.15]:
				for step in 72:
					var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
					var start := _get_spot(bar, spot) + Vector3.UP * height
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							_to_world(bar, start), _to_world(bar, start + way * 40.0), PhysicsLayers.WORLD))
					rays += 1
					var is_inside := false
					if not hit.is_empty():
						var at := _to_local(bar, hit["position"])
						is_inside = at.x > float(room[0]) - 0.1 and at.x < float(room[2]) + 0.1 \
								and at.z > float(room[1]) - 0.1 and at.z < float(room[3]) + 0.1
					if not is_inside:
						holes += 1
						gut.p("%s: hole %s from %s" % [bar, way, start])
		gut.p("%s: %d rays" % [bar, rays])
		assert_eq(holes, 0, bar)
		await _homes.leave()


func test_walk_from_the_door_to_the_bar_the_tables_and_the_rest() -> void:
	for bar: StringName in BARS:
		await _enter(bar)
		assert_almost_eq(_to_local(bar, _player.global_position), _get_spot(bar, "entrance"), Vector3(0.1, 0.1, 0.1))
		var path: Array[Vector3] = []
		for part: Variant in BARS[bar]["walk"]:
			path.append(_get_spot(bar, part) if part is String else part)
		assert_true(await _walk(bar, path), bar)
		assert_true(_player.is_on_floor(), bar)
		await _homes.leave()


func test_door_round_trip() -> void:
	var entered: Array[String] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == &"home_entered":
			entered.append(data["home"])
	EventBus.game_event.connect(listen)
	for bar: StringName in BARS:
		entered.clear()
		await _enter(bar)
		assert_true(_homes.is_inside(), bar)
		assert_true(_homes.is_in_shop(), bar)
		assert_true(_player.is_on_floor(), bar)
		assert_eq(entered, [String(bar)] as Array[String])
		assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
		var distance := _camera.foot_distance
		await _homes.leave()
		assert_false(_homes.is_inside(), bar)
		assert_gt(_camera.foot_distance, distance, "The camera is back to normal")
		var door := _homes.get_entrance(bar)
		assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5, bar)
		assert_lt(_player.global_position.y, 5.0, bar)
		# The door stands against the real facade and the player looks away from it.
		var out := _homes._get_door(bar).basis.z
		assert_gt(Vector3.FORWARD.rotated(Vector3.UP, _camera.yaw).dot(out), 0.9, bar)
	EventBus.game_event.disconnect(listen)
