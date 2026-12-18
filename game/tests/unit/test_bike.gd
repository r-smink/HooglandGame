extends GutTest
## The bike of the player on flat ground: owning it from the start, getting on and off, saving, breaking it and the
## repair at the door of Willem.

const TICKS: int = 60
const HERO: StringName = &"jorrit"
const HEROES: Array[StringName] = [&"jorrit", &"rick", &"wouter", &"jurn", &"kenn", &"colin", &"roy", &"mitch"]

var _player: Player
var _owner: BikeOwner
var _vehicles: Array[RaycastVehicle] = []
var _entered: Array[StringName] = []
var _messages: Array[String] = []
var _blips: Dictionary[StringName, Vector3] = {}


func before_each() -> void:
	GameState.reset()
	# The Waterschorpioen lies outside the ground of this test, the Sportlaan and the Zuivelhof do not.
	GameState.hero = HERO
	_entered.clear()
	_messages.clear()
	_blips.clear()
	_vehicles = []
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = Vector3(0, 0.1, 900)
	add_child_autofree(_player)
	_owner = _add_owner()
	EventBus.game_event.connect(_on_game_event)
	EventBus.message_requested.connect(_on_message)
	EventBus.blip_changed.connect(_on_blip)
	await wait_physics_frames(5)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.message_requested.disconnect(_on_message)
	EventBus.blip_changed.disconnect(_on_blip)
	for action: String in ["vehicle_accelerate", "vehicle_brake", "sprint", Bicycle.BELL_ACTION]:
		Input.action_release(action)
	GameState.reset()


func _add_owner() -> BikeOwner:
	var made: BikeOwner = (load("res://bike/bike_owner.tscn") as PackedScene).instantiate()
	made.player = _player
	made.vehicles = _vehicles
	add_child_autofree(made)
	made.get_repair().fade_seconds = 0.05
	made.get_repair().work_seconds = 0.3
	return made


## A new owner for another hero, as after choosing somebody else in a new game.
func _become(hero: StringName) -> void:
	var saved: Variant = GameState.extra.get(BikeOwner.SAVE_KEY)
	_owner.free()
	_vehicles.clear()
	GameState.reset()
	GameState.hero = hero
	if saved != null and hero == HERO:
		GameState.extra[BikeOwner.SAVE_KEY] = saved
	_owner = _add_owner()
	await _wait_seconds(1.5)


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"vehicle_entered":
		_entered.append(data["vehicle"])


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_blip(id: StringName, at: Vector3, _color: Color) -> void:
	_blips[id] = at


func _get_flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


## Stands the player in the bike corner of Willem.
func _go_to_repair() -> Interactable:
	var zone: Interactable = _owner.get_repair().get_node("%Zone")
	_player.global_position = zone.global_position + Vector3(0, -0.9, 0)
	await _wait_seconds(0.7)
	return zone


## The ground below something that lies alongside the front of a house, as seen from the start spot of the hero.
func _get_box(start: Transform3D, place: Transform3D, length: float, width: float) -> Rect2:
	var to_start := start.affine_inverse()
	var middle := to_start * place.origin
	var box := Rect2(Vector2(middle.x, middle.z), Vector2.ZERO)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var corner := to_start * (place * Vector3(x * width, 0, z * length))
			box = box.expand(Vector2(corner.x, corner.z))
	return box


func test_data_is_a_bike_without_fuel() -> void:
	var data: BicycleData = load("res://vehicles/data/bicycle.tres")
	assert_eq(data.type_id, &"bike")
	assert_eq(data.fuel_capacity, 0.0)
	assert_lt(data.mass, 130.0)
	assert_between(data.calm_speed_kmh, 16.0, 20.0)
	assert_between(data.sprint_speed_kmh, 28.0, 32.0)
	assert_lt(data.tired_speed_kmh, data.calm_speed_kmh * 0.6)
	assert_gt(data.sprint_effort, data.calm_effort * 3.0, "A sprint costs much more than a calm pace")
	assert_gt(data.mudguard_below, data.wheel_below)
	assert_gt(data.wheel_below, data.tyre_below)
	assert_gt(data.tyre_below, data.chain_below)


func test_meshes_are_built_once() -> void:
	var meshes := BicycleBuilder.build(Color.RED)
	for part: String in ["frame", "saddle", "mudguard", "fork", "wheel", "crank", "pedal", "chain"]:
		var mesh: ArrayMesh = meshes[part]
		assert_gt(mesh.get_faces().size(), 30, part)
	var frame: AABB = (meshes["frame"] as ArrayMesh).get_aabb()
	assert_lt(frame.size.x, 0.3, "A bike is narrow")
	var wheel: AABB = (meshes["wheel"] as ArrayMesh).get_aabb()
	assert_almost_eq(wheel.size.y, BicycleBuilder.WHEEL_RADIUS * 2.0, 0.02)
	assert_same(BicycleBuilder.build(Color.RED)["frame"], meshes["frame"])


func test_the_bike_is_there_from_the_start() -> void:
	await _wait_seconds(2.0)
	assert_not_null(_owner.bike)
	assert_eq(_owner.bike.data.type_id, &"bike")
	assert_true(_vehicles.has(_owner.bike), "Missions and traffic know the bike")
	var home := HomeManager.get_home_start(HERO).origin
	var at := _owner.bike.global_position
	assert_lt(_get_flat_distance(at, home), 10.0, "Near the front door")
	assert_gt(_get_flat_distance(at, home), 1.2, "Not on the doormat")
	assert_false(_owner.bike.freeze)
	assert_eq(_owner.bike.get_grounded_wheel_count(), 4)
	assert_lt(_blips[BikeOwner.BLIP].distance_to(at), 0.5, "On the minimap")
	assert_false(_owner.bike.is_damaged())
	assert_true(GameState.extra.has(BikeOwner.SAVE_KEY))
	assert_false(_blips.get(BikeRepair.BLIP, Vector3.INF).is_finite(), "No repair on the map for a whole bike")


func test_home_spots_are_free_of_the_car_and_the_scooter_for_every_hero() -> void:
	for hero in HEROES:
		GameState.hero = hero
		var start := HomeManager.get_home_start(hero)
		var taken: Array[Rect2] = [_get_box(start, HomeManager.get_home_parking(hero), 4.3, 1.9)]
		for index in ScooterOwner.HOME_SPOTS.size():
			taken.append(_get_box(
					start, ScooterOwner.get_home_place(index), ScooterOwner.PARKED_SIZE.z, ScooterOwner.PARKED_SIZE.x))
		# Where the hero stands, and where a visitor waits.
		taken.append(Rect2(-0.4, -0.4, 0.8, 0.8))
		var household := HomeManager.get_household(hero)
		if household != &"":
			var visitor := start.affine_inverse() * HomeManager.get_visitor_place(household).origin
			taken.append(Rect2(visitor.x - 0.4, visitor.z - 0.4, 0.8, 0.8))
		var spots: Array[Rect2] = []
		for index in BikeOwner.HOME_SPOTS.size():
			var place := BikeOwner.get_home_place(index)
			var spot := _get_box(start, place, BikeOwner.PARKED_SIZE.z, BikeOwner.PARKED_SIZE.x)
			assert_lt(_get_flat_distance(place.origin, start.origin), 12.0, "%s: spot %d is near the door" % [hero, index])
			for other in taken:
				assert_false(spot.grow(0.05).intersects(other), "%s: spot %d is free" % [hero, index])
			for other in spots:
				assert_false(spot.intersects(other), "%s: spot %d is its own place" % [hero, index])
			spots.append(spot)
	GameState.hero = HERO


func test_every_hero_gets_the_bike_at_the_own_home() -> void:
	for hero: StringName in [&"jurn", &"wouter", &"rick"]:
		await _become(hero)
		var home := HomeManager.get_home_start(hero).origin
		assert_between(_get_flat_distance(_owner.bike.global_position, home), 1.2, 10.0, str(hero))
		assert_gt(_get_flat_distance(_owner.bike.global_position, HomeManager.get_home_parking(hero).origin), 2.0, str(hero))
		assert_false(_owner.bike.freeze, str(hero))


func test_a_place_that_is_taken_is_skipped() -> void:
	var first := BikeOwner.get_home_place(0)
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2, 1.5)
	shape.shape = box
	block.add_child(shape)
	block.position = first.origin + Vector3.UP
	add_child_autofree(block)
	await _become(HERO)
	assert_gt(_get_flat_distance(_owner.bike.global_position, first.origin), 1.5)
	assert_lt(_get_flat_distance(_owner.bike.global_position, BikeOwner.get_home_place(1).origin), 0.5)


func test_getting_on_shows_the_hero_and_getting_off_hides_him() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	assert_eq(_player._current_prompt, "PROMPT_ENTER_BIKE")
	_player._current_interactable.interact(_player)
	assert_eq(_player.vehicle, bike)
	assert_true(bike.has_rider(), "The hero sits on the bike")
	assert_true(bike.get_node("%Lean").get_child(-1) is PersonVisual, "With the body of the hero")
	assert_eq(_entered, [&"bike"] as Array[StringName])
	assert_has(_messages, tr("BIKE_HINT"))
	await wait_process_frames(2)
	assert_eq(_blips[BikeOwner.BLIP], Vector3.INF, "No blip while riding")
	Input.action_press("vehicle_accelerate")
	await _wait_seconds(3.0)
	assert_between(bike.get_speed_kmh(), 10.0, 20.0)
	assert_true(bike.is_pedalling())
	assert_lt(_player.stamina.get_ratio(), 1.0, "Pedalling costs stamina")
	assert_gt(_player.stamina.get_ratio(), 0.9, "But not much")
	Input.action_release("vehicle_accelerate")
	Input.action_press("vehicle_brake")
	await _wait_seconds(0.8)
	Input.action_release("vehicle_brake")
	await _wait_seconds(1.5)
	assert_true(_player.exit_vehicle())
	assert_false(bike.has_rider())
	assert_null(_player.vehicle)
	assert_between(_get_flat_distance(_player.global_position, bike.global_position), 0.4, 2.0)
	await _wait_seconds(1.0)
	assert_true(_player.is_on_floor())
	assert_lt(bike.linear_velocity.length(), 0.3, "The parked bike stays put")
	_messages.clear()
	_player.enter_vehicle(bike)
	assert_does_not_have(_messages, tr("BIKE_HINT"), "The hint comes once")


func test_sprinting_with_the_sprint_key_empties_the_stamina() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	_player.enter_vehicle(bike)
	Input.action_press("vehicle_accelerate")
	Input.action_press("sprint")
	await _wait_seconds(6.0)
	assert_true(bike.is_sprinting())
	assert_gt(bike.get_speed_kmh(), 26.0)
	assert_between(_player.stamina.get_ratio(), 0.4, 0.75, "Six seconds of sprint")
	var was_tired := false
	var slowest := 100.0
	for i in 14 * TICKS:
		await get_tree().physics_frame
		was_tired = was_tired or bike.is_tired()
		if was_tired:
			slowest = minf(slowest, bike.get_speed_kmh())
	assert_true(was_tired, "The legs get empty")
	gut.p("With empty legs the bike slows down to %.0f km/h" % slowest)
	assert_lt(slowest, 14.0, "And the bike gets slow")
	Input.action_release("sprint")
	Input.action_release("vehicle_accelerate")
	await _wait_seconds(6.0)
	assert_false(bike.is_tired(), "Rolling gives the breath back")
	assert_gt(_player.stamina.get_ratio(), 0.5)


func test_a_rider_without_a_look_rides_with_the_plain_body_and_the_feet_on_the_pedals() -> void:
	var bike: Bicycle = (load("res://vehicles/bicycle.tscn") as PackedScene).instantiate()
	bike.position = Vector3(30, 0.3, 900)
	bike.reads_input = false
	add_child_autofree(bike)
	bike.seat_rider(&"jorrit", {})
	assert_true(bike.get_node("%Lean").get_child(-1) is PersonVisual, "the look of the hero comes from the people data")
	bike.seat_rider(&"nobody", {})
	var rider: Node = bike.get_node("%Lean").get_child(-1)
	assert_true(rider is Boone and not rider is PersonVisual)
	bike.has_driver = true
	bike.throttle = 1.0
	await _wait_seconds(4.0)
	var hips: Node3D = rider.get_node("Hips")
	assert_gt(hips.global_position.y, 0.85, "Sits on the saddle")
	for side: String in ["Right", "Left"]:
		var foot: Node3D = rider.get_node("Hips/Thigh%s/Shin%s/Foot%s" % [side, side, side])
		var pedal: Node3D = bike.get_node("%Pedal" + side)
		assert_lt(foot.global_position.distance_to(pedal.global_position), 0.2, "%s foot on its pedal" % side)
		var hand: Node3D = rider.get_node("Hips/Spine/Arm%s/Forearm%s" % [side, side])
		assert_between(hand.global_position.y, 0.95, 1.4, "%s elbow hangs between shoulder and handlebar" % side)
	var turned: float = (bike.get_node("%Crank") as Node3D).rotation.x
	await _wait_seconds(0.2)
	assert_ne((bike.get_node("%Crank") as Node3D).rotation.x, turned, "The legs turn")
	# At standstill the left foot goes down.
	bike.throttle = 0.0
	bike.brake = 1.0
	await _wait_seconds(1.0)
	bike.brake = 0.0
	await _wait_seconds(2.0)
	var left: Node3D = rider.get_node("Hips/ThighLeft/ShinLeft/FootLeft")
	assert_lt(left.global_position.y, 0.2, "Left foot on the ground")
	assert_gt(rad_to_deg(bike.get_lean()), 2.0, "Leaning on that foot")
	bike.remove_rider()
	assert_false(bike.has_rider())


func test_the_bell_rings_on_its_key() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	watch_signals(bike)
	var press := InputEventAction.new()
	press.action = Bicycle.BELL_ACTION
	press.pressed = true
	Input.parse_input_event(press)
	await wait_process_frames(3)
	assert_signal_not_emitted(bike, "bell_rung", "Nobody on the bike")
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	_player.enter_vehicle(bike)
	Input.parse_input_event(press)
	await wait_process_frames(3)
	assert_signal_emitted(bike, "bell_rung")


func test_a_bike_far_away_can_be_called_home_also_when_broken() -> void:
	await _wait_seconds(1.0)
	var zone: Interactable = _owner.get_node("%ReturnZone")
	assert_false(zone.enabled, "Nothing to bring back when it is at home")
	var home := _owner.bike.global_position
	_owner.bike.teleport(Transform3D(Basis.IDENTITY, Vector3(300, 0.3, 300)))
	_owner.bike.add_fault(Bicycle.CHAIN)
	await _wait_seconds(1.0)
	assert_true(zone.enabled)
	_player.global_position = zone.global_position + Vector3(0.5, -0.9, 0.5)
	await wait_physics_frames(5)
	assert_eq(_player._current_prompt, "PROMPT_BIKE_RETURN")
	_player._current_interactable.interact(_player)
	await _wait_seconds(1.5)
	assert_lt(_get_flat_distance(_owner.bike.global_position, home), 1.0)
	assert_false(zone.enabled)
	assert_has(_messages, tr("BIKE_RETURNED"))
	assert_true(_owner.bike.has_fault(Bicycle.CHAIN), "Bringing it home repairs nothing")


func test_a_bike_that_fell_out_of_the_world_comes_home() -> void:
	await _wait_seconds(1.0)
	var home := _owner.bike.global_position
	_owner.bike.teleport(Transform3D(Basis.IDENTITY, Vector3(100, -30, 100)))
	await _wait_seconds(1.5)
	assert_lt(_get_flat_distance(_owner.bike.global_position, home), 1.0)
	assert_gt(_owner.bike.global_position.y, -0.5)


func test_the_bike_waits_in_the_air_until_the_ground_is_loaded() -> void:
	# The home of Colin lies outside the ground of this test.
	await _become(&"colin")
	var home := HomeManager.get_home_start(&"colin").origin
	assert_true(_owner.bike.freeze)
	assert_lt(_get_flat_distance(_owner.bike.global_position, home), 10.0)
	assert_almost_eq(_owner.bike.global_position.y, 0.25, 0.01, "It does not fall")
	assert_false(_owner.bike.is_damaged())


func test_a_message_says_what_broke() -> void:
	await _wait_seconds(1.0)
	var texts: Dictionary[StringName, String] = {
		Bicycle.MUDGUARD: "spatbord", Bicycle.WHEEL: "voorwiel", Bicycle.TYRE: "band", Bicycle.CHAIN: "ketting"}
	for fault in Bicycle.FAULTS:
		_messages.clear()
		_owner.bike.add_fault(fault)
		assert_eq(_messages.size(), 1, str(fault))
		assert_string_contains(_messages[0], texts[fault])
		assert_string_contains(_messages[0], "Willem")
	await _wait_seconds(0.7)
	assert_lt(_blips[BikeRepair.BLIP].distance_to(_owner.get_repair().global_position), 0.5, "The repair is on the map")
	assert_true(_blips[BikeRepair.BLIP].distance_to(WorldPoints.resolve("door_tolsma").origin) < 3.0)


func test_a_broken_chain_never_traps_the_player() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	_player.global_position = bike.global_position + bike.global_basis.x * -1.2
	await wait_physics_frames(5)
	_player.enter_vehicle(bike)
	bike.add_fault(Bicycle.CHAIN)
	Input.action_press("vehicle_accelerate")
	await _wait_seconds(2.0)
	Input.action_release("vehicle_accelerate")
	assert_lt(bike.get_speed_kmh(), 1.0, "No pedalling")
	assert_true(_player.exit_vehicle(), "The player can step off and walk")
	assert_null(_player.vehicle)


func test_repair_prices_per_kind_of_damage() -> void:
	var bike := _owner.bike
	var data: BicycleData = bike.data
	assert_eq(BikeRepair.get_price(bike), 0.0, "Nothing to repair")
	bike.damage(5.0)
	assert_eq(BikeRepair.get_price(bike), data.repair_checkup, "Only scratches")
	bike.add_fault(Bicycle.MUDGUARD)
	assert_eq(BikeRepair.get_price(bike), data.repair_checkup + data.repair_mudguard)
	bike.add_fault(Bicycle.TYRE)
	assert_eq(BikeRepair.get_price(bike), data.repair_checkup + data.repair_mudguard + data.repair_tyre)
	bike.add_fault(Bicycle.WHEEL)
	bike.add_fault(Bicycle.CHAIN)
	var everything := data.repair_checkup + data.repair_mudguard + data.repair_tyre + data.repair_wheel + data.repair_chain
	assert_eq(BikeRepair.get_price(bike), everything)
	assert_between(everything, 20.0, 50.0, "Fair for somebody who starts with 50 euros")
	assert_gt(data.repair_wheel, data.repair_mudguard, "A bent wheel is more work than a mudguard")
	assert_between(data.fetch_fee, 2.0, 10.0)


func test_willem_repairs_a_bike_at_his_door() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	var repair := _owner.get_repair()
	assert_lt(_get_flat_distance(repair.global_position, WorldPoints.resolve("door_tolsma").origin), 0.1)
	var zone := await _go_to_repair()
	assert_lt(_get_flat_distance(zone.global_position, repair.global_position), 7.0, "The corner is beside his door")
	assert_false(zone.enabled, "A whole bike needs no repair")
	bike.teleport(Transform3D(Basis.IDENTITY, zone.global_position + Vector3(1.5, -0.6, 1.5)))
	bike.damage(50.0)
	await _wait_seconds(0.7)
	assert_eq(bike.faults, [Bicycle.MUDGUARD, Bicycle.WHEEL] as Array[StringName])
	var data: BicycleData = bike.data
	var price := data.repair_checkup + data.repair_mudguard + data.repair_wheel
	assert_false(repair.needs_fetching(bike))
	assert_eq(repair.get_total(bike), price)
	assert_eq(_player._current_prompt, tr("PROMPT_BIKE_REPAIR") % roundi(price))
	assert_string_contains(_player._current_prompt, "E - Fiets laten maken")
	var euros := GameState.get_euros()
	_messages.clear()
	_player._current_interactable.interact(_player)
	assert_true(repair.is_busy())
	assert_false(zone.enabled)
	assert_true((repair.get_node("%Sound") as AudioStreamPlayer3D).playing, "Tinkering is heard")
	assert_true((repair.get_node("%Dark") as ColorRect).visible, "Behind a dark screen")
	await _wait_seconds(1.0)
	assert_false(repair.is_busy())
	assert_false(bike.is_damaged())
	assert_eq(bike.condition, 100.0)
	assert_almost_eq(GameState.get_euros(), euros - price, 0.001)
	assert_has(_messages, tr("BIKE_WILLEM_1"))
	assert_lt(_get_flat_distance(bike.global_position, repair.global_position), 8.0, "The bike stands ready in the corner")
	assert_false((repair.get_node("%Dark") as ColorRect).visible, "The screen is clear again")
	assert_false(zone.enabled)
	assert_false(_blips[BikeRepair.BLIP].is_finite())


func test_willem_says_something_else_every_time() -> void:
	await _wait_seconds(1.0)
	await _go_to_repair()
	GameState.earn(500.0)
	var said: Array[String] = []
	for i in BikeRepair.LINES + 1:
		_messages.clear()
		_owner.bike.add_fault(Bicycle.MUDGUARD)
		assert_true(_owner.get_repair().start())
		await _wait_seconds(0.8)
		said.append(_messages[-1])
		assert_string_starts_with(_messages[-1], "Willem: ")
	for i in BikeRepair.LINES:
		assert_eq(said.count(said[i]), 2 if i == 0 else 1, said[i])
	assert_eq(said[BikeRepair.LINES], said[0], "After the last line the first comes again")


func test_willem_fetches_a_bike_that_is_far_away_for_a_fee() -> void:
	await _wait_seconds(1.0)
	var bike := _owner.bike
	var repair := _owner.get_repair()
	var data: BicycleData = bike.data
	bike.teleport(Transform3D(Basis.IDENTITY, Vector3(250, 0.3, -250)))
	bike.add_fault(Bicycle.CHAIN)
	await _go_to_repair()
	assert_true(repair.needs_fetching(bike))
	var price := data.repair_checkup + data.repair_chain + data.fetch_fee
	assert_eq(repair.get_total(bike), price)
	assert_eq(_player._current_prompt, tr("PROMPT_BIKE_REPAIR_FETCH") % roundi(price))
	var euros := GameState.get_euros()
	_player._current_interactable.interact(_player)
	assert_has(_messages, tr("BIKE_REPAIR_FETCHING"))
	await _wait_seconds(1.5)
	assert_false(bike.is_damaged())
	assert_almost_eq(GameState.get_euros(), euros - price, 0.001)
	assert_lt(_get_flat_distance(bike.global_position, repair.global_position), 8.0, "The bike was brought to the corner")
	assert_false(bike.freeze)
	assert_eq(bike.get_grounded_wheel_count(), 4)


func test_without_money_willem_waits() -> void:
	await _wait_seconds(1.0)
	GameState.pay(GameState.get_euros())
	_owner.bike.add_fault(Bicycle.TYRE)
	await _go_to_repair()
	_messages.clear()
	assert_false(_owner.get_repair().start())
	assert_true(_owner.bike.has_fault(Bicycle.TYRE))
	assert_eq(_messages.size(), 1)
	assert_string_contains(_messages[0], "Willem")
	assert_string_contains(_messages[0], "euro")
	assert_false(_owner.get_repair().is_busy())


func test_jurn_repairs_his_own_bike_for_free() -> void:
	await _become(&"jurn")
	var bike := _owner.bike
	var repair := _owner.get_repair()
	assert_true(BikeRepair.is_own_work())
	bike.damage(95.0)
	assert_eq(bike.faults, Bicycle.FAULTS)
	assert_eq(BikeRepair.get_price(bike), 0.0)
	assert_eq(repair.get_total(bike), 0.0)
	await _go_to_repair()
	assert_false(repair.needs_fetching(bike), "His bike stands at his own door")
	assert_eq(_player._current_prompt, tr("PROMPT_BIKE_REPAIR_OWN"))
	GameState.pay(GameState.get_euros())
	_messages.clear()
	_player._current_interactable.interact(_player)
	assert_true(repair.is_busy())
	assert_false((repair.get_node("%Dark") as ColorRect).visible, "He is seen to work himself")
	assert_has(_messages, tr("BIKE_REPAIR_OWN_START"))
	await _wait_seconds(1.0)
	assert_false(bike.is_damaged())
	assert_eq(GameState.get_euros(), 0.0)
	assert_has(_messages, tr("BIKE_REPAIR_OWN_DONE"))
	assert_string_contains(tr("BIKE_REPAIR_OWN_DONE"), "Je draait hem zelf weer recht")
	# What broke tells him to do it himself.
	_messages.clear()
	bike.add_fault(Bicycle.TYRE)
	assert_string_contains(_messages[0], tr("BIKE_REPAIR_HINT_OWN"))


func test_the_bike_corner_has_a_stand_a_toolbox_and_an_old_bike() -> void:
	var repair := _owner.get_repair()
	var props: Node3D = repair.get_node("%Props")
	assert_gt(props.get_child_count(), 12)
	assert_gt((repair.get_node("%Solid") as StaticBody3D).get_child_count(), 2, "The big things are solid")
	var door := WorldPoints.resolve("door_tolsma").origin
	for child in props.get_children():
		var at := (child as Node3D).global_position
		assert_between(_get_flat_distance(at, door), 2.5, 9.0, "%s stands beside the door, not in front of it" % child.name)
	# Clear of where the car and the scooter of Jurn stand, and of the bike itself.
	GameState.hero = &"jurn"
	var old_bike := repair.global_transform * BikeRepair.OLD_BIKE
	assert_gt(_get_flat_distance(old_bike, HomeManager.get_home_parking(&"jurn").origin), 4.0)
	assert_gt(_get_flat_distance(old_bike, ScooterOwner.get_home_place(0).origin), 1.5)
	assert_gt(_get_flat_distance(old_bike, BikeOwner.get_home_place(0).origin), 4.0)
	GameState.hero = HERO


func test_saving_and_loading_keeps_place_and_damage() -> void:
	await _wait_seconds(1.0)
	_owner.bike.teleport(Transform3D(Basis(Vector3.UP, 1.2), Vector3(120, 0.3, 640)))
	_owner.bike.damage(48.0)
	_owner.bike.pull_side = -1.0
	_owner.repairs = 3
	await _wait_seconds(1.0)
	# Through text, like a real saved game.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_owner.free()
	assert_eq(_vehicles.size(), 1)
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	_messages.clear()
	_owner = _add_owner()
	await _wait_seconds(1.0)
	var bike := _owner.bike
	assert_lt(_get_flat_distance(bike.global_position, Vector3(120, 0, 640)), 0.5)
	assert_almost_eq(bike.global_rotation.y, 1.2, 0.05)
	assert_almost_eq(bike.condition, 52.0, 0.2)
	assert_eq(bike.faults, [Bicycle.MUDGUARD, Bicycle.WHEEL] as Array[StringName])
	assert_eq(bike.pull_side, -1.0)
	assert_eq(_owner.repairs, 3)
	assert_eq(_messages.size(), 0, "Loading tells nothing again")
	assert_null(_player.vehicle)


func test_a_game_saved_on_the_bike_goes_on_in_the_saddle() -> void:
	await _wait_seconds(1.0)
	_owner.bike.teleport(Transform3D(Basis.IDENTITY, Vector3(-40, 0.3, 500)))
	_player.global_position = Vector3(-41, 0.1, 500)
	await _wait_seconds(0.6)
	_player.enter_vehicle(_owner.bike)
	await _wait_seconds(1.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	_player.leave_vehicle()
	_owner.free()
	_vehicles.clear()
	GameState.reset()
	GameState.from_dictionary(saved)
	_player.global_position = Vector3(-40, 0.2, 500)
	_owner = _add_owner()
	await _wait_seconds(1.0)
	assert_eq(_player.vehicle, _owner.bike)
	assert_true(_owner.bike.has_rider())


func test_a_damaged_save_gives_a_whole_bike_at_home() -> void:
	GameState.extra[BikeOwner.SAVE_KEY] = {"position": [1, "x"], "yaw": "north", "faults": 7}
	await _become(HERO)
	assert_lt(_get_flat_distance(_owner.bike.global_position, HomeManager.get_home_start(HERO).origin), 10.0)
	assert_false(_owner.bike.is_damaged())
	GameState.extra[BikeOwner.SAVE_KEY] = {
		"position": [5, 0, 600], "yaw": 0, "condition": 500, "faults": ["tyre", "rocket", 3, "tyre"]}
	await _become(HERO)
	assert_eq(_owner.bike.condition, 100.0)
	assert_eq(_owner.bike.faults, [Bicycle.TYRE] as Array[StringName])


func test_rough_ground_is_far_from_every_road() -> void:
	var ground := BikeGround.new()
	ground.add_road(Vector2(0, 0), Vector2(100, 0))
	assert_false(ground.is_rough(Vector3(50, 0, 0)))
	assert_false(ground.is_rough(Vector3(50, 0, 30)), "A yard between the houses")
	assert_true(ground.is_rough(Vector3(50, 0, 60)))
	assert_true(ground.is_rough(Vector3(-200, 0, 300)))
	assert_false(ground.is_rough(Vector3(120, 0, -3)), "Just past the end")
	assert_true(ground.is_rough(Vector3(150, 0, 0)))


func test_the_streets_of_the_village_are_not_rough() -> void:
	var start := Time.get_ticks_msec()
	var ground := BikeGround.load_from()
	gut.p("Streets for the rough ground loaded in %d ms" % (Time.get_ticks_msec() - start))
	if ground == null:
		pending("No generated world")
		return
	assert_false(ground.is_rough(WorldPoints.resolve("door_tolsma").origin), "At the door of Willem")
	assert_false(ground.is_rough(HomeManager.get_home_start(&"jorrit").origin))
	assert_true(ground.is_rough(WorldPoints.resolve("field_maize").origin), "A field")
	assert_null(BikeGround.load_from("res://nothing.json"))


func test_all_texts_are_translated() -> void:
	var keys: Array[String] = [
		"PROMPT_ENTER_BIKE", "PROMPT_BIKE_RETURN", "BIKE_RETURNED", "BIKE_HINT", "BIKE_REPAIR_HINT", "BIKE_REPAIR_HINT_OWN",
		"PROMPT_BIKE_REPAIR", "PROMPT_BIKE_REPAIR_FETCH", "PROMPT_BIKE_REPAIR_OWN", "BIKE_REPAIR_NO_MONEY",
		"BIKE_REPAIR_START", "BIKE_REPAIR_FETCHING", "BIKE_REPAIR_OWN_START", "BIKE_REPAIR_OWN_DONE", "BIKE_REPAIR_SIGN"]
	for fault in Bicycle.FAULTS:
		keys.append("BIKE_BROKE_" + String(fault).to_upper())
	for i in BikeRepair.LINES:
		keys.append("BIKE_WILLEM_%d" % (i + 1))
	for key in keys:
		assert_ne(tr(key), key, key)
		assert_false(tr(key).contains("\u2013") or tr(key).contains("\u2014"), key)
