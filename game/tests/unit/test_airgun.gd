extends GutTest
## The air rifle, its targets and the rats missions, on a flat floor without the world.

const CANS: Dictionary = {"kind": "can", "at": [0.0, 0.0], "points": [[-1.0, -8.0], [1.0, -8.0]]}
const RATS: Dictionary = {"kind": "rat", "at": [0.0, 0.0], "points": [[-5.0, -9.0], [5.0, -9.0], [0.0, -14.0]]}


class FakeMissions:
	extends Missions
	var spawn: Dictionary = {}
	var talks: bool = false


	func get_spawn() -> Dictionary:
		return spawn


	func is_talking() -> bool:
		return talks


var _root: Node3D = null
var _player: Player = null
var _camera: FollowCamera = null
var _missions: FakeMissions = null
var _gun: AirGun = null


func before_each() -> void:
	GameState.reset()
	_root = add_child_autofree(Node3D.new())
	_add_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120), PhysicsLayers.WORLD)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera
	_root.add_child(_player)
	_camera.follow_player(_player)
	# Stays outside the tree, the real one wants a HUD, homes and people.
	_missions = autofree(FakeMissions.new())
	_gun = load("res://airgun/airgun.tscn").instantiate()
	_gun.player = _player
	_gun.missions = _missions
	_gun.needs_mouse = false
	_root.add_child(_gun)
	watch_signals(EventBus)
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release("aim")
	GameState.reset()


func _add_box(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.add_child(shape)
	body.position = at
	_root.add_child(body)
	return body


func _press(action: String) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		Input.parse_input_event(event)
		await wait_physics_frames(2)


func _aim_at(at: Vector3) -> void:
	Input.action_press("aim")
	for i in 25:
		var view: Transform3D = (_camera.get_node("%Camera") as Camera3D).get_camera_transform()
		var way := (at - view.origin).normalized()
		_camera.yaw = atan2(-way.x, -way.z)
		_camera.pitch = asin(way.y)
		await wait_process_frames(2)
	await wait_physics_frames(2)


func _get_targets() -> Array[AirgunTarget]:
	return (_gun.get_node("%Targets") as AirgunTargets).get_targets()


func _get_crosshair() -> AirgunCrosshair:
	return _gun.get_node("%Crosshair")


func _count_hits() -> int:
	var hits := 0
	for i: int in get_signal_emit_count(EventBus, "game_event"):
		hits += int(get_signal_parameters(EventBus, "game_event", i)[0] == &"rat_shot")
	return hits


# The rifle

func test_only_the_owner_has_it_in_the_hands() -> void:
	await _press("switch_weapon")
	assert_false(_gun.is_active())
	GameState.add_item(&"air_rifle")
	assert_true(_gun.is_active(), "A new rifle is in the hands at once")
	await _press("switch_weapon")
	assert_false(_gun.is_active())
	await _press("switch_weapon")
	assert_true(_gun.is_active())
	GameState.take_item(&"air_rifle")
	assert_false(_gun.is_active())


func test_aiming_changes_the_camera_and_the_speed_and_gives_them_back() -> void:
	GameState.add_item(&"air_rifle")
	var data := _player.data
	var walk_speed := data.walk_speed
	await _aim_at(Vector3(6, 1.5, -6))
	assert_true(_gun.is_aiming())
	assert_lt(_player.data.walk_speed, walk_speed)
	assert_almost_eq(_camera.spring_length, _gun.settings.camera_distance, 0.1)
	var visual := _player.get_node("%Visual") as Node3D
	assert_almost_eq(angle_difference(visual.rotation.y, _camera.yaw), 0.0, 0.05)
	assert_true(_get_crosshair().visible)
	Input.action_release("aim")
	await wait_physics_frames(60)
	assert_false(_gun.is_aiming())
	assert_eq(_player.data, data)
	assert_eq(data.walk_speed, walk_speed, "The shared values are not changed")
	assert_almost_eq(_camera.spring_length, _camera.foot_distance, 0.1)
	assert_eq((_camera.get_node("%Camera") as Camera3D).h_offset, 0.0)


func test_no_aiming_indoors_or_while_talking() -> void:
	GameState.add_item(&"air_rifle")
	Input.action_press("aim")
	_missions.talks = true
	await wait_physics_frames(3)
	assert_false(_gun.is_aiming())
	assert_true(_gun.is_active(), "The fists stay down during a conversation too")
	_missions.talks = false
	await wait_physics_frames(3)
	assert_true(_gun.is_aiming())
	_player.global_position.y = 300.0
	await wait_physics_frames(3)
	assert_false(_gun.is_aiming() or _gun.is_active())


func test_both_hands_are_on_the_rifle() -> void:
	GameState.add_item(&"air_rifle")
	for aims: bool in [false, true]:
		if aims:
			await _aim_at(Vector3(0, 1.0, -10))
		await wait_physics_frames(30)
		var rifle := _gun.get_node("%Rifle") as Node3D
		for side: String in ["Right", "Left"]:
			var arm := "Hips/Spine/Arm%s/Forearm%s" % [side, side]
			var forearm := _player.get_node("%Visual").get_child(0).get_node(arm) as Node3D
			var palm := forearm.global_transform * Vector3(0, -AirGunPose.PALM_REACH, 0)
			var wanted := rifle.global_transform * (AirgunBuilder.RIGHT_HAND if side == "Right" else AirgunBuilder.LEFT_HAND)
			assert_lt(palm.distance_to(wanted), 0.06, "%s hand, aiming %s" % [side, aims])


# Shooting

func test_cans_fall_one_shot_at_a_time_and_come_back() -> void:
	GameState.add_item(&"air_rifle")
	_missions.spawn = CANS
	await wait_physics_frames(3)
	assert_eq(_get_targets().size(), 2)
	await _aim_at(_get_targets()[0].get_center())
	assert_true(_get_crosshair().is_on_target)
	await _press("attack")
	assert_false(_get_targets()[0].is_up())
	assert_signal_emitted_with_parameters(EventBus, "game_event", [&"rat_shot", {"target": "can"}])
	await _aim_at(_get_targets()[1].get_center())
	await _press("attack")
	assert_eq(_count_hits(), 2)
	await wait_seconds(_gun.settings.can_return_seconds + 0.3)
	assert_true(_get_targets().all(func(target: AirgunTarget) -> bool: return target.is_up()), "The cans are back")


func test_reloading_takes_time() -> void:
	GameState.add_item(&"air_rifle")
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	(_get_targets()[0] as TinCan).put_back()
	await _press("attack")
	assert_eq(_count_hits(), 1)
	await wait_seconds(_gun.settings.reload_seconds)
	await _press("attack")
	assert_eq(_count_hits(), 2)


func test_a_wall_stops_the_pellet() -> void:
	GameState.add_item(&"air_rifle")
	_missions.spawn = CANS
	await wait_physics_frames(3)
	_add_box(Vector3(0, 1, -5), Vector3(8, 4, 0.2), PhysicsLayers.WORLD)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_eq(_count_hits(), 0)
	assert_false(_get_crosshair().is_blocked)


## Before, behind and beside the target, for everybody who must not be hit.
func test_nobody_can_be_hit() -> void:
	GameState.add_item(&"air_rifle")
	_missions.spawn = CANS
	await wait_physics_frames(3)
	var can := _get_targets()[0]
	for layer: int in [PhysicsLayers.CHARACTERS, PhysicsLayers.VEHICLES]:
		for at: Vector3 in [Vector3(-0.5, 1, -4), Vector3(-1.4, 1, -11), Vector3(-1.1, 1, -4)]:
			var body := _add_box(at, Vector3(0.6, 2, 0.6), layer)
			await _aim_at(can.get_center())
			await _press("attack")
			assert_true(_get_crosshair().is_blocked, "layer %d at %s" % [layer, at])
			assert_true(can.is_up())
			body.free()
	assert_eq(_count_hits(), 0)
	assert_signal_emit_count(EventBus, "message_requested", 2, "How it works, and one warning")
	await _aim_at(can.get_center())
	await _press("attack")
	assert_eq(_count_hits(), 1, "Free again")


func test_farm_animals_block_the_shot() -> void:
	GameState.add_item(&"air_rifle")
	var herd := Herd.new()
	_root.add_child(herd)
	var cow := _add_box(Vector3(0, 1, -10), Vector3(2, 2, 2), PhysicsLayers.PROPS)
	cow.reparent(herd)
	await _aim_at(Vector3(0, 1, -10))
	assert_true(_get_crosshair().is_blocked)


# Targets

func test_rats_run_hide_and_come_back_after_a_hit() -> void:
	GameState.add_item(&"air_rifle")
	_missions.spawn = RATS
	await wait_physics_frames(3)
	assert_eq(_get_targets().size(), _gun.settings.rats_at_once)
	var rat := _get_targets()[0] as Rat
	assert_false(rat.is_up(), "It starts in the straw")
	await wait_until(func() -> bool: return rat.get_state() == Rat.State.SNIFF, 15.0)
	assert_true(rat.is_up())
	assert_almost_eq(rat.global_position.y, 0.0, 0.05)
	rat.hit(Vector3.FORWARD)
	assert_false(rat.is_up())
	await wait_seconds(Rat.FLIP_SECONDS + _gun.settings.rat_return_seconds + 0.5)
	assert_false(is_instance_valid(rat))
	assert_eq(_get_targets().size(), _gun.settings.rats_at_once)


func test_a_scared_rat_runs_away() -> void:
	_missions.spawn = RATS
	await wait_physics_frames(3)
	var rat := _get_targets()[0] as Rat
	await wait_until(func() -> bool: return rat.is_up(), 10.0)
	_player.global_position = rat.global_position + Vector3(0, 0.1, 2.0)
	var before := rat.global_position.distance_to(_player.global_position)
	await wait_physics_frames(40)
	assert_gt(rat.global_position.distance_to(_player.global_position), before)


func test_targets_leave_with_the_step_and_when_the_player_is_far_away() -> void:
	_missions.spawn = RATS
	await wait_physics_frames(3)
	_missions.spawn = CANS
	await wait_physics_frames(4)
	assert_true(_get_targets().size() == 2 and _get_targets()[0] is TinCan)
	_player.global_position = Vector3(0, 0.1, 200)
	await wait_physics_frames(4)
	assert_eq(_gun.get_node("%Targets").get_child_count(), 0)
	_player.global_position = Vector3(0, 0.1, 0)
	await wait_physics_frames(4)
	assert_eq(_get_targets().size(), 2)
	_missions.spawn = {}
	await wait_physics_frames(4)
	assert_eq(_gun.get_node("%Targets").get_child_count(), 0)


func test_targets_put_the_rifle_in_the_hands() -> void:
	GameState.items[&"air_rifle"] = 1.0
	assert_false(_gun.is_active(), "After loading a save it is put away")
	_missions.spawn = CANS
	await wait_physics_frames(4)
	assert_true(_gun.is_active())


# Data

func test_rats_missions() -> void:
	var book := MissionBook.load_all()
	assert_eq(book.chains["rats"].size(), 2)
	for mission: Dictionary in book.chains["rats"]:
		for version: Dictionary in [mission, mission.get("own", mission)]:
			for step: Dictionary in version["steps"]:
				if step.has("spawn"):
					var spots: int = step["spawn"]["points"].size()
					assert_true(spots >= int(step["count"]) or step["spawn"]["kind"] == "rat", str(mission["id"]))
	assert_eq(int(book.by_id[&"rats_01"]["reward"]["items"]["air_rifle"]), 1, "The rifle stays with the player")


func test_meshes_and_sounds_are_small() -> void:
	for mesh_name: String in ["air_rifle", "rat_body", "rat_head", "rat_tail", "rat_leg", "can", "crate", "straw"]:
		var mesh: ArrayMesh = load("res://airgun/meshes/%s.res" % mesh_name)
		assert_lt(mesh.surface_get_array_index_len(0) / 3.0, 2500.0, mesh_name)
	for sound: String in ["pop", "clink", "poof"]:
		var stream: AudioStreamWAV = load("res://airgun/sounds/%s.res" % sound)
		assert_between(stream.get_length(), 0.1, 0.5, sound)
		assert_lt(absi(stream.data.decode_s16(stream.data.size() - 2)), 300, "%s ends without a tick" % sound)
