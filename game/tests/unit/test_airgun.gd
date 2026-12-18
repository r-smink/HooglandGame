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
	_gun.get_crate().close()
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


## The rifle after the rats mission, with a few pellets.
func _own_rifle(pellets: float = 20.0) -> void:
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	GameState.add_item(AirGun.PELLETS, pellets)
	GameState.add_item(AirGun.ITEM)


func _count_messages(key: String) -> int:
	var found := 0
	for i: int in get_signal_emit_count(EventBus, "message_requested"):
		found += int(str(get_signal_parameters(EventBus, "message_requested", i)[0]) == tr(key))
	return found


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


func _set_level(level: int) -> void:
	GameState.extra.erase(Skills.KEY)
	Skills.add_xp(Skills.SHOOTING, Skills.get_xp_for(Skills.SHOOTING, level))


func _get_lens() -> Camera3D:
	return _camera.get_node("%Camera")


## The widest drift of the crosshair in pixels while aiming for some time.
func _measure_sway() -> float:
	var widest := 0.0
	for i in 150:
		await wait_physics_frames(1)
		widest = maxf(widest, _get_crosshair().drift.length())
	return widest


func _count_hits() -> int:
	var hits := 0
	for i: int in get_signal_emit_count(EventBus, "game_event"):
		hits += int(get_signal_parameters(EventBus, "game_event", i)[0] == &"rat_shot")
	return hits


# The rifle

func test_only_the_owner_has_it_in_the_hands() -> void:
	await _press("switch_weapon")
	assert_false(_gun.is_active())
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	GameState.add_item(&"air_rifle")
	assert_true(_gun.is_active(), "A new rifle is in the hands at once")
	await _press("switch_weapon")
	assert_false(_gun.is_active())
	await _press("switch_weapon")
	assert_true(_gun.is_active())
	GameState.take_item(&"air_rifle")
	assert_false(_gun.is_active())


func test_aiming_changes_the_camera_and_the_speed_and_gives_them_back() -> void:
	_own_rifle()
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
	_own_rifle()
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
	_own_rifle()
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
	_own_rifle()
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
	_own_rifle()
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
	_own_rifle()
	_missions.spawn = CANS
	await wait_physics_frames(3)
	_add_box(Vector3(0, 1, -5), Vector3(8, 4, 0.2), PhysicsLayers.WORLD)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_eq(_count_hits(), 0)
	assert_false(_get_crosshair().is_blocked)


## Before, behind and beside the target, for everybody who must not be hit.
func test_nobody_can_be_hit() -> void:
	_own_rifle()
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
	_own_rifle()
	var herd := Herd.new()
	_root.add_child(herd)
	var cow := _add_box(Vector3(0, 1, -10), Vector3(2, 2, 2), PhysicsLayers.PROPS)
	cow.reparent(herd)
	await _aim_at(Vector3(0, 1, -10))
	assert_true(_get_crosshair().is_blocked)


# Owning it and pellets

func test_before_the_rats_mission_the_rifle_is_only_lent() -> void:
	GameState.add_item(&"air_rifle")
	await _press("switch_weapon")
	assert_false(_gun.has_rifle() or _gun.is_active(), "Nobody has it without the mission")
	_missions.run = MissionRun.new({"id": "rats_01", "steps": []})
	await _press("switch_weapon")
	assert_true(_gun.is_active(), "Lent during the mission")
	_missions.run = null
	assert_false(_gun.is_active())
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	assert_true(_gun.is_active(), "The own rifle after the mission")


func test_every_shot_takes_a_pellet_and_an_empty_rifle_clicks() -> void:
	_own_rifle(2.0)
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	assert_true(_gun.get_node("%PelletsAim").visible)
	assert_eq(_gun.get_node("%PelletsAim").text, "2")
	await _press("attack")
	assert_eq(_gun.get_pellets(), 1)
	assert_eq(_count_hits(), 1)
	# Away from the targets nobody hands out pellets.
	_missions.spawn = {}
	await wait_seconds(_gun.settings.reload_seconds)
	await _press("attack")
	assert_eq(_gun.get_pellets(), 0)
	await wait_seconds(_gun.settings.reload_seconds)
	await _press("attack")
	assert_eq(_gun.get_pellets(), 0)
	assert_eq(_count_messages("AIRGUN_NO_PELLETS"), 1, "The message says where to buy them")
	assert_true(_gun.is_aiming(), "An empty rifle can still be aimed")
	Input.action_release("aim")
	await wait_physics_frames(3)
	assert_true(_gun.get_node("%Pellets").visible)
	assert_eq(_gun.get_node("%Pellets").text, tr("AIRGUN_PELLETS") % 0)


func test_a_step_with_targets_never_runs_out_of_pellets() -> void:
	_own_rifle(0.0)
	_missions.spawn = RATS
	await wait_physics_frames(4)
	assert_eq(_gun.get_pellets(), _gun.settings.spare_pellets)
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("AIRGUN_SPARE_PELLETS") % _gun.settings.spare_pellets])


func test_a_rifle_in_the_safe_is_pointed_out() -> void:
	_missions.spawn = CANS
	await wait_physics_frames(4)
	assert_eq(_count_messages("AIRGUN_NOT_WITH_YOU"), 1)
	assert_eq(_gun.get_pellets(), 0, "No pellets without a rifle")


func test_the_crate_opens_after_the_rats_mission_and_sells_pellets() -> void:
	EventBus.game_event.emit(&"pellets_requested", {})
	assert_false(_gun.get_crate().visible, "Not before the mission")
	assert_eq(_count_messages("PELLETS_NOT_YET"), 1)
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	var euros := GameState.get_euros()
	EventBus.game_event.emit(&"pellets_requested", {})
	assert_true(_gun.get_crate().visible)
	assert_true(get_tree().paused, "The game waits while the crate is open")
	assert_eq(_gun.get_pellets(), 0, "Opening it buys nothing")
	_gun.get_crate().get_pellets_button().pressed.emit()
	assert_eq(_gun.get_pellets(), _gun.settings.tin_size)
	assert_almost_eq(GameState.get_euros(), euros - _gun.settings.tin_price, 0.001)
	assert_eq(_gun.get_crate().get_status(), tr("PELLETS_BOUGHT") % [50, DutchFormat.euros(12.0), 50], "The crate says what happened")
	var sales: Array[Dictionary] = []
	for i: int in get_signal_emit_count(EventBus, "game_event"):
		if get_signal_parameters(EventBus, "game_event", i)[0] == &"bought":
			sales.append(get_signal_parameters(EventBus, "game_event", i)[1])
	assert_eq(sales, [{"item": AirGun.PELLETS, "count": _gun.settings.tin_size, "euros": _gun.settings.tin_price}] as Array[Dictionary])
	GameState.pay(GameState.get_euros() - 1.0)
	assert_false(_gun.buy_pellets(), "Too expensive")
	assert_eq(_gun.get_pellets(), _gun.settings.tin_size)
	GameState.earn(20.0)
	GameState.hero = AirGun.SELLER
	assert_true(_gun.buy_pellets())
	assert_almost_eq(GameState.get_euros(), 21.0 - _gun.settings.tin_price_at_home, 0.001, "The own stock is cheaper")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await wait_process_frames(2)
	assert_false(_gun.get_crate().visible or get_tree().paused, "Closed with the cancel button")


# Levels

func test_level_1_shoots_as_before_and_a_higher_level_is_steadier_and_faster() -> void:
	var data := _gun.settings
	assert_eq(data.get_reload_seconds(1), data.reload_seconds)
	assert_eq(data.get_sway_degrees(1), data.sway_degrees)
	for level in range(2, Skills.get_max_level() + 1):
		assert_lt(data.get_reload_seconds(level), data.get_reload_seconds(level - 1), "reload at %d" % level)
		assert_lt(data.get_sway_degrees(level), data.get_sway_degrees(level - 1), "sway at %d" % level)
	assert_gt(data.get_reload_seconds(Skills.get_max_level()), data.reload_seconds * 0.5, "Only a bit faster")
	assert_gt(data.get_sway_degrees(Skills.get_max_level()), 0.0)
	assert_lt(data.get_sway_degrees(1, true), data.get_sway_degrees(1), "Less sway through the scope")
	# A can at the far end of the range stays inside the drift of a beginner.
	assert_lt(tan(deg_to_rad(data.sway_degrees)) * 12.0, data.can_radius)


func test_rats_and_far_shots_give_more_experience() -> void:
	var data := _gun.settings
	assert_gt(data.get_hit_xp("rat", 5.0), data.get_hit_xp("can", 5.0))
	assert_eq(data.get_hit_xp("can", 2.0), data.xp_can)
	assert_gt(data.get_hit_xp("can", 20.0), data.get_hit_xp("can", 10.0))
	assert_almost_eq(data.get_hit_xp("rat", data.shot_range), data.xp_rat * (1.0 + data.xp_far_bonus), 0.001)
	assert_eq(data.get_hit_xp("rat", 500.0), data.get_hit_xp("rat", data.shot_range))


func test_a_hit_gives_experience_and_a_miss_nothing() -> void:
	_own_rifle()
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center() + Vector3(0, 1.5, 0))
	await _press("attack")
	assert_eq(_count_hits(), 0)
	assert_eq(_gun.get_pellets(), 19, "The pellet is gone")
	assert_eq(Skills.get_xp(Skills.SHOOTING), 0.0, "A miss teaches nothing")
	await wait_seconds(_gun.settings.reload_seconds)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_eq(_count_hits(), 1)
	assert_between(Skills.get_xp(Skills.SHOOTING), _gun.settings.xp_can, _gun.settings.xp_can * 1.2)


func test_enough_hits_raise_the_level() -> void:
	_own_rifle()
	_missions.spawn = CANS
	Skills.add_xp(Skills.SHOOTING, Skills.get_xp_for(Skills.SHOOTING, 2) - 1.0)
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_eq(_gun.get_level(), 2)
	assert_signal_emitted_with_parameters(EventBus, "skill_changed", [Skills.SHOOTING, 2])


func test_a_good_shot_reloads_faster() -> void:
	_own_rifle()
	_set_level(Skills.get_max_level())
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	(_get_targets()[0] as TinCan).put_back()
	var fast := _gun.settings.get_reload_seconds(_gun.get_level())
	# Pressing takes four steps itself.
	await wait_seconds(fast - 2.0 / 60.0)
	await _press("attack")
	assert_eq(_count_hits(), 2, "Loaded again after %.2f s instead of %.2f s" % [fast, _gun.settings.reload_seconds])


func test_the_crosshair_drifts_less_for_a_good_shot() -> void:
	_own_rifle()
	await _aim_at(Vector3(0, 1.5, -10))
	var beginner := await _measure_sway()
	var lens := _get_lens()
	var limit := tan(deg_to_rad(_gun.settings.sway_degrees * 1.2)) / tan(deg_to_rad(lens.fov) * 0.5) * _get_crosshair().size.y * 0.5
	assert_between(beginner, limit * 0.5, limit, "It moves, but stays near the middle")
	_set_level(Skills.get_max_level())
	var expert := await _measure_sway()
	assert_lt(expert, beginner * 0.5)
	assert_gt(expert, 0.0)


func test_the_pellet_goes_where_the_crosshair_is() -> void:
	_own_rifle()
	_add_box(Vector3(0, 2, -10), Vector3(20, 6, 0.2), PhysicsLayers.WORLD)
	await _aim_at(Vector3(0, 1.5, -10))
	var lens := _get_lens()
	for i in 20:
		await wait_physics_frames(7)
		var on_screen := lens.unproject_position(_gun.get_aim_point())
		var crosshair := _get_crosshair()
		# The crosshair is drawn on a canvas that may be scaled to the window.
		var scale := crosshair.get_viewport_rect().size.y / crosshair.size.y
		var drawn := (crosshair.size * 0.5 + crosshair.drift) * scale
		assert_lt(on_screen.distance_to(drawn), 6.0, "step %d" % i)


# The scope

func test_the_scope_is_sold_once_from_the_level_in_the_data() -> void:
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	GameState.earn(500.0)
	var needed := Skills.get_unlock_level(Skills.SHOOTING, AirGun.SCOPE)
	assert_eq(needed, 5)
	_set_level(needed - 1)
	assert_true(_gun.open_crate())
	var button := _gun.get_crate().get_scope_button()
	assert_true(button.disabled, "Greyed out below the level")
	assert_string_contains(button.text, tr("SCOPE_LOCKED") % needed)
	assert_eq(tr("SCOPE_LOCKED") % needed, "Vanaf schieten niveau 5")
	assert_false(_gun.buy_scope())
	assert_false(_gun.has_scope())
	_gun.get_crate().close()
	_set_level(needed)
	_gun.open_crate()
	assert_false(button.disabled)
	assert_string_contains(button.text, DutchFormat.euros(_gun.settings.scope_price))
	var euros := GameState.get_euros()
	button.pressed.emit()
	assert_true(_gun.has_scope())
	assert_almost_eq(GameState.get_euros(), euros - _gun.settings.scope_price, 0.001)
	assert_signal_emitted_with_parameters(EventBus, "game_event", [&"bought", {"item": AirGun.SCOPE, "count": 1, "euros": _gun.settings.scope_price}])
	assert_true(button.disabled, "Sold once")
	assert_eq(button.text, tr("CRATE_SCOPE_SOLD"))
	assert_false(_gun.buy_scope())
	assert_eq(GameState.count_item(AirGun.SCOPE), 1.0)
	# Also not when it lies in a safe.
	Safe.put_item(&"rodel", AirGun.SCOPE, 1.0)
	assert_false(_gun.has_scope())
	assert_false(_gun.buy_scope())
	assert_almost_eq(GameState.get_euros(), euros - _gun.settings.scope_price, 0.001)


func test_the_scope_costs_less_at_home_and_needs_money() -> void:
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	_set_level(5)
	assert_false(_gun.buy_scope(), "50 euros is not enough")
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("SCOPE_TOO_EXPENSIVE") % DutchFormat.euros(75.0)])
	assert_false(GameState.has_flag(AirGun.SCOPE_FLAG))
	GameState.hero = AirGun.SELLER
	assert_lt(_gun.settings.scope_price_at_home, _gun.settings.scope_price)
	assert_true(_gun.buy_scope())
	assert_almost_eq(GameState.get_euros(), GameState.START_EUROS - _gun.settings.scope_price_at_home, 0.001)


func test_looking_through_the_scope() -> void:
	_own_rifle()
	var plain_fov := _get_lens().fov
	await _aim_at(Vector3(0, 1.5, -10))
	await _press(String(AirGun.SCOPE_ACTION))
	assert_false(_gun.is_scoped(), "Nothing without a scope")
	GameState.add_item(AirGun.SCOPE)
	await _press(String(AirGun.SCOPE_ACTION))
	assert_true(_gun.is_scoped())
	await wait_seconds(0.8)
	assert_true(_get_crosshair().is_scoped, "The round view is drawn")
	assert_almost_eq(_get_lens().fov, _gun.settings.scope_fov, 0.5)
	assert_lt(_get_lens().fov, _gun.settings.camera_fov * 0.5, "Much closer than plain aiming")
	var steady := await _measure_sway()
	await _press(String(AirGun.SCOPE_ACTION))
	assert_false(_gun.is_scoped())
	await wait_seconds(0.8)
	assert_false(_get_crosshair().is_scoped)
	assert_almost_eq(_get_lens().fov, _gun.settings.camera_fov, 0.5)
	for step: Array in [[MOUSE_BUTTON_WHEEL_UP, true], [MOUSE_BUTTON_WHEEL_UP, true], [MOUSE_BUTTON_WHEEL_DOWN, false]]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = step[0]
		wheel.pressed = true
		Input.parse_input_event(wheel)
		await wait_physics_frames(2)
		assert_eq(_gun.is_scoped(), step[1], "wheel %d" % step[0])
	# The drift is the same share of the view or less, although the view is much closer.
	var lens_ratio := tan(deg_to_rad(_gun.settings.camera_fov) * 0.5) / tan(deg_to_rad(_gun.settings.scope_fov) * 0.5)
	assert_almost_eq(steady, tan(deg_to_rad(_gun.settings.get_sway_degrees(1, true)))
			/ tan(deg_to_rad(_gun.settings.scope_fov) * 0.5) * _get_crosshair().size.y * 0.5, 4.0)
	assert_gt(lens_ratio, 3.0)
	await _press(String(AirGun.SCOPE_ACTION))
	assert_true(_gun.is_scoped())
	Safe.put_item(&"rodel", AirGun.SCOPE, 1.0)
	assert_false(_gun.is_scoped(), "A scope in the safe does nothing")
	Safe.take_item(&"rodel", AirGun.SCOPE, 1.0)
	Input.action_release("aim")
	await wait_physics_frames(3)
	assert_false(_gun.is_scoped(), "Only while aiming")
	assert_false(_get_crosshair().visible)
	await wait_seconds(1.0)
	assert_almost_eq(_get_lens().fov, plain_fov, 0.5, "The camera finds its way back")


func test_a_can_is_hit_through_the_scope() -> void:
	_own_rifle()
	GameState.add_item(AirGun.SCOPE)
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press(String(AirGun.SCOPE_ACTION))
	await wait_seconds(0.6)
	await _aim_at(_get_targets()[0].get_center())
	assert_true(_gun.is_scoped() and _get_crosshair().is_on_target)
	await _press("attack")
	assert_eq(_count_hits(), 1)


# Practice

func test_the_cans_of_the_first_lesson_stay_for_practice() -> void:
	_missions.book = MissionBook.load_all()
	var range_at := Vector3(-397, 0, 880)
	_add_box(range_at + Vector3(0, -0.5, 0), Vector3(60, 1, 60), PhysicsLayers.WORLD)
	_player.global_position = range_at + Vector3.UP * 0.1
	GameState.add_item(AirGun.ITEM)
	await wait_physics_frames(5)
	assert_eq(_get_targets().size(), 0, "Not before the rats mission")
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	_gun.select(false)
	await wait_physics_frames(5)
	assert_eq(_get_targets().size(), 5)
	assert_true(_get_targets()[0] is TinCan)
	assert_false(_gun.is_active(), "The rifle is not pulled out near the range")
	assert_eq(_gun.get_pellets(), 0, "No free pellets for practice")
	assert_eq(_count_messages("AIRGUN_NOT_WITH_YOU"), 0)
	GameState.add_item(AirGun.PELLETS, 5.0)
	_gun.select(true)
	await _aim_at(_get_targets()[2].get_center())
	await _press("attack")
	assert_eq(_count_hits(), 1)
	assert_gt(Skills.get_xp(Skills.SHOOTING), 0.0)
	_missions.spawn = CANS
	_player.global_position = Vector3(0, 0.1, 0)
	await wait_physics_frames(5)
	assert_eq(_get_targets().size(), 2, "A mission comes first")


func test_the_rifle_can_be_aimed_in_a_shop_only() -> void:
	_own_rifle()
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = _player
	_root.add_child(homes)
	_gun.homes = homes
	assert_false(homes.is_in_shop())
	assert_true(_gun.is_active())
	for home: StringName in [&"supermarket", &"rodel"]:
		_player.global_position = Vector3(0, 0.1, 0)
		await wait_physics_frames(2)
		_player.global_position = homes.get_spot(home, "entrance").origin + Vector3.UP * 0.1
		await wait_physics_frames(4)
		assert_eq(homes.get_current_home(), home)
		assert_eq(_gun.is_active(), home == &"supermarket", home)


# Targets

func test_rats_run_hide_and_come_back_after_a_hit() -> void:
	_own_rifle()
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
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	GameState.items[&"air_rifle"] = 1.0
	assert_false(_gun.is_active(), "After loading a save it is put away")
	_missions.spawn = CANS
	await wait_physics_frames(4)
	assert_true(_gun.is_active())


# Data

func test_rats_missions() -> void:
	var book := MissionBook.load_all()
	var first := book.by_id[&"rats_01"]
	var second := book.by_id[&"rats_02"]
	assert_eq(str(first["chain"]), "story", "The first one is story mission 4")
	assert_eq(int(first["order"]), 4)
	assert_eq(book.chains["rats"], [second])
	assert_true(second["requires"].has("rats_01"))
	for mission: Dictionary in [first, second]:
		for version: Dictionary in [mission, mission.merged(mission.get("own", {}), true)]:
			for step: Dictionary in version["steps"]:
				if step.has("spawn"):
					var spots: int = step["spawn"]["points"].size()
					assert_true(spots >= int(step["count"]) or step["spawn"]["kind"] == "rat", str(mission["id"]))
	assert_eq(int(first["reward"]["items"]["air_rifle"]), 1, "The rifle stays with the player")
	assert_gt(int(first["reward"]["items"]["pellets"]), 0, "With pellets")
	for version: Dictionary in [first, first.merged(first["own"], true)]:
		var steps: Array = version["steps"]
		assert_eq(str(steps[0]["item"]), "air_rifle", "The rifle is lent first")
		assert_gt(int(steps[1]["give"]["pellets"]), int(steps[1]["count"]) + int(steps[2]["count"]), "A full tin for the mission")
		var said := ""
		for line: Dictionary in version["intro"] + version["outro"]:
			said += str(line["text"]).to_lower() + " "
		for word: String in ["boerderij", "koe", "erf", "trekker"]:
			assert_false(said.contains(word), "No farm yet at mission 4: " + word)
		assert_true(said.contains("kist"), "Somebody says where the pellets are")


func test_meshes_and_sounds_are_small() -> void:
	for mesh_name: String in ["air_rifle", "rat_body", "rat_head", "rat_tail", "rat_leg", "can", "crate", "straw"]:
		var mesh: ArrayMesh = load("res://airgun/meshes/%s.res" % mesh_name)
		assert_lt(mesh.surface_get_array_index_len(0) / 3.0, 2500.0, mesh_name)
	for sound: String in ["pop", "clink", "poof"]:
		var stream: AudioStreamWAV = load("res://airgun/sounds/%s.res" % sound)
		assert_between(stream.get_length(), 0.1, 0.5, sound)
		assert_lt(absi(stream.data.decode_s16(stream.data.size() - 2)), 300, "%s ends without a tick" % sound)
