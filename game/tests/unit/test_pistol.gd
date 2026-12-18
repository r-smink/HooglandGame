extends GutTest
## The pistol ("Glock") in the hands of the air rifle: switching, aiming with both hands, cans, residents who fall
## over and get up, the crime, rounds, and everybody who must never be hit.

const CANS: Dictionary = {"kind": "can", "at": [0.0, 0.0], "points": [[-1.0, -8.0], [1.0, -8.0]]}
const RESIDENTS: PackedScene = preload("res://street/residents.tscn")
const GRID: int = 5
const STEP: float = 18.0


class FakeMissions:
	extends Missions
	var spawn: Dictionary = {}

	func get_spawn() -> Dictionary:
		return spawn

	func is_talking() -> bool:
		return false


var _root: Node3D = null
var _player: Player = null
var _camera: FollowCamera = null
var _missions: FakeMissions = null
var _gun: AirGun = null
var _crimes: Array[Dictionary] = []


func before_each() -> void:
	GameState.reset()
	_crimes.clear()
	_root = add_child_autofree(Node3D.new())
	_add_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200), PhysicsLayers.WORLD)
	_camera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(_camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = _camera
	_root.add_child(_player)
	_camera.follow_player(_player)
	_missions = autofree(FakeMissions.new())
	_gun = load("res://airgun/airgun.tscn").instantiate()
	_gun.player = _player
	_gun.missions = _missions
	_gun.needs_mouse = false
	_root.add_child(_gun)
	watch_signals(EventBus)
	EventBus.crime_committed.connect(_on_crime)
	await wait_physics_frames(3)


func after_each() -> void:
	EventBus.crime_committed.disconnect(_on_crime)
	Input.action_release("aim")
	GameState.reset()


func _on_crime(kind: StringName, at: Vector3) -> void:
	_crimes.append({"kind": kind, "at": at})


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


func _own_pistol(rounds: float = 10.0) -> void:
	GameState.add_item(AirGun.PISTOL_AMMO, rounds)
	GameState.add_item(AirGun.PISTOL)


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


func _count_hits() -> int:
	var hits := 0
	for i: int in get_signal_emit_count(EventBus, "game_event"):
		hits += int(get_signal_parameters(EventBus, "game_event", i)[0] == &"rat_shot")
	return hits


func _count_shooting() -> int:
	return _crimes.filter(func(crime: Dictionary) -> bool: return crime["kind"] == &"shooting").size()


## Streets in squares, quiet, for one resident that the test places itself.
func _add_street() -> Residents:
	var points: Array[int] = []
	var links: Array[int] = []
	for z in GRID:
		for x in GRID:
			points.append_array([roundi((x - GRID * 0.5) * STEP * 10), roundi((z - GRID * 0.5) * STEP * 10)])
			var at := z * GRID + x
			if x + 1 < GRID:
				links.append_array([at, at + 1])
			if z + 1 < GRID:
				links.append_array([at, at + GRID])
	var street: Residents = RESIDENTS.instantiate()
	street.network = WalkNetwork.from_dictionary({
		"points": points, "activity": "5".repeat(GRID * GRID), "links": links, "crossings": []})
	street.player = _player
	street.data = street.data.duplicate()
	street.data.crowd = [0.0, 0.0]
	_root.add_child(street)
	return street


func _add_resident(street: Residents, at: Vector3) -> Resident:
	await wait_physics_frames(3)
	var one := street._take()
	one.appear(at, street.network.get_nearest(at)[0], street.network.get_nearest(at)[1])
	one._set_state(Resident.State.STAND, 60.0)
	await wait_physics_frames(5)
	return one


# --- Holding it ---------------------------------------------------------------------------------

func test_the_traded_pistol_is_in_the_hands_and_switching_goes_round() -> void:
	_own_pistol()
	assert_eq(_gun.get_weapon(), AirGun.Weapon.PISTOL, "a new pistol is in the hands at once")
	assert_true(_gun.is_active())
	GameState.finished_missions[AirGun.UNLOCK_MISSION] = true
	GameState.add_item(AirGun.ITEM)
	assert_eq(_gun.get_weapon(), AirGun.Weapon.RIFLE)
	await _press("switch_weapon")
	assert_eq(_gun.get_weapon(), AirGun.Weapon.PISTOL)
	await _press("switch_weapon")
	assert_eq(_gun.get_weapon(), AirGun.Weapon.NONE)
	assert_false(_gun.is_active())
	await _press("switch_weapon")
	assert_eq(_gun.get_weapon(), AirGun.Weapon.RIFLE)
	GameState.take_item(AirGun.ITEM)
	await _press("switch_weapon")
	assert_eq(_gun.get_weapon(), AirGun.Weapon.PISTOL, "without the rifle only the pistol is left")
	GameState.take_item(AirGun.PISTOL)
	assert_false(_gun.is_active(), "a pistol in the safe does nothing")


func test_both_hands_are_on_the_pistol_and_the_rifle_is_away() -> void:
	_own_pistol()
	for aims: bool in [false, true]:
		if aims:
			await _aim_at(Vector3(0, 1.4, -10))
		await wait_physics_frames(30)
		var pistol := _gun.get_node("Pistol") as Node3D
		assert_true(pistol.visible)
		assert_false((_gun.get_node("%Rifle") as Node3D).visible)
		for side: String in ["Right", "Left"]:
			var arm := "Hips/Spine/Arm%s/Forearm%s" % [side, side]
			var forearm := _player.get_node("%Visual").get_child(0).get_node(arm) as Node3D
			var palm := forearm.global_transform * Vector3(0, -AirGunPose.PALM_REACH, 0)
			var wanted := pistol.global_transform * (PistolBuilder.RIGHT_HAND if side == "Right" else PistolBuilder.LEFT_HAND)
			assert_lt(palm.distance_to(wanted), 0.08, "%s hand, aiming %s" % [side, aims])


# --- Shooting -----------------------------------------------------------------------------------

func test_the_pistol_hits_cans_and_every_shot_takes_a_round() -> void:
	_own_pistol(3.0)
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_false(_get_targets()[0].is_up())
	assert_signal_emitted_with_parameters(EventBus, "game_event", [&"rat_shot", {"target": "can"}])
	assert_eq(_gun.get_rounds(), 2)
	assert_eq(_count_shooting(), 1, "a shot is always reported; the police checks who saw it")
	assert_eq(_gun.get_node("%PelletsAim").text, "2")


func test_no_rounds_no_shot() -> void:
	_own_pistol(0.0)
	_missions.spawn = CANS
	await wait_physics_frames(3)
	await _aim_at(_get_targets()[0].get_center())
	await _press("attack")
	assert_true(_get_targets()[0].is_up())
	assert_eq(_count_hits(), 0)
	assert_eq(_count_shooting(), 0, "a click is no crime")
	assert_signal_emitted_with_parameters(EventBus, "message_requested", [tr("PISTOL_NO_ROUNDS")])
	assert_true(_gun.is_aiming(), "an empty pistol can still be aimed")


## Friends, children, story people and Robert are bodies on the layer CHARACTERS that are not residents.
func test_named_people_and_children_are_never_hit() -> void:
	_own_pistol(10.0)
	_missions.spawn = CANS
	await wait_physics_frames(3)
	var can := _get_targets()[0]
	for at: Vector3 in [Vector3(-0.5, 1, -4), Vector3(-1.1, 1, -4), Vector3(-1.4, 1, -11)]:
		var body := _add_box(at, Vector3(0.6, 2, 0.6), PhysicsLayers.CHARACTERS)
		await _aim_at(can.get_center())
		await _press("attack")
		assert_true((_gun.get_node("%Crosshair") as AirgunCrosshair).is_blocked, "at %s" % at)
		assert_true(can.is_up())
		body.free()
	var child := _add_box(Vector3(0, 0.6, -5), Vector3(0.5, 1.2, 0.5), PhysicsLayers.CHARACTERS)
	await _aim_at(Vector3(0, 0.8, -5))
	await _press("attack")
	assert_true((_gun.get_node("%Crosshair") as AirgunCrosshair).is_blocked, "aiming straight at somebody")
	child.free()
	assert_eq(_gun.get_rounds(), 10, "no shot was fired")
	assert_eq(_count_shooting(), 0)
	assert_eq(_count_hits(), 0)


func test_a_resident_falls_over_gets_up_and_runs_and_it_is_a_crime() -> void:
	_own_pistol(5.0)
	var street := _add_street()
	var one: Resident = await _add_resident(street, Vector3(0, 0, -7))
	await _aim_at(one.global_position + Vector3.UP * 1.1)
	await _press("attack")
	assert_true(one.is_down(), "knocked over, cartoonish")
	assert_eq(_gun.get_rounds(), 4)
	assert_eq(_count_shooting(), 2, "at the resident and at the shooter")
	assert_true(_crimes.any(func(crime: Dictionary) -> bool:
		return (crime["at"] as Vector3).distance_to(one.global_position) < 2.0))
	Input.action_release("aim")
	await wait_until(func() -> bool: return not one.is_down(), 8.0)
	assert_false(one.is_down(), "gets up again")
	assert_true(one.is_active, "nobody stays lying")
	assert_true(bool(one.get("_is_fleeing")), "and runs off")
