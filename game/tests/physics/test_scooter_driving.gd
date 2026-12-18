extends GutTest
## Rides the real scooter on a flat plane and checks that it is quick, nimble and never falls over.

const TICKS: int = 60

var _scooter: Scooter
var _ground: StaticBody3D


func before_each() -> void:
	_ground = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	_ground.add_child(shape)
	add_child_autofree(_ground)
	var scene: PackedScene = load("res://vehicles/scooter.tscn")
	_scooter = scene.instantiate()
	# Jolt limits a world boundary to 2 x 2 km, so start near the edge.
	_scooter.position = Vector3(0, 0.3, 900)
	add_child_autofree(_scooter)
	_scooter.has_driver = true
	await wait_physics_frames(2 * TICKS)


func _accelerate_to(speed_kmh: float) -> float:
	var ticks := 0
	_scooter.throttle = 1.0
	while _scooter.get_speed_kmh() < speed_kmh and ticks < 30 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	_scooter.throttle = 0.0
	return float(ticks) / TICKS


func _get_tilt_degrees() -> float:
	return rad_to_deg(acos(clampf(_scooter.global_basis.y.dot(Vector3.UP), -1.0, 1.0)))


func test_rests_on_its_wheels() -> void:
	assert_eq(_scooter.get_grounded_wheel_count(), 4)
	assert_almost_eq(_scooter.position.y, 0.0, 0.05)
	assert_lt(_scooter.linear_velocity.length(), 0.05)
	assert_lt(_get_tilt_degrees(), 1.0)


func test_acceleration_and_top_speed() -> void:
	var seconds := await _accelerate_to(50.0)
	gut.p("0-50 km/h: %.1f s" % seconds)
	assert_between(seconds, 2.0, 4.5)
	_scooter.throttle = 1.0
	await wait_physics_frames(25 * TICKS)
	gut.p("Top speed: %.0f km/h" % _scooter.get_speed_kmh())
	assert_between(_scooter.get_speed_kmh(), 90.0, 100.0)
	assert_almost_eq(_scooter.position.x, 0.0, 2.0, "Rides straight")
	assert_lt(_get_tilt_degrees(), 2.0)


func test_braking_distance() -> void:
	await _accelerate_to(50.0)
	var start := _scooter.position
	_scooter.brake = 1.0
	var ticks := 0
	while _scooter.get_forward_speed() > 0.5 and ticks < 20 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	var distance := start.distance_to(_scooter.position)
	gut.p("50-0 km/h: %.1f m in %.1f s" % [distance, float(ticks) / TICKS])
	assert_between(distance, 6.0, 16.0)
	assert_lt(_get_tilt_degrees(), 3.0)


func test_slalom_without_falling() -> void:
	await _accelerate_to(55.0)
	_scooter.throttle = 0.6
	var most_tilt := 0.0
	var most_lean := 0.0
	var widest := 0.0
	var start_x := _scooter.position.x
	for part in 8:
		_scooter.steer = 1.0 if part % 2 == 0 else -1.0
		for i in 40:
			await get_tree().physics_frame
			most_tilt = maxf(most_tilt, _get_tilt_degrees())
			most_lean = maxf(most_lean, absf(rad_to_deg(_scooter.get_lean())))
			widest = maxf(widest, absf(_scooter.position.x - start_x))
	_scooter.steer = 0.0
	await wait_physics_frames(TICKS)
	gut.p("Slalom: body tilts %.1f, looks like %.0f degrees of lean, %.1f m wide, %.0f km/h at the end" % [
		most_tilt, most_lean, widest, _scooter.get_speed_kmh()])
	assert_lt(most_tilt, 6.0, "The body stays level")
	assert_between(most_lean, 15.0, 38.5)
	assert_gt(widest, 2.0, "It really swerves")
	assert_eq(_scooter.get_grounded_wheel_count(), 4)
	assert_lt(absf(rad_to_deg(_scooter.get_lean())), 12.0, "Upright again after the last bend")


func test_turns_sharply_at_low_speed() -> void:
	await _accelerate_to(20.0)
	_scooter.throttle = 0.3
	_scooter.steer = -1.0
	var start_yaw := _scooter.rotation.y
	await wait_physics_frames(TICKS)
	var turned := rad_to_deg(angle_difference(start_yaw, _scooter.rotation.y))
	gut.p("After 1 s of full steering at 20 km/h: %.0f degrees" % turned)
	assert_gt(turned, 60.0)
	assert_gt(_scooter.get_lean(), 0.15, "Leans to the left in a left bend")
	assert_lt(_get_tilt_degrees(), 6.0)


func test_stands_up_again_after_a_push() -> void:
	_scooter.apply_torque_impulse(_scooter.global_basis.z * 220.0)
	var most := 0.0
	for i in 2 * TICKS:
		await get_tree().physics_frame
		most = maxf(most, _get_tilt_degrees())
	gut.p("A hard push tilts it %.0f degrees" % most)
	assert_gt(most, 3.0)
	assert_lt(_get_tilt_degrees(), 2.0)


func test_lying_on_its_side_it_gets_up() -> void:
	_scooter.release_controls()
	_scooter.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), _scooter.position + Vector3.UP)
	_scooter.linear_velocity = Vector3.ZERO
	await wait_physics_frames(4 * TICKS)
	assert_lt(_get_tilt_degrees(), 3.0)
	assert_eq(_scooter.get_grounded_wheel_count(), 4)


func test_empty_tank_still_rides_slowly() -> void:
	_scooter.fuel_liters = 0.0
	_scooter.throttle = 1.0
	await wait_physics_frames(6 * TICKS)
	gut.p("Without petrol: %.0f km/h" % _scooter.get_speed_kmh())
	assert_between(_scooter.get_speed_kmh(), 4.0, 9.0)


func test_uses_little_petrol() -> void:
	var before := _scooter.fuel_liters
	await _accelerate_to(80.0)
	_scooter.throttle = 1.0
	await wait_physics_frames(10 * TICKS)
	assert_lt(_scooter.fuel_liters, before)
	assert_gt(_scooter.fuel_liters, before - 0.3)


func test_script_time_per_step_is_small() -> void:
	_scooter.seat_rider(Cast.BOONE, {})
	_scooter.throttle = 1.0
	_scooter.steer = 0.4
	await wait_physics_frames(TICKS)
	_scooter.set_physics_process(false)
	var start := Time.get_ticks_usec()
	for i in 600:
		_scooter._physics_process(1.0 / TICKS)
	var per_step := (Time.get_ticks_usec() - start) / 600.0
	gut.p("Script time of a scooter with a rider: %.0f microseconds per physics step" % per_step)
	assert_lt(per_step, 400.0)


# --- In the real world ----------------------------------------------------------------------

const WORLD_FILE: String = "res://world/generated/world.json"

var _main: Node = null


func _start_main(hero: StringName) -> ScooterOwner:
	# The real world brings its own ground.
	_ground.free()
	_scooter.free()
	GameState.reset()
	GameState.hero = hero
	_main = add_child_autofree((load("res://core/main.tscn") as PackedScene).instantiate())
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	for child in _main.get_children():
		if child is ScooterOwner:
			return child
	return null


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.action_release("interact")
	GameState.reset()


func _is_resting(vehicle: Scooter) -> bool:
	return not vehicle.freeze and vehicle.get_grounded_wheel_count() == 4 and vehicle.global_basis.y.y > 0.98 \
			and vehicle.linear_velocity.length() < 0.3


## Plays the delivery like a player would, only the long rides are jumps.
func test_delivery_mission_with_the_real_scooter() -> void:
	if not FileAccess.file_exists(WORLD_FILE):
		pass_test("No generated world")
		return
	var scooters := await _start_main(&"kenn")
	assert_not_null(scooters, "main.gd adds the scooter owner")
	if scooters == null:
		return
	var world: GameWorld = _main.get_node("%World")
	var player: Player = _main.get_node("%Player")
	var missions: Missions = _main.get("_missions")
	var mission := missions.book.by_id[ScooterOwner.MISSION]
	_main.set_physics_process(false)
	var shop := WorldPoints.resolve("door_toetje").origin
	assert_true(await world.streamer.load_around(shop))
	player.teleport(shop + Vector3.UP * 0.3, 0.0)
	missions.start_mission(mission)
	var run := missions.run
	assert_not_null(run)
	var frames := 0
	while missions.is_talking() and frames < 2000:
		missions.hud.dialogue.set("_seconds_left", 0.0)
		await get_tree().process_frame
		frames += 1
	await wait_physics_frames(90)
	var delivery := scooters.delivery
	assert_not_null(delivery)
	assert_true(_is_resting(delivery), "The delivery scooter stands in front of the cafetaria")
	assert_almost_eq(delivery.global_position.y, 0.0, 0.25)
	assert_lt(delivery.global_position.distance_to(shop), 12.0)
	assert_eq(run.step_index, 0)
	var goal: Vector3 = missions.call("_get_goal_at")
	assert_lt(goal.distance_to(delivery.global_position), 0.5, "The goal points at the scooter")

	player.teleport(delivery.global_position + delivery.global_basis.x * -1.2 + Vector3.UP * 0.3, 0.0)
	await wait_physics_frames(20)
	assert_eq(player.get("_current_prompt"), "PROMPT_ENTER_SCOOTER")
	(player.get("_current_interactable") as Interactable).interact(player)
	assert_eq(player.vehicle, delivery)
	assert_true(delivery.has_rider())
	# Rides away from the door for a moment, for real.
	Input.action_press("vehicle_accelerate")
	await wait_physics_frames(90)
	Input.action_release("vehicle_accelerate")
	gut.p("Rode %.1f m from the cafetaria in 1.5 s, %.0f km/h" % [
		delivery.global_position.distance_to(shop), delivery.get_speed_kmh()])
	assert_gt(delivery.get_speed_kmh(), 8.0)
	for address: int in [1, 3]:
		frames = 0
		while (missions.is_talking() or run.step_index < address) and frames < 2000:
			missions.hud.dialogue.set("_seconds_left", 0.0)
			await get_tree().process_frame
			frames += 1
		assert_eq(run.step_index, address)
		var at := WorldPoints.resolve(run.get_step()["at"]).origin
		assert_true(await world.streamer.load_around(at))
		delivery.teleport(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.3))
		await wait_physics_frames(60)
		assert_true(delivery.get_grounded_wheel_count() == 4 and delivery.global_basis.y.y > 0.98, "Room at address %d" % address)
		assert_almost_eq(delivery.global_position.y, 0.0, 0.3)
		assert_eq(run.step_index, address + 1, "Arrived on the scooter")
		assert_true(player.exit_vehicle(), "Room to step off")
		await wait_physics_frames(30)
		assert_true(player.is_on_floor())
		Input.action_press("interact")
		await wait_seconds(2.6)
		Input.action_release("interact")
		assert_eq(run.step_index, address + 2, "Rang the bell")
		while missions.is_talking() and frames < 4000:
			missions.hud.dialogue.set("_seconds_left", 0.0)
			await get_tree().process_frame
			frames += 1
		player.enter_vehicle(delivery)
	assert_true(is_finite(run.mission_seconds))
	assert_gt(run.mission_seconds, 300.0, "Plenty of time left without the rides")
	assert_true(await world.streamer.load_around(shop))
	delivery.teleport(scooters.call("_get_delivery_place").translated(Vector3.UP * 0.3))
	await wait_physics_frames(60)
	assert_eq(run.step_index, 6, "Back at the cafetaria")
	assert_true(player.exit_vehicle())
	EventBus.person_talked.emit(&"ali")
	frames = 0
	while missions.run == run and frames < 4000:
		missions.hud.dialogue.set("_seconds_left", 0.0)
		await get_tree().process_frame
		frames += 1
	assert_true(GameState.is_finished(ScooterOwner.MISSION))
	assert_true(GameState.has_flag(ScooterOwner.FLAG))
	assert_eq(GameState.get_euros(), 170.0)
	await wait_physics_frames(60)
	assert_null(scooters.delivery, "Ali takes his scooter back")
	assert_true(scooters.has_scooter())
	var home := HomeManager.get_home_start(&"kenn").origin
	assert_lt(scooters.scooter.global_position.distance_to(home), 10.0, "The own scooter waits at home")
	assert_true((_main.get("_vehicles") as Array).has(scooters.scooter))
	# Going home: it finds a free spot and stands on its wheels.
	assert_true(await world.streamer.load_around(home))
	player.teleport(home + Vector3.UP * 0.3, 0.0)
	await wait_physics_frames(120)
	assert_true(_is_resting(scooters.scooter), "The own scooter stands at home")


func test_every_hero_has_room_for_the_scooter_at_home() -> void:
	if not FileAccess.file_exists(WORLD_FILE):
		pass_test("No generated world")
		return
	var scooters := await _start_main(Cast.BOONE)
	if scooters == null:
		fail_test("main.gd does not add the scooter owner")
		return
	var world: GameWorld = _main.get_node("%World")
	var player: Player = _main.get_node("%Player")
	var car: RaycastVehicle = _main.get_node("%Hatchback")
	_main.set_physics_process(false)
	GameState.set_flag(ScooterOwner.FLAG)
	for hero in HeroSelect.get_choices(PeopleManager.load_people()):
		GameState.hero = hero
		var start := HomeManager.get_home_start(hero)
		var parking := HomeManager.get_home_parking(hero)
		player.teleport(Vector3(0, 600, 0), 0.0)
		assert_true(await world.streamer.load_around(start.origin), hero)
		car.teleport(parking.translated(Vector3.UP * 0.3))
		player.teleport(start.origin + Vector3.UP * 0.2, 0.0)
		scooters.set("_home", ScooterOwner.get_home_place(0))
		scooters.bring_home()
		await wait_physics_frames(120)
		var at := scooters.scooter.global_position
		var index := -1
		for i in ScooterOwner.HOME_SPOTS.size():
			if ScooterOwner.get_home_place(i).origin.distance_to(at) < 1.0:
				index = i
		gut.p("%s: spot %d at (%.1f, %.1f), %.1f m from the door, %.1f m from the car" % [
			hero, index, at.x, at.z, at.distance_to(start.origin), at.distance_to(car.global_position)])
		assert_true(_is_resting(scooters.scooter), "%s: the scooter stands" % hero)
		assert_almost_eq(at.y, 0.0, 0.3, hero)
		assert_ne(index, -1, hero)
		assert_gt(at.distance_to(car.global_position), 2.5, "%s: not on the car" % hero)
		if hero != Cast.BOONE:
			var visitor := HomeManager.get_visitor_place(HomeManager.get_household(hero)).origin
			assert_gt(at.distance_to(visitor), 1.2, "%s: not on Boone" % hero)
		assert_gt(car.global_basis.y.y, 0.98, "%s: the car is upright" % hero)
