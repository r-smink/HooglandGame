extends GutTest
## Blom Hoogland, the bike shop: the data, the closed room with its bikes, a walk through it with the real player
## and the door against the real building at the Zevenhuizerstraat.

const SHOP: StringName = &"blom"
const SIGN: String = "Blom Hoogland"
## The room in meters from the entrance door: x0, z0, x1, z1 and the ceiling.
const ROOM: Array[float] = [-5.5, -12.0, 5.5, 0.0, 2.75]
const SPOTS: Array[String] = ["entrance", "counter", "mechanic", "bikes", "poster", "rack", "workshop"]
## Names of spots and loose points, from the door through the whole shop and back.
const WALK: Array = ["counter", "rack", Vector3(1.0, 0, -2.4), "bikes", Vector3(-2.9, 0, -8.2), "poster", "workshop",
		"mechanic", Vector3(1.6, 0, -7.2), Vector3(0, 0, -0.8)]
## The chunk of the generated world that holds the shop.
const CHUNK := Vector2i(0, -1)
const CHUNK_FILE: String = "res://world/generated/chunk_%d_%d.scn"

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


func _enter() -> void:
	_player.teleport(_homes.get_entrance(SHOP), 0.0)
	await _homes.enter(SHOP)
	await wait_physics_frames(10)


func _to_world(local: Vector3) -> Vector3:
	return _homes._get_interior_transform(SHOP) * local


func _to_local(world: Vector3) -> Vector3:
	return _homes._get_interior_transform(SHOP).affine_inverse() * world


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
			if ticks > 700:
				Input.action_release("move_forward")
				gut.p("Stuck at %s on the way to %s" % [_to_local(_player.global_position), point])
				return false
		Input.action_release("move_forward")
		await wait_physics_frames(5)
		if absf(_to_local(_player.global_position).y - point.y) > 0.15:
			gut.p("At %s instead of %s" % [_to_local(_player.global_position), point])
			return false
	return true


func test_the_shop_file_follows_the_contract() -> void:
	var homes := HomeManager.load_homes()
	assert_true(homes.has(SHOP))
	var shop: Dictionary = homes[SHOP]
	assert_eq(SHOP, WillemBuddy.SHOP, "The home id that Willem waits in")
	assert_eq(shop["sign"], SIGN)
	assert_eq(shop["door"], "door_blom")
	assert_true(WorldPoints.has_point(shop["door"]))
	assert_true(ResourceLoader.exists(shop["plan"]))
	for spot in SPOTS:
		assert_true(shop["spots"].has(spot), spot)
	assert_true(shop["spots"].has(WillemBuddy.SHOP_SPOT), "The spot of Willem")
	assert_string_contains(str(shop["texts"]["sub"]), "Fietsenwinkel")
	assert_null(RegEx.create_from_string("[0-9]").search(str(shop["sign"])), "No house number on the sign")
	# Nothing is sold here and nobody stands behind the till: Willem is the one who is there.
	assert_false(shop.get("shop", false))
	assert_false(shop.has("goods"))
	assert_false(shop["spots"].has("cashier"))
	assert_false(shop.has("save_point"))
	assert_does_not_have(PriceList.get_home_shops(), SHOP)
	# Willem looks into the shop, at whoever comes in.
	var mechanic := _get_spot("mechanic")
	var look := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(shop["spots"]["mechanic"][3])))
	assert_gt(look.dot((_get_spot("entrance") - mechanic).normalized()), 0.9)
	assert_lt(mechanic.z, -7.9, "In the workshop corner")
	assert_gt(mechanic.x, 1.1, "In the workshop corner")


func test_the_plan_is_small_and_shows_what_the_shop_is() -> void:
	var start := Time.get_ticks_msec()
	var plan := HomeManager.create_plan(SHOP)
	var built := Time.get_ticks_msec() - start
	assert_gt(plan.get_collider_count(), 20)
	assert_lt(plan.get_triangle_count(), 60000)
	assert_lt(plan._lights.size(), 12)
	assert_eq(plan.pen, Transform3D.IDENTITY)
	var text := ""
	for data in plan._labels:
		text += str(data["text"]) + "\n"
	var texts: Dictionary = HomeManager.load_homes()[SHOP]["texts"]
	assert_string_contains(text, SIGN)
	for key: String in texts:
		assert_string_contains(text, str(texts[key]))
		assert_false(str(texts[key]).contains("\u2013") or str(texts[key]).contains("\u2014"), key)
	# The bikes are meshes of BicycleBuilder, merged into one mesh with one material.
	var bikes: int = plan.call("get_bike_count")
	assert_between(bikes, 12, 18)
	start = Time.get_ticks_msec()
	var room := plan.commit()
	var committed := Time.get_ticks_msec() - start
	var stock := room.get_node("Bikes") as MeshInstance3D
	assert_not_null(stock)
	if stock != null:
		assert_eq(stock.mesh.get_surface_count(), 1)
		@warning_ignore("integer_division")
		var triangles := (stock.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		gut.p("%s: %d triangles, %d colliders, %d lamps, %d texts, %d ms. %d bikes in one mesh of %d triangles, commit %d ms" % [
				SHOP, plan.get_triangle_count(), plan.get_collider_count(), plan._lights.size(), plan._labels.size(), built,
				bikes, triangles, committed])
		assert_gt(triangles, bikes * 1000)
		assert_lt(triangles, 90000)
		var box := stock.mesh.get_aabb()
		assert_gt(box.position.x, ROOM[0])
		assert_lt(box.end.x, ROOM[2])
		assert_gt(box.position.z, ROOM[1])
		assert_lt(box.end.z, ROOM[3])
		assert_gt(box.position.y, 0.0)
	# The first time the paints are made too, after that only the merge is left.
	start = Time.get_ticks_usec()
	plan.call("merge_bikes")
	gut.p("Merging the bikes again: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	var meshes := 0
	for child in room.get_children():
		if child is MeshInstance3D:
			meshes += 1
	assert_eq(meshes, 2, "The room and the bikes")
	room.free()


func test_every_spot_is_free_and_on_the_floor() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	await _enter()
	assert_eq(_homes.get_current_home(), SHOP)
	assert_false(_homes.is_in_shop(), "Not a shop of the economy")
	var space := _root.get_world_3d().direct_space_state
	for spot: String in HomeManager.load_homes()[SHOP]["spots"]:
		var local := _get_spot(spot)
		assert_between(local.x, ROOM[0] + 0.5, ROOM[2] - 0.5, spot)
		assert_between(local.z, ROOM[1] + 0.5, ROOM[3] - 0.5, spot)
		var at := WorldPoints.resolve("home_%s_%s" % [SHOP, spot]).origin
		assert_almost_eq(at, _to_world(local), Vector3.ONE * 0.01, spot)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
		assert_false(hit.is_empty(), "Floor below " + spot)
		if not hit.is_empty():
			assert_almost_eq(float(hit["position"].y), at.y, 0.02, spot)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
		query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
		assert_true(space.intersect_shape(query, 1).is_empty(), spot + " is free")
	await _homes.leave()


func test_the_room_is_closed() -> void:
	await _enter()
	var space := _root.get_world_3d().direct_space_state
	var holes := 0
	var rays := 0
	# Floor and ceiling, every half meter.
	var x := ROOM[0] + 0.5
	while x < ROOM[2]:
		var z := ROOM[1] + 0.5
		while z < ROOM[3]:
			var at := Vector3(x, 1.9, z)
			for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(at), _to_world(at + way * 6.0), PhysicsLayers.WORLD))
				rays += 1
				var y := 1000.0 if hit.is_empty() else _to_local(hit["position"]).y
				if y < -0.01 or y > ROOM[4] + 0.01:
					holes += 1
					gut.p("Hole %s from %s" % [way, at])
			z += 0.5
		x += 0.5
	# Walls, from the spots and at a few heights, all around.
	for spot in SPOTS:
		for height: float in [0.2, 1.4, ROOM[4] - 0.15]:
			for step in 72:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
				var start := _get_spot(spot) + Vector3.UP * height
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						_to_world(start), _to_world(start + way * 40.0), PhysicsLayers.WORLD))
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
	await _homes.leave()


func test_walk_from_the_door_along_the_bikes_to_the_workshop() -> void:
	await _enter()
	assert_almost_eq(_to_local(_player.global_position), _get_spot("entrance"), Vector3(0.1, 0.1, 0.1))
	var path: Array[Vector3] = []
	for part: Variant in WALK:
		path.append(_get_spot(part) if part is String else part)
	assert_true(await _walk(path))
	assert_true(_player.is_on_floor())
	await _homes.leave()


func test_door_round_trip() -> void:
	var entered: Array[String] = []
	var listen := func(event: StringName, data: Dictionary) -> void:
		if event == &"home_entered":
			entered.append(data["home"])
	EventBus.game_event.connect(listen)
	await _enter()
	assert_true(_homes.is_inside())
	assert_true(_player.is_on_floor())
	assert_eq(entered, [String(SHOP)] as Array[String])
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT, 0.1)
	await _homes.leave()
	assert_false(_homes.is_inside())
	var door := _homes.get_entrance(SHOP)
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
	# The player looks away from the facade.
	var out := _homes._get_door(SHOP).basis.z
	assert_gt(Vector3.FORWARD.rotated(Vector3.UP, _camera.yaw).dot(out), 0.9)
	EventBus.game_event.disconnect(listen)


## The door point comes from the address register. Here it is held against the building as it was generated.
func test_the_door_stands_against_the_real_building() -> void:
	var home: Dictionary = HomeManager.load_homes()[SHOP]
	var door := HomeManager.get_door(home)
	var wall := float(home["wall"])
	assert_eq(door.origin.y, 0.0)
	assert_between(wall, 0.8, 2.0)
	assert_eq(WorldInfo.get_chunk_at(door.origin), CHUNK)
	var path := CHUNK_FILE % [CHUNK.x, CHUNK.y]
	if not ResourceLoader.exists(path):
		pending("No generated world")
		return
	var chunk: Node3D = (load(path) as PackedScene).instantiate()
	chunk.position = Vector3(CHUNK.x, 0.0, CHUNK.y) * WorldInfo.CHUNK_SIZE
	_root.add_child(chunk)
	await wait_physics_frames(3)
	var space := _root.get_world_3d().direct_space_state
	var to_wall := -door.basis.z
	var side := door.basis.x
	# The facade is `wall` meters ahead, also a step to the left and to the right: the door stands square to it.
	var distances: Array[float] = []
	for offset: float in [-1.0, 0.0, 1.0]:
		var from := door.origin + side * offset + Vector3.UP * 1.2
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + to_wall * 8.0, PhysicsLayers.WORLD))
		assert_false(hit.is_empty(), "A wall ahead of the door, %.0f m aside" % offset)
		if not hit.is_empty():
			distances.append(from.distance_to(hit["position"]))
			assert_almost_eq(distances[-1], wall, 0.3, "%.0f m aside" % offset)
			assert_gt(to_wall.dot(-(hit["normal"] as Vector3)), 0.97, "The door looks straight at the facade")
	if distances.size() == 3:
		assert_almost_eq(distances[0], distances[2], 0.1)
	# Behind the door spot the street side is open, and the spot itself is free ground.
	var back := door.origin + Vector3.UP * 1.2
	assert_true(space.intersect_ray(PhysicsRayQueryParameters3D.create(back, back - to_wall * 6.0, PhysicsLayers.WORLD)).is_empty())
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			door.origin + Vector3.UP * 2.0, door.origin + Vector3.DOWN * 2.0, PhysicsLayers.WORLD))
	assert_false(ground.is_empty())
	if not ground.is_empty():
		assert_almost_eq(float(ground["position"].y), 0.0, 0.15, "On the ground, not on a roof")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, door.origin + Vector3.UP * 1.15)
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
	assert_true(space.intersect_shape(query, 1).is_empty(), "The door spot is free")
	# The same for the place where Willem puts the rebuilt bike down.
	var place := BikeUpgrade.get_bike_place()
	var box := BoxShape3D.new()
	box.size = BikeOwner.PARKED_SIZE
	query.shape = box
	query.transform = place.translated(Vector3.UP * (BikeOwner.PARKED_SIZE.y * 0.5 + 0.3))
	assert_true(space.intersect_shape(query, 1).is_empty(), "The place of the rebuilt bike is free")
	ground = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			place.origin + Vector3.UP * 2.0, place.origin + Vector3.DOWN * 2.0, PhysicsLayers.WORLD))
	assert_false(ground.is_empty())
	if not ground.is_empty():
		assert_almost_eq(float(ground["position"].y), 0.0, 0.15)
