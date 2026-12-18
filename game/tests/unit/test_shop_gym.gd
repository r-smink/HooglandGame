extends GutTest
## The two gyms: the data, closed rooms, and a walk with the real player to every machine.

const GYMS: Array[StringName] = [&"gym_altis", &"gym_hamseweg"]
const SIGNS: Dictionary[StringName, String] = {&"gym_altis": "Altis", &"gym_hamseweg": "Gym"}
## Rooms in meters from the entrance door: x0, z0, x1, z1, floor and ceiling.
const ROOMS: Dictionary[StringName, Array] = {
	&"gym_altis": [[-10.0, -16.0, 10.0, 0.0, 0.0, 4.5]],
	&"gym_hamseweg": [[-6.0, -18.0, 5.0, -6.4, 3.0, 5.75], [-1.3, -6.4, 1.3, 0.0, 0.0, 5.75]],
}
## The player may never get outside this: x0, z0, x1, z1.
const BOUNDS: Dictionary[StringName, Array] = {
	&"gym_altis": [-10.0, -16.0, 10.0, 0.0], &"gym_hamseweg": [-6.0, -18.0, 5.0, 0.0]}
## Places to look around from, and the open middle from where every machine is walked to.
const VIEWS: Dictionary[StringName, Array] = {
	&"gym_altis": [Vector3(0, 0, -2.0), Vector3(0, 0, -8.5), Vector3(-8.0, 0, -9.0), Vector3(8.6, 0, -9.5), Vector3(2.2, 0, -14.8)],
	&"gym_hamseweg": [Vector3(0, 0, -1.0), Vector3(0, 3, -7.6), Vector3(0.5, 3, -10.5), Vector3(-5.0, 3, -16.0), Vector3(4.2, 3, -13.3)],
}
const HUBS: Dictionary[StringName, Vector3] = {&"gym_altis": Vector3(0, 0, -6.0), &"gym_hamseweg": Vector3(0.5, 3, -10.5)}
## From the entrance to the middle.
const WAYS_IN: Dictionary[StringName, Array] = {&"gym_altis": [], &"gym_hamseweg": [Vector3(0, 3, -7.6)]}
## Extra points between the middle and a machine, by its number in the file.
const VIA: Dictionary[StringName, Dictionary] = {
	&"gym_altis": {4: [Vector3(2.6, 0, -13.6)], 5: [Vector3(2.6, 0, -13.6)]},
	&"gym_hamseweg": {2: [Vector3(-5.2, 3, -9.0)]},
}
## Where the player stands to use a machine, along its own Z axis.
const APPROACH: Dictionary[StringName, float] = {&"treadmill": 1.25, &"bike": 1.1, &"bench": -1.3, &"bag": 0.0}

var _root: Node3D
var _player: Player
var _camera: FollowCamera
var _homes: HomeManager
var _gym: Gym
var _home: StringName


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
	_gym = load("res://gym/gym.tscn").instantiate()
	_gym.player = _player
	_root.add_child(_gym)


func after_each() -> void:
	Input.action_release("move_forward")
	GameState.extra.erase(Gym.KEY)
	GameState.extra.erase(Skills.KEY)


func _enter(home: StringName) -> void:
	_home = home
	_player.teleport(_homes.get_entrance(home), 0.0)
	await _homes.enter(home)
	await wait_physics_frames(10)


func _to_world(local: Vector3) -> Vector3:
	return _homes._get_interior_transform(_home) * local


func _to_local(world: Vector3) -> Vector3:
	return _homes._get_interior_transform(_home).affine_inverse() * world


func _get_approach(machine: Dictionary) -> Vector3:
	var at: Array = machine["at"]
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))
	return place * Vector3(0, 0, APPROACH[StringName(str(machine["kind"]))])


## Walks straight to each point, in meters from the entrance door. Returns false when the player gets stuck.
func _walk(points: Array) -> bool:
	for point: Vector3 in points:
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


func test_the_gym_files_follow_the_contract() -> void:
	var homes := HomeManager.load_homes()
	var machines := Gym.load_machines()
	assert_eq(machines.keys(), GYMS as Array)
	for gym in GYMS:
		var home: Dictionary = homes[gym]
		assert_eq(home["sign"], SIGNS[gym])
		assert_eq(home["door"], "door_" + gym)
		assert_true(WorldPoints.has_point(home["door"]), gym)
		assert_true(ResourceLoader.exists(home["plan"]), gym)
		assert_true(home["spots"].has("entrance"), gym)
		# Not a shop: nothing to buy and nobody behind a till.
		assert_false(home.get("shop", false), gym)
		assert_false(home.has("goods"), gym)
		assert_false(home["spots"].has("cashier"), gym)
		assert_false(home.has("save_point"), gym)
		var kinds: Array[StringName] = []
		for machine: Dictionary in machines[gym]:
			var kind := StringName(str(machine["kind"]))
			assert_has(GymGame.KINDS, kind)
			assert_eq((machine["at"] as Array).size(), 4)
			if not kinds.has(kind):
				kinds.append(kind)
		assert_eq(kinds.size(), GymGame.KINDS.size(), "%s has every kind of machine" % gym)
	assert_gt(machines[GYMS[0]].size(), machines[GYMS[1]].size(), "Altis is the big one")
	assert_ne(homes[GYMS[0]]["color"], homes[GYMS[1]]["color"])


func test_the_doors_stand_free_against_a_facade() -> void:
	var homes := HomeManager.load_homes()
	for gym in GYMS:
		var door := HomeManager.get_door(homes[gym])
		assert_eq(door.origin.y, 0.0, gym)
		assert_between(float(homes[gym]["wall"]), 0.8, 2.0, gym)
	assert_gt(HomeManager.get_door(homes[GYMS[0]]).origin.distance_to(HomeManager.get_door(homes[GYMS[1]]).origin), 500.0)


func test_the_plans_are_small_and_show_their_names() -> void:
	var texts: Dictionary[StringName, String] = {}
	for gym in GYMS:
		var start := Time.get_ticks_msec()
		var plan := HomeManager.create_plan(gym)
		gut.p("%s: %d triangles, %d colliders, %d lamps, %d texts, %d ms" % [gym, plan.get_triangle_count(),
				plan.get_collider_count(), plan._lights.size(), plan._labels.size(), Time.get_ticks_msec() - start])
		assert_gt(plan.get_collider_count(), 20, gym)
		assert_lt(plan.get_triangle_count(), 60000, gym)
		assert_lt(plan._lights.size(), 12, gym)
		texts[gym] = ""
		for data in plan._labels:
			texts[gym] += str(data["text"]) + "\n"
		assert_string_contains(texts[gym], SIGNS[gym])
	assert_string_contains(texts[&"gym_hamseweg"], "Bouwmarkt")
	assert_string_contains(texts[&"gym_hamseweg"], "Gym boven")


func test_every_spot_and_machine_is_free_and_on_the_floor() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	for gym in GYMS:
		await _enter(gym)
		assert_eq(_homes.get_current_home(), gym)
		var space := _root.get_world_3d().direct_space_state
		var places: Dictionary[String, Vector3] = {}
		var spots: Dictionary = HomeManager.load_homes()[gym]["spots"]
		for spot: String in spots:
			places[spot] = WorldPoints.resolve("home_%s_%s" % [gym, spot]).origin
			var at: Array = spots[spot]
			assert_almost_eq(places[spot], _to_world(Vector3(at[0], at[1], at[2])), Vector3.ONE * 0.01, spot)
		var machines: Array = Gym.load_machines()[gym]
		for i in machines.size():
			places["machine %d" % i] = _to_world(_get_approach(machines[i]))
		for place: String in places:
			var at := places[place]
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, PhysicsLayers.WORLD))
			assert_false(hit.is_empty(), "%s: floor below %s" % [gym, place])
			if not hit.is_empty():
				assert_almost_eq(float(hit["position"].y), at.y, 0.02, place)
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
			query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS
			assert_true(space.intersect_shape(query, 1).is_empty(), "%s: %s is free" % [gym, place])
		await _homes.leave()


func test_the_rooms_are_closed() -> void:
	for gym in GYMS:
		await _enter(gym)
		var space := _root.get_world_3d().direct_space_state
		var holes := 0
		var rays := 0
		# Floor and ceiling, every half meter.
		for room: Array in ROOMS[gym]:
			var x := float(room[0]) + 0.4
			while x < float(room[2]) - 0.3:
				var z := float(room[1]) + 0.4
				while z < float(room[3]) - 0.3:
					for way: Vector3 in [Vector3.DOWN, Vector3.UP]:
						var from := Vector3(x, float(room[5]) - 0.6, z)
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
								_to_world(from), _to_world(from + way * 9.0), PhysicsLayers.WORLD))
						rays += 1
						var y := 1000.0 if hit.is_empty() else _to_local(hit["position"]).y
						if y < float(room[4]) - 0.01 or y > float(room[5]) + 0.01:
							holes += 1
							gut.p("%s: hole %s from %s" % [gym, way, from])
					z += 0.5
				x += 0.5
		# Walls, from a few places and heights, all around.
		var bounds: Array = BOUNDS[gym]
		for view: Vector3 in VIEWS[gym]:
			for height: float in [0.2, 1.4, 2.5]:
				for step in 72:
					var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
					var from := view + Vector3.UP * height
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							_to_world(from), _to_world(from + way * 40.0), PhysicsLayers.WORLD))
					rays += 1
					var is_inside := false
					if not hit.is_empty():
						var at := _to_local(hit["position"])
						is_inside = at.x > float(bounds[0]) - 0.1 and at.x < float(bounds[2]) + 0.1 \
								and at.z > float(bounds[1]) - 0.1 and at.z < float(bounds[3]) + 0.1
					if not is_inside:
						holes += 1
						gut.p("%s: hole %s from %s" % [gym, way, from])
		gut.p("%s: %d rays" % [gym, rays])
		assert_eq(holes, 0, gym)
		await _homes.leave()


func test_walk_to_every_machine_and_train_there() -> void:
	for gym in GYMS:
		await _enter(gym)
		var hub := HUBS[gym]
		var way_in: Array = WAYS_IN[gym].duplicate()
		way_in.append(hub)
		assert_true(await _walk(way_in), "%s: from the door to the middle" % gym)
		var machines: Array = Gym.load_machines()[gym]
		var offset := 0
		for i in _gym.get_machine_count():
			if _gym.get_machine(i)["gym"] == gym:
				offset = i
				break
		for i in machines.size():
			var via: Array = (VIA[gym].get(i, []) as Array).duplicate()
			var path := via.duplicate()
			path.append(_get_approach(machines[i]))
			assert_true(await _walk(path), "%s: to machine %d, %s" % [gym, i, machines[i]["kind"]])
			await wait_physics_frames(5)
			var zone: Interactable = _gym.get_machine(offset + i)["zone"]
			assert_eq(_player._current_interactable, zone, "%s: machine %d is in reach" % [gym, i])
			assert_eq(zone.prompt_key, "PROMPT_TRAIN")
			assert_eq(tr(zone.prompt_key), "E - Trainen")
			zone.interact(_player)
			assert_true(_gym.is_training(), "%s: machine %d starts" % [gym, i])
			assert_eq(String(_gym.get_game().kind), str(machines[i]["kind"]))
			await wait_physics_frames(20)
			_gym.stop()
			assert_false(_gym.is_training())
			await wait_physics_frames(5)
			assert_true(_player.is_on_floor(), "%s: back on the floor after machine %d" % [gym, i])
			via.reverse()
			via.append(hub)
			assert_true(await _walk(via), "%s: back from machine %d" % [gym, i])
		assert_eq(Skills.get_xp(Skills.FITNESS), 0.0)
		assert_true(_homes.is_inside())
		await _homes.leave()


func test_the_gym_at_the_hamseweg_starts_with_a_stair_up() -> void:
	await _enter(&"gym_hamseweg")
	assert_almost_eq(_to_local(_player.global_position).y, 0.0, 0.1)
	assert_true(await _walk([Vector3(0, 3, -7.6)]))
	assert_almost_eq(_player.global_position.y, HomeManager.HEIGHT + 3.0, 0.1)
	assert_true(_homes.is_inside())
	# And down again, out of the door.
	assert_true(await _walk([Vector3(0, 0, -1.0)]))
	await _homes.leave()
	assert_false(_homes.is_inside())
	var door := _homes.get_entrance(&"gym_hamseweg")
	assert_lt(Vector2(_player.global_position.x - door.x, _player.global_position.z - door.z).length(), 0.5)
	assert_lt(_player.global_position.y, 5.0)
