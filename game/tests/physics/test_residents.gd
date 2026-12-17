extends GutTest
## Residents on a small flat map: walking, greeting, hits, vehicles and drivers.

const RESIDENTS: PackedScene = preload("res://street/residents.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const CAR: PackedScene = preload("res://vehicles/hatchback.tscn")
const PERSON: PackedScene = preload("res://people/person.tscn")
const GRID: int = 13
const STEP: float = 18.0

var _player: Player
var _residents: Residents


func before_each() -> void:
	_add_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400), PhysicsLayers.WORLD)
	_player = PLAYER.instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_player)
	_residents = RESIDENTS.instantiate()
	_residents.network = _build_network()
	_residents.player = _player
	_residents.data = _residents.data.duplicate()
	add_child_autofree(_residents)


## Streets in squares, everywhere as busy as a shopping street.
func _build_network() -> WalkNetwork:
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
	return WalkNetwork.from_dictionary({
		"points": points, "activity": "5".repeat(GRID * GRID), "links": links, "crossings": []})


func _add_box(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child_autofree(body)
	return body


## Leaves one resident on the street, in a fixed place.
func _get_one(at: Vector3) -> Resident:
	_residents.data.crowd = [0.0, 0.0]
	await wait_physics_frames(3)
	for resident: Resident in _residents.get_active().duplicate():
		_residents._retire(_residents.get_active().find(resident))
	var one := _residents._take()
	one.appear(at, _residents.network.get_nearest(at)[0], _residents.network.get_nearest(at)[1])
	await wait_physics_frames(5)
	return one


func _wait_for(one: Resident, state: Resident.State, seconds: float = 8.0) -> void:
	await wait_until(func() -> bool: return one.state == state, seconds)
	assert_eq(one.state, state)


func _add_car(at: Vector3, speed: float) -> RaycastVehicle:
	var car: RaycastVehicle = CAR.instantiate()
	car.position = at
	add_child_autofree(car)
	car.has_driver = true
	car.linear_velocity = Vector3(0, 0, -speed)
	return car


func test_street_fills_up_and_people_walk() -> void:
	await wait_physics_frames(60)
	var people := _residents.get_active()
	assert_between(people.size(), 25, 38)
	var before: Array[Vector3] = []
	for resident in people:
		before.append(resident.global_position)
		assert_almost_eq(resident.global_position.y, 0.0, 0.02)
		assert_true(resident.visible)
	await wait_seconds(4.0)
	var moved := 0
	for i in mini(before.size(), people.size()):
		moved += int(people[i].global_position.distance_to(before[i]) > 2.0)
	assert_gt(moved, 12)


func test_pool_is_used_again() -> void:
	await wait_physics_frames(60)
	var count := _residents.get_child_count()
	for i in 4:
		_player.global_position = Vector3(50 if i % 2 == 0 else -50, 0, 0)
		await wait_physics_frames(60)
	assert_lt(_residents.get_child_count(), count + 6)
	for resident in _residents.get_active():
		assert_lt(resident.global_position.distance_to(_player.global_position), 125.0)


func test_nobody_stays_when_the_player_is_inside_a_home() -> void:
	await wait_physics_frames(30)
	_player.global_position.y = 300.0
	await wait_physics_frames(5)
	assert_eq(_residents.get_active().size(), 0)


func test_light_hit_staggers() -> void:
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	var before := one.global_position
	one.take_hit(before + Vector3(0, 0, 1), 0.3)
	assert_eq(one.state, Resident.State.STAGGER)
	await wait_seconds(0.5)
	assert_lt(one.global_position.z, before.z - 0.2)
	assert_false(one.is_down())
	await wait_seconds(0.5)
	assert_ne(one.state, Resident.State.STAGGER)


func test_hard_hit_knocks_over_and_everybody_gets_up() -> void:
	for i in 4:
		var one: Resident = await _get_one(Vector3(8, 0, 9))
		one.take_hit(one.global_position + Vector3(1, 0, 0).rotated(Vector3.UP, i * 1.5), 1.0)
		assert_eq(one.state, Resident.State.FALL)
		await _wait_for(one, Resident.State.LIE)
		assert_eq(one.collision_layer, 0)
		var head: Node3D = one.get_node("Visual/Hips/Spine/Head")
		assert_lt(head.global_position.y, 0.6, "lies flat")
		assert_gt(head.global_position.y, 0.0)
		await wait_until(func() -> bool: return not one.is_down(), 6.0)
		assert_false(one.is_down())
		await wait_seconds(0.3)
		assert_gt(head.global_position.y, 1.2, "stands again")
		assert_eq(one.collision_layer, PhysicsLayers.CHARACTERS)
		var at := one.global_position
		await wait_seconds(5.0)
		assert_gt(one.global_position.distance_to(at), 1.0, "walks off")


func test_three_light_hits_knock_over() -> void:
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	for i in 3:
		one.take_hit(one.global_position + Vector3(0, 0, 1), 0.2)
		await wait_seconds(0.2)
	assert_true(one.is_down())


func test_push_back_hurts_the_player_once() -> void:
	_residents.data.push_chance = 1.0
	_player.global_position = Vector3(8, 0, 10)
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	watch_signals(EventBus)
	for i in 2:
		one.take_hit(_player.global_position, 0.1)
		await wait_seconds(1.6)
	assert_signal_emit_count(EventBus, "player_hurt", 1)
	assert_eq(get_signal_parameters(EventBus, "player_hurt")[1], &"punch")


func test_bystanders_walk_away() -> void:
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	var other := _residents._take()
	other.appear(Vector3(8, 0, 14), 0, 0)
	other.appear(Vector3(8, 0, 14), _residents.network.get_nearest(Vector3(8, 0, 14))[0], _residents.network.get_nearest(Vector3(8, 0, 14))[1])
	one.take_hit(one.global_position + Vector3(0, 0, -1), 1.0)
	assert_false(other.is_calm())
	var distance := other.global_position.distance_to(Vector3(8, 0, 9))
	await wait_seconds(4.0)
	assert_gt(other.global_position.distance_to(Vector3(8, 0, 9)), distance + 2.0)


func test_a_wall_stops_a_fall() -> void:
	_add_box(Vector3(8, 1, 7.6), Vector3(6, 2, 0.4), PhysicsLayers.WORLD)
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	one.take_hit(one.global_position + Vector3(0, 0, 1), 1.5)
	await _wait_for(one, Resident.State.LIE)
	assert_gt(one.global_position.z, 8.5, "the head does not stick in the wall")


func test_greeting() -> void:
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.global_position = Vector3(8, 0.1, 10.4)
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	one._set_state(Resident.State.STAND, 20.0)
	var zone: Interactable = _residents.get_node("Greeting")
	await wait_seconds(0.3)
	assert_true(zone.enabled)
	assert_eq(_player._current_interactable, zone)
	zone.interact(_player)
	var speech: Label3D = one.get_node("Speech")
	assert_true(speech.visible)
	assert_false(speech.text.is_empty())


func test_missions_go_before_a_greeting() -> void:
	_player.global_position = Vector3(8, 0.1, 10.4)
	var one: Resident = await _get_one(Vector3(8, 0, 9))
	one._set_state(Resident.State.STAND, 60.0)
	var zone: Interactable = _residents.get_node("Greeting")
	await wait_seconds(0.3)
	assert_true(zone.enabled)
	EventBus.blip_changed.emit(&"goal", Vector3(8, 0, 12), Color.WHITE)
	await wait_seconds(0.3)
	assert_false(zone.enabled)
	EventBus.blip_changed.emit(&"goal", Vector3.INF, Color.WHITE)
	await wait_seconds(0.3)
	assert_true(zone.enabled)
	var person: Person = PERSON.instantiate()
	person.setup({"id": "somebody"}, Transform3D(Basis.IDENTITY, Vector3(9.5, 0, 11)), "Iemand")
	add_child_autofree(person)
	await wait_seconds(0.3)
	assert_false(zone.enabled)


func test_car_never_bumps_and_nobody_stays_down() -> void:
	for speed: float in [7.0, 16.0, 28.0]:
		var one: Resident = await _get_one(Vector3(0, 0, 0))
		one._set_state(Resident.State.STAND, 60.0)
		var car := _add_car(Vector3(0.3, 0.05, speed * 1.4), speed)
		var highest := 0.0
		for i in 150:
			await wait_physics_frames(1)
			highest = maxf(highest, car.global_position.y)
		assert_lt(highest, 0.5, "car stays on the road")
		assert_gt(car.global_basis.y.y, 0.97)
		assert_lt(car.global_position.z, 0.0, "car is not stopped")
		car.queue_free()
		await wait_until(func() -> bool: return not one.is_down(), 8.0)
		assert_false(one.is_down())


func test_jumps_aside_for_a_car_in_time() -> void:
	_residents.data.reaction_seconds = 0.0
	var one: Resident = await _get_one(Vector3(0, 0, 0))
	one._set_state(Resident.State.STAND, 60.0)
	_add_car(Vector3(0.3, 0.05, 26), 14.0)
	var has_fallen := false
	for i in 150:
		await wait_physics_frames(1)
		has_fallen = has_fallen or one.is_down()
	assert_false(has_fallen)
	assert_gt(one.global_position.distance_to(Vector3.ZERO), 0.8)


func test_tumbles_when_a_car_is_too_fast() -> void:
	_residents.data.reaction_seconds = 100.0
	_residents.data.dodge_seconds = 0.0
	var one: Resident = await _get_one(Vector3(0, 0, 0))
	one._set_state(Resident.State.STAND, 60.0)
	_add_car(Vector3(0.3, 0.05, 26), 18.0)
	await _wait_for(one, Resident.State.FALL)
	await wait_until(func() -> bool: return not one.is_down(), 8.0)
	assert_false(one.is_down())
	assert_almost_eq(one.global_position.y, 0.0, 0.05)


func test_waits_for_a_car_before_crossing() -> void:
	var network := WalkNetwork.from_dictionary({
		"points": [0, 0, 80, 0, 160, 0], "activity": "555", "links": [0, 1, 1, 2], "crossings": [1]})
	_residents.network = network
	_residents.data.crowd = [0.0, 0.0]
	await wait_physics_frames(3)
	var one := _residents._take()
	one.appear(Vector3(7.9, 0, 0), 1, 2)
	_add_car(Vector3(12, 0.05, 25), 11.0)
	await wait_seconds(1.5)
	assert_lt(one.global_position.x, 9.0)
	await wait_seconds(8.0)
	assert_gt(one.global_position.x, 12.0)


func test_driver_gets_angry_and_walks_off() -> void:
	_player.global_position = Vector3(5, 0, 0)
	await _get_one(Vector3(40, 0, 40))
	EventBus.driver_left.emit(Vector3(3, 0, 4), 1.0)
	var driver: Resident = _residents.get_active()[-1]
	assert_almost_eq(driver.global_position.x, 3.0, 0.01)
	assert_eq(driver.state, Resident.State.ANGRY)
	assert_true((driver.get_node("Speech") as Label3D).visible)
	await wait_seconds(9.0)
	assert_gt(driver.global_position.distance_to(Vector3(3, 0, 4)), 3.0)


func test_named_people_cannot_be_hit() -> void:
	var person: Person = autofree(PERSON.instantiate())
	assert_false(person.has_method("take_hit"))


func test_script_time_per_step() -> void:
	await wait_physics_frames(60)
	for i in 8:
		_add_car(Vector3(-60 + i * 15, 0.05, 70), 12.0)
	await wait_physics_frames(20)
	_residents.set_physics_process(false)
	var total := 0
	var slowest := 0
	for i in 240:
		await wait_physics_frames(1)
		var started := Time.get_ticks_usec()
		_residents._physics_process(1.0 / 60.0)
		var used := Time.get_ticks_usec() - started
		total += used
		slowest = maxi(slowest, used)
	gut.p("%d residents: %.2f ms per step, slowest %.2f ms" % [
		_residents.get_active().size(), total / 240000.0, slowest / 1000.0])
	assert_lt(total / 240000.0, 3.0)
