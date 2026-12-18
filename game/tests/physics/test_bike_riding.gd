extends GutTest
## Rides the real bicycle on a flat plane: the paces, the stamina it costs, a slalom, and what breaks it.

const TICKS: int = 60

var _bike: Bicycle
var _data: BicycleData
var _effort: float = 0.0
var _broken: Array[StringName] = []


func before_each() -> void:
	_effort = 0.0
	_broken.clear()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	var scene: PackedScene = load("res://vehicles/bicycle.tscn")
	_bike = scene.instantiate()
	# Jolt limits a world boundary to 2 x 2 km, so start near the edge.
	_bike.position = Vector3(0, 0.3, 900)
	_bike.reads_input = false
	add_child_autofree(_bike)
	_data = _bike.data
	_bike.has_driver = true
	_bike.fault_added.connect(func(fault: StringName) -> void: _broken.append(fault))
	EventBus.effort_spent.connect(_on_effort)
	await wait_physics_frames(2 * TICKS)


func after_each() -> void:
	EventBus.effort_spent.disconnect(_on_effort)


func _on_effort(amount: float) -> void:
	_effort += amount


func _ride(seconds: float, is_sprint: bool = false) -> void:
	_bike.throttle = 1.0
	_bike.sprint = is_sprint
	await wait_physics_frames(roundi(seconds * TICKS))


func _get_tilt_degrees() -> float:
	return rad_to_deg(acos(clampf(_bike.global_basis.y.dot(Vector3.UP), -1.0, 1.0)))


## A solid block on the ground, across the way of the bike.
func _add_block(z: float, size: Vector3, layer: int = PhysicsLayers.WORLD) -> StaticBody3D:
	var block := StaticBody3D.new()
	block.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	block.add_child(shape)
	block.position = Vector3(0, size.y * 0.5, z)
	add_child_autofree(block)
	return block


func test_rests_on_its_wheels() -> void:
	assert_eq(_bike.get_grounded_wheel_count(), 4)
	assert_almost_eq(_bike.position.y, 0.0, 0.05)
	assert_lt(_bike.linear_velocity.length(), 0.05)
	assert_lt(_get_tilt_degrees(), 1.0)
	assert_eq(_bike.condition, 100.0)
	assert_false(_bike.is_damaged())


func test_calm_pace_is_about_18_and_costs_little() -> void:
	await _ride(3.0)
	gut.p("After 3 s of calm pedalling: %.1f km/h" % _bike.get_speed_kmh())
	assert_gt(_bike.get_speed_kmh(), 12.0, "It gets going quickly")
	await _ride(9.0)
	gut.p("Calm pace: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 16.5, 19.5)
	_effort = 0.0
	await _ride(10.0)
	gut.p("Calm pedalling at pace costs %.2f stamina per second" % (_effort / 10.0))
	assert_between(_effort / 10.0, 0.2, 1.2)
	assert_almost_eq(_bike.position.x, 0.0, 1.0, "Rides straight")
	assert_lt(_get_tilt_degrees(), 2.0)


func test_sprint_is_about_30_and_costs_a_lot() -> void:
	await _ride(14.0, true)
	gut.p("Sprint: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 28.0, 32.0)
	assert_true(_bike.is_sprinting())
	_effort = 0.0
	await _ride(5.0, true)
	var sprint_rate := _effort / 5.0
	gut.p("Sprinting costs %.1f stamina per second" % sprint_rate)
	assert_between(sprint_rate, 5.0, 10.0)
	# Back to the calm pace: the bike slows down by itself.
	await _ride(8.0)
	assert_between(_bike.get_speed_kmh(), 16.5, 20.5)


func test_no_fuel_is_used() -> void:
	assert_eq(_data.type_id, &"bike")
	assert_eq(_data.fuel_capacity, 0.0)
	await _ride(3.0)
	assert_false(_bike.is_out_of_fuel())
	assert_eq(_bike.fuel_liters, 0.0)


func test_empty_stamina_makes_it_slow() -> void:
	await _ride(8.0)
	EventBus.stamina_changed.emit(0.0)
	assert_true(_bike.is_tired())
	_effort = 0.0
	await _ride(8.0, true)
	gut.p("Tired pace: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 6.0, 11.0)
	assert_false(_bike.is_sprinting(), "No sprint on empty legs")
	assert_eq(_effort, 0.0, "So the stamina can recover")
	EventBus.stamina_changed.emit(0.4)
	assert_true(_bike.is_tired(), "Still tired until the breath is back")
	EventBus.stamina_changed.emit(_data.tired_until_ratio + 0.05)
	assert_false(_bike.is_tired())


func test_coasts_and_brakes() -> void:
	await _ride(8.0)
	_bike.throttle = 0.0
	await wait_physics_frames(3 * TICKS)
	gut.p("After 3 s of coasting: %.1f km/h" % _bike.get_speed_kmh())
	assert_gt(_bike.get_speed_kmh(), 11.0, "It rolls on")
	var start := _bike.position
	_bike.brake = 1.0
	var ticks := 0
	while _bike.get_forward_speed() > 0.3 and ticks < 10 * TICKS:
		await get_tree().physics_frame
		ticks += 1
	_bike.brake = 0.0
	var distance := start.distance_to(_bike.position)
	gut.p("Braking: %.1f m in %.1f s" % [distance, float(ticks) / TICKS])
	assert_between(distance, 0.8, 6.0)
	assert_lt(_get_tilt_degrees(), 3.0)


func test_slalom_without_falling() -> void:
	await _ride(8.0, true)
	var most_tilt := 0.0
	var most_lean := 0.0
	var widest := 0.0
	var start_x := _bike.position.x
	for part in 8:
		_bike.steer = 1.0 if part % 2 == 0 else -1.0
		for i in 40:
			await get_tree().physics_frame
			most_tilt = maxf(most_tilt, _get_tilt_degrees())
			most_lean = maxf(most_lean, absf(rad_to_deg(_bike.get_lean())))
			widest = maxf(widest, absf(_bike.position.x - start_x))
	_bike.steer = 0.0
	await wait_physics_frames(TICKS)
	gut.p("Slalom: body tilts %.1f, looks like %.0f degrees of lean, %.1f m wide, %.0f km/h at the end" % [
		most_tilt, most_lean, widest, _bike.get_speed_kmh()])
	assert_lt(most_tilt, 6.0, "The body stays level")
	assert_between(most_lean, 10.0, 30.5)
	assert_gt(widest, 1.5, "It really swerves")
	assert_eq(_bike.get_grounded_wheel_count(), 4)
	assert_lt(absf(rad_to_deg(_bike.get_lean())), 12.0, "Upright again after the last bend")
	assert_false(_bike.is_damaged(), "A slalom breaks nothing")


func test_turns_sharply_at_low_speed() -> void:
	await _ride(1.5)
	_bike.steer = -1.0
	var start_yaw := _bike.rotation.y
	await wait_physics_frames(TICKS)
	var turned := rad_to_deg(angle_difference(start_yaw, _bike.rotation.y))
	gut.p("After 1 s of full steering: %.0f degrees" % turned)
	assert_gt(turned, 50.0)
	assert_gt(_bike.get_lean(), 0.1, "Leans to the left in a left bend")


func test_stands_up_again_after_a_push() -> void:
	_bike.apply_torque_impulse(_bike.global_basis.z * 120.0)
	var most := 0.0
	for i in 2 * TICKS:
		await get_tree().physics_frame
		most = maxf(most, _get_tilt_degrees())
	gut.p("A hard push tilts it %.0f degrees" % most)
	assert_gt(most, 3.0)
	assert_lt(_get_tilt_degrees(), 2.0)


func test_a_wall_at_speed_damages_it() -> void:
	_add_block(880.0, Vector3(8, 2, 1))
	await _ride(6.0, true)
	_bike.throttle = 0.0
	await wait_physics_frames(TICKS)
	gut.p("A wall in a sprint: condition %.0f, broken %s" % [_bike.condition, _broken])
	assert_between(_bike.condition, 40.0, 92.0)
	assert_true(_bike.is_damaged())


func test_a_soft_bump_does_not() -> void:
	_add_block(897.6, Vector3(8, 2, 1))
	await _ride(1.0)
	_bike.throttle = 0.0
	await wait_physics_frames(TICKS)
	assert_eq(_bike.condition, 100.0)


func test_being_hit_by_a_car_damages_it() -> void:
	_bike.has_driver = false
	var car := RigidBody3D.new()
	car.collision_layer = PhysicsLayers.VEHICLES
	car.collision_mask = PhysicsLayers.VEHICLES
	car.mass = 1100.0
	car.gravity_scale = 0.0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 1.2, 4.0)
	shape.shape = box
	car.add_child(shape)
	car.position = _bike.position + Vector3(8, 0.9, 0)
	add_child_autofree(car)
	car.linear_velocity = Vector3(-10, 0, 0)
	await wait_physics_frames(2 * TICKS)
	gut.p("Hit by a car at 36 km/h: condition %.0f, broken %s" % [_bike.condition, _broken])
	assert_lt(_bike.condition, 85.0)
	await wait_physics_frames(3 * TICKS)
	assert_lt(_get_tilt_degrees(), 5.0, "It stands up again")


func test_a_kerb_at_speed_damages_it() -> void:
	_add_block(875.0, Vector3(8, 0.12, 20))
	await _ride(4.5, true)
	gut.p("Up a kerb of 12 cm at %.0f km/h: condition %.1f" % [_bike.get_speed_kmh(), _bike.condition])
	assert_between(_bike.condition, 85.0, 98.0)
	assert_gt(_bike.position.y, 0.08, "It rides on, on top of the kerb")
	var before := _bike.condition
	await _ride(3.0, true)
	await wait_physics_frames(TICKS)
	gut.p("And down again at %.0f km/h: condition %.1f, at z %.1f y %.2f" % [
		_bike.get_speed_kmh(), _bike.condition, _bike.position.z, _bike.position.y])
	assert_lt(_bike.condition, before, "Riding off it at speed hurts too")
	assert_lt(_get_tilt_degrees(), 6.0)


func test_a_kerb_at_a_calm_pace_does_not() -> void:
	_add_block(875.0, Vector3(8, 0.12, 20))
	await _ride(5.5)
	assert_gt(_bike.get_speed_kmh(), 16.0)
	assert_gt(_bike.position.y, 0.08, "On top of the kerb")
	await _ride(5.0)
	assert_lt(_bike.position.y, 0.05, "And off it again")
	assert_eq(_bike.condition, 100.0, "Kerbs only hurt in a sprint")


func test_stairs_at_speed_damage_it() -> void:
	# Five steps of 15 cm down, built as blocks that get lower.
	for i in 6:
		var block := _add_block(882.0 - i * 0.6 + (10.0 if i == 0 else 0.0), Vector3(8, 0.9 - i * 0.15, 0.6 + (20.0 if i == 0 else 0.0)))
		block.name = "Step%d" % i
	_bike.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 899)))
	await wait_physics_frames(TICKS)
	assert_eq(_bike.condition, 100.0)
	await _ride(7.0, true)
	gut.p("Down the stairs: condition %.0f, broken %s" % [_bike.condition, _broken])
	assert_lt(_bike.condition, 97.0)
	assert_lt(_bike.position.y, 0.1, "It reached the ground")
	assert_lt(_get_tilt_degrees(), 20.0)


func test_rough_ground_gives_a_flat_tyre_now_and_then() -> void:
	_bike.random.seed = 5
	_bike.on_rough_ground = false
	await _ride(6.0, true)
	assert_false(_bike.has_fault(Bicycle.TYRE), "Never on the road")
	_bike.on_rough_ground = true
	_data = _data.duplicate()
	_data.rough_safe_meters = 30.0
	_data.flat_chance_per_meter = 1.0
	_bike.data = _data
	_bike._bike = _data
	var start := _bike.position
	await _ride(3.0, true)
	assert_false(_bike.has_fault(Bicycle.TYRE), "Not in the first meters: %.0f m" % start.distance_to(_bike.position))
	await _ride(3.0, true)
	assert_true(_bike.has_fault(Bicycle.TYRE))
	assert_eq(_broken, [Bicycle.TYRE] as Array[StringName])
	assert_lt(_bike.condition, 100.0)


func test_the_real_chance_of_a_flat_tyre_is_small() -> void:
	assert_gt(_data.rough_safe_meters, 100.0)
	assert_between(1.0 / _data.flat_chance_per_meter, 200.0, 2000.0, "Meters of rough ground for one flat tyre")


func test_parts_break_one_after_the_other() -> void:
	_bike.damage(15.0)
	assert_eq(_broken.size(), 0, "A scratch breaks nothing")
	_bike.damage(10.0)
	assert_eq(_broken, [Bicycle.MUDGUARD] as Array[StringName])
	_bike.damage(25.0)
	assert_eq(_broken, [Bicycle.MUDGUARD, Bicycle.WHEEL] as Array[StringName])
	_bike.damage(25.0)
	assert_eq(_broken, [Bicycle.MUDGUARD, Bicycle.WHEEL, Bicycle.TYRE] as Array[StringName])
	_bike.damage(500.0)
	assert_eq(_broken, Bicycle.FAULTS)
	assert_eq(_bike.condition, 0.0)
	_bike.repair()
	assert_eq(_bike.condition, 100.0)
	assert_eq(_bike.faults.size(), 0)
	assert_false(_bike.is_damaged())


func test_a_rattling_mudguard_only_makes_noise() -> void:
	_bike.add_fault(Bicycle.MUDGUARD)
	await _ride(12.0)
	assert_between(_bike.get_speed_kmh(), 16.5, 19.5)
	assert_true((_bike.get_node("%Rattle") as AudioStreamPlayer3D).playing)
	assert_almost_eq(_bike.position.x, 0.0, 1.0)
	_bike.throttle = 0.0
	_bike.brake = 1.0
	await wait_physics_frames(TICKS)
	_bike.brake = 0.0
	await wait_physics_frames(3 * TICKS)
	assert_false((_bike.get_node("%Rattle") as AudioStreamPlayer3D).playing, "Quiet at standstill")


func test_a_bent_wheel_wobbles_pulls_and_is_slower() -> void:
	_bike.add_fault(Bicycle.WHEEL)
	_bike.pull_side = 1.0
	await _ride(12.0)
	gut.p("Bent wheel: %.1f km/h, %.1f m to the right after 12 s" % [_bike.get_speed_kmh(), _bike.position.x])
	assert_between(_bike.get_speed_kmh(), 11.5, 15.5)
	assert_gt(_bike.position.x, 2.0, "It pulls to the right")
	var front: MeshInstance3D = _bike.get_node("%FrontWheel")
	assert_gt(absf(front.basis.x.dot(Vector3.RIGHT) - 1.0), 0.001, "The wheel is seen to wobble")
	# Steering against it keeps the bike on the road.
	_bike.steer = -0.25
	var yaw := _bike.rotation.y
	await wait_physics_frames(TICKS)
	assert_gt(angle_difference(yaw, _bike.rotation.y), 0.0, "It can still be steered to the left")


func test_a_flat_tyre_is_slow_and_heavy() -> void:
	await _ride(10.0)
	_effort = 0.0
	await _ride(5.0)
	var normal := _effort
	_bike.add_fault(Bicycle.TYRE)
	await _ride(8.0, true)
	gut.p("Flat tyre in a sprint: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 12.0, 16.5)
	await _ride(4.0)
	_effort = 0.0
	await _ride(5.0)
	gut.p("Flat tyre: %.1f km/h, effort %.1f against %.1f" % [_bike.get_speed_kmh(), _effort, normal])
	assert_between(_bike.get_speed_kmh(), 7.0, 10.5)
	assert_gt(_effort, normal * 1.3, "Heavy")


func test_a_broken_chain_only_rolls() -> void:
	await _ride(8.0)
	_bike.add_fault(Bicycle.CHAIN)
	assert_false(_bike.is_pedalling())
	_effort = 0.0
	var speed := _bike.get_speed_kmh()
	await _ride(4.0, true)
	assert_lt(_bike.get_speed_kmh(), speed, "No push from the pedals")
	assert_gt(_bike.get_speed_kmh(), 3.0, "It still rolls")
	assert_eq(_effort, 0.0)
	assert_true((_bike.get_node("%LooseChain") as MeshInstance3D).visible)
	await _ride(40.0)
	assert_lt(_bike.get_speed_kmh(), 1.0, "And comes to a stop")
	# Backwards with the feet still works, so it is never stuck against a wall.
	_bike.throttle = 0.0
	_bike.brake = 1.0
	await wait_physics_frames(2 * TICKS)
	assert_lt(_bike.get_forward_speed(), -0.3)


func test_the_bell_rings() -> void:
	watch_signals(_bike)
	_bike.ring_bell()
	assert_signal_emitted(_bike, "bell_rung")
	assert_true((_bike.get_node("%Bell") as AudioStreamPlayer3D).playing)
	assert_true(InputMap.has_action(Bicycle.BELL_ACTION))

# --- The electric bike ----------------------------------------------------------------------

func test_an_electric_bike_is_faster_at_both_paces() -> void:
	_bike.is_electric = true
	await _ride(3.0)
	gut.p("Electric, after 3 s of calm pedalling: %.1f km/h" % _bike.get_speed_kmh())
	assert_gt(_bike.get_speed_kmh(), 17.0, "It gets going sooner than a normal bike")
	await _ride(9.0)
	gut.p("Electric calm pace: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 23.0, 26.0)
	assert_gt(_bike.get_speed_kmh(), _data.calm_speed_kmh + 4.0)
	assert_true(_bike.is_motor_helping())
	await _ride(12.0, true)
	gut.p("Electric sprint: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 33.0, 37.5)
	assert_gt(_bike.get_speed_kmh(), _data.sprint_speed_kmh + 2.5)
	assert_almost_eq(_bike.position.x, 0.0, 1.0, "Rides straight")
	assert_lt(_get_tilt_degrees(), 2.0)
	# Back to the calm pace: the bike slows down by itself.
	await _ride(8.0)
	assert_between(_bike.get_speed_kmh(), 23.0, 27.5)
	assert_false(_bike.is_damaged())


func test_an_electric_bike_costs_less_stamina_over_the_same_ride() -> void:
	var costs: Array[float] = []
	var sprints: Array[float] = []
	for is_electric: bool in [false, true]:
		_bike.is_electric = is_electric
		_bike.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 900)))
		_bike.throttle = 0.0
		await wait_physics_frames(TICKS)
		_effort = 0.0
		await _ride(15.0)
		costs.append(_effort)
		_effort = 0.0
		await _ride(6.0, true)
		sprints.append(_effort / 6.0)
	gut.p("15 s of calm pedalling from standstill costs %.1f, electric %.1f" % [costs[0], costs[1]])
	gut.p("Sprinting costs %.1f per second, electric %.1f" % [sprints[0], sprints[1]])
	assert_lt(costs[1], costs[0] * 0.7)
	assert_gt(costs[1], 0.0, "The legs still work")
	assert_lt(sprints[1], sprints[0] * 0.7)
	assert_between(sprints[1], 2.0, 5.0)


func test_the_motor_carries_a_tired_rider_along() -> void:
	_bike.is_electric = true
	await _ride(8.0)
	EventBus.stamina_changed.emit(0.0)
	assert_true(_bike.is_tired())
	_effort = 0.0
	await _ride(8.0, true)
	gut.p("Electric tired pace: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 13.5, 17.5)
	assert_gt(_bike.get_speed_kmh(), _data.tired_speed_kmh + 3.0, "Faster than tired legs alone")
	assert_lt(_bike.get_speed_kmh(), _data.calm_speed_kmh, "But slower than fresh legs without a motor")
	assert_false(_bike.is_sprinting())
	assert_eq(_effort, 0.0, "So the stamina can recover")
	EventBus.stamina_changed.emit(1.0)


func test_the_motor_only_helps_while_pedalling() -> void:
	_bike.is_electric = true
	var motor: AudioStreamPlayer3D = _bike.get_node("%Motor")
	assert_false(_bike.is_motor_helping(), "Nothing at standstill without pedalling")
	assert_false(motor.playing)
	await _ride(10.0)
	assert_true(_bike.is_motor_helping())
	assert_true(motor.playing, "It hums")
	assert_lt(motor.volume_db, -20.0, "Softly")
	var low := motor.pitch_scale
	await _ride(8.0, true)
	assert_gt(motor.pitch_scale, low, "Higher with more speed")
	var speed := _bike.get_speed_kmh()
	_bike.throttle = 0.0
	await wait_physics_frames(3 * TICKS)
	assert_false(_bike.is_motor_helping())
	assert_false(motor.playing, "Quiet while the legs rest")
	assert_lt(_bike.get_speed_kmh(), speed, "No throttle: it only rolls on")
	_bike.is_electric = false
	await _ride(2.0)
	assert_false(motor.playing, "A normal bike has no motor")


func test_broken_parts_slow_an_electric_bike_too() -> void:
	_bike.is_electric = true
	_bike.add_fault(Bicycle.TYRE)
	await _ride(12.0)
	gut.p("Electric with a flat tyre: %.1f km/h" % _bike.get_speed_kmh())
	assert_between(_bike.get_speed_kmh(), 9.5, 13.5)
	_bike.repair()
	await _ride(8.0)
	_bike.add_fault(Bicycle.CHAIN)
	assert_false(_bike.is_pedalling())
	assert_false(_bike.is_motor_helping(), "The motor follows the chain")
	_effort = 0.0
	var speed := _bike.get_speed_kmh()
	await _ride(4.0, true)
	assert_lt(_bike.get_speed_kmh(), speed, "No push from pedals or motor")
	assert_eq(_effort, 0.0)
	await _ride(45.0)
	assert_lt(_bike.get_speed_kmh(), 1.0, "And comes to a stop")


func test_an_electric_slalom_without_falling() -> void:
	_bike.is_electric = true
	await _ride(10.0, true)
	assert_gt(_bike.get_speed_kmh(), 32.0)
	var most_tilt := 0.0
	var widest := 0.0
	var start_x := _bike.position.x
	for part in 8:
		_bike.steer = 1.0 if part % 2 == 0 else -1.0
		for i in 40:
			await get_tree().physics_frame
			most_tilt = maxf(most_tilt, _get_tilt_degrees())
			widest = maxf(widest, absf(_bike.position.x - start_x))
	_bike.steer = 0.0
	await wait_physics_frames(TICKS)
	gut.p("Electric slalom: body tilts %.1f degrees, %.1f m wide, %.0f km/h at the end" % [
		most_tilt, widest, _bike.get_speed_kmh()])
	assert_lt(most_tilt, 6.0, "The body stays level")
	assert_gt(widest, 1.5, "It really swerves")
	assert_eq(_bike.get_grounded_wheel_count(), 4)
	assert_lt(absf(rad_to_deg(_bike.get_lean())), 12.0, "Upright again after the last bend")
	assert_false(_bike.is_damaged(), "A slalom breaks nothing")
