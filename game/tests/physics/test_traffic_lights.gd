extends GutTest
## Traffic lights: the times, the lamps, cars that wait and drive on, and the player who runs a red light.

const TICKS: int = 60
## Junctions with lights: the Bunschoterstraat at the Coelhorsterweg, which is nearest to the village,
## the Maatweg at the Hamseweg and the Rondweg Noord.
const JUNCTIONS: Array[Vector2] = [Vector2(-447.0, 624.0), Vector2(-155.0, 1941.0), Vector2(731.0, -870.0)]

var _player: Player
var _traffic: Traffic


func before_each() -> void:
	GameState.reset()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	_player.position = Vector3(0.0, 0.1, 40.0)
	add_child_autofree(_player)


## Two roads of 400 m that cross at the origin, with a stop line 8 m before the middle on all four sides.
## Lanes 0 and 2 drive east and west to the junction and are the main road, lanes 4 and 6 drive south and north.
## The odd lanes drive away from it.
func _create_crossing() -> LaneGraph:
	var lanes: Array = []
	var links: Array = []
	var ends: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for along: Vector2i in ends:
		var right := Vector2i(-along.y, along.x)
		var start: Vector2i = -along * 20000 + right * 175
		# Towards the junction, and away from it. The second one leaves the map.
		lanes.append([5, 50, 0, [links.size()], start.x, start.y, along.x * 19200, along.y * 19200])
		lanes.append([5, 50, 2, [], along.x * 800 + right.x * 175, along.y * 800 + right.y * 175, along.x * 19200, along.y * 19200])
		links.append([lanes.size() - 2, lanes.size() - 1, [], [], -along.x * 800 + right.x * 175,
				-along.y * 800 + right.y * 175, along.x * 1600, along.y * 1600])
	# The straight ways over the junction cross each other.
	for link in 4:
		links[link][3] = [2, 3] if link < 2 else [0, 1]
	var heads: Array = []
	for index in 4:
		var along := ends[index]
		var right := Vector2i(-along.y, along.x)
		var pole: Vector2i = -along * 900 + right * 500
		heads.append_array([index * 2, 19100, 0 if index < 2 else 1, pole.x, pole.y,
				roundi(atan2(along.x, along.y) * 1000.0), 0])
	return LaneGraph.from_dictionary({"lanes": lanes, "links": links, "signals": [[0, 0, [0, 1], heads]]})


func _add_traffic(graph: LaneGraph, car_count: int) -> void:
	_traffic = preload("res://traffic/traffic.tscn").instantiate()
	_traffic.player = _player
	_traffic.graph = graph
	_traffic.settings = _traffic.settings.duplicate()
	_traffic.settings.max_cars = car_count
	_traffic.settings.parked_share = 0.0
	add_child_autofree(_traffic)
	await wait_physics_frames(3)


func _add_car(lane: int, distance: float) -> TrafficCar:
	var type := _traffic.settings.types[1]
	var car := _traffic.create_car(type, type.colors[0])
	car.start_driving(_traffic.graph.get_way(lane), distance)
	_traffic.cars.append(car)
	return car


func _get_light(lane: int) -> TrafficSignal.Light:
	var way := _traffic.graph.get_way(lane)
	return way.light.get_light(way.phase, _traffic.light_time)


## Sets the clock of the lights to the moment that a lane has had a light for some seconds.
func _wait_for(lane: int, light: TrafficSignal.Light, seconds: float = 0.0) -> void:
	var way := _traffic.graph.get_way(lane)
	var time := 0.0
	while way.light.get_light(way.phase, time) == light:
		time += 0.25
	while way.light.get_light(way.phase, time) != light:
		time += 0.25
	_traffic.light_time = time + seconds


## Distance from the nose of a car to the stop line of its lane, negative past it.
static func _get_room(car: TrafficCar) -> float:
	return car.route[0].stop - car.place - car.half.z


## The lane that a car drives on, -1 when it left the map.
static func _get_lane(car: TrafficCar) -> int:
	return car.route[0].id if not car.route.is_empty() else -1


func test_real_lights_never_give_green_to_two_phases() -> void:
	var graph := LaneGraph.load_from()
	var settings: TrafficSettings = load("res://traffic/traffic_settings.tres")
	assert_gt(graph.signals.size(), 14)
	for item in graph.signals:
		item.setup(settings)
		var repeats := TrafficSignal.DAY_SECONDS / item.cycle
		assert_almost_eq(repeats, roundf(repeats), 0.001, "A whole number of cycles in a game day")
		assert_between(item.cycle, 30.0, 90.0)
		var green: PackedFloat32Array = []
		green.resize(item.kinds.size())
		var since_other: PackedFloat32Array = []
		since_other.resize(item.kinds.size())
		since_other.fill(INF)
		var time := 0.0
		while time < item.cycle * 2.0:
			var open := 0
			for phase in item.kinds.size():
				var light := item.get_light(phase, time)
				if item.kinds[phase] == TrafficSignal.WALK:
					assert_eq(light, TrafficSignal.Light.RED)
					continue
				open += 1 if light != TrafficSignal.Light.RED else 0
				green[phase] += 0.25 if light == TrafficSignal.Light.GREEN else 0.0
				if light == TrafficSignal.Light.GREEN and since_other[phase] < settings.clear_seconds - 0.3:
					fail_test("No clear time before phase %d at %s" % [phase, item.at])
				for other in item.kinds.size():
					if other != phase and light != TrafficSignal.Light.RED:
						since_other[other] = 0.0
			for phase in item.kinds.size():
				since_other[phase] += 0.25
			if open > 1:
				fail_test("Two phases are open at %s" % item.at)
				return
			time += 0.25
		for phase in item.kinds.size():
			if item.kinds[phase] != TrafficSignal.WALK:
				assert_gt(green[phase], 2.0 * 8.0, "Green in every cycle at %s" % item.at)
		for head in item.lanes.size():
			var way := graph.get_way(item.lanes[head])
			assert_eq(way.light, item)
			assert_between(way.stop, 2.0, way.length)


func test_the_same_clock_shows_the_same_lights() -> void:
	await _add_traffic(_create_crossing(), 0)
	GameState.extra["clock"] = 14.5
	await wait_physics_frames(2)
	assert_almost_eq(_traffic.light_time, 14.5 / 24.0 * TrafficSignal.DAY_SECONDS, 0.1)
	var first := _get_light(0)
	# A small step of the clock is followed without a jump.
	GameState.extra["clock"] = 14.5 + 1.0 / 120.0
	await wait_physics_frames(30)
	assert_almost_eq(_traffic.light_time, 14.5 / 24.0 * TrafficSignal.DAY_SECONDS + 0.5, 0.1)
	GameState.extra["clock"] = 2.0
	await wait_physics_frames(2)
	GameState.extra["clock"] = 14.5
	await wait_physics_frames(2)
	assert_eq(_get_light(0), first)


func test_lamps_switch_and_show_what_the_cars_get() -> void:
	await _add_traffic(_create_crossing(), 0)
	assert_eq(_traffic.lights.get_head_count(), 4)
	for light: TrafficSignal.Light in [TrafficSignal.Light.RED, TrafficSignal.Light.GREEN, TrafficSignal.Light.YELLOW]:
		_wait_for(0, light, 0.5)
		await wait_physics_frames(10)
		assert_eq(_traffic.lights.get_shown(0, 0), light)
		assert_eq(_traffic.lights.get_shown(0, 1), light, "The opposite direction has the same light")
		if light != TrafficSignal.Light.RED:
			assert_eq(_traffic.lights.get_shown(0, 2), TrafficSignal.Light.RED, "The crossing road waits")


func test_hides_the_baked_light_at_the_same_pole() -> void:
	await _add_traffic(_create_crossing(), 0)
	var chunks := Node3D.new()
	add_child_autofree(chunks)
	var chunk := Node3D.new()
	chunk.position = Vector3(-256.0, 0.0, -256.0)
	var cluster := PropCluster.new()
	cluster.name = "TrafficLight"
	cluster.prop_mesh = BoxMesh.new()
	# One at the pole of lane 0, one somewhere else.
	cluster.add_copy(Transform3D(Basis.IDENTITY, Vector3(256.0 - 9.0, 0.0, 256.0 + 5.0)))
	cluster.add_copy(Transform3D(Basis.IDENTITY, Vector3(100.0, 0.0, 100.0)))
	chunk.add_child(cluster)
	chunks.add_child(chunk)
	assert_eq(_traffic.lights.hide_props(chunks), 1)
	assert_eq(_traffic.lights.hide_props(chunks), 0, "Only once per chunk")


func test_stops_for_red_and_goes_on_green() -> void:
	await _add_traffic(_create_crossing(), 0)
	_wait_for(0, TrafficSignal.Light.RED, 1.0)
	var first := _add_car(0, 110.0)
	var second := _add_car(0, 95.0)
	var crossing := _add_car(4, 150.0)
	var red_left := 0.0
	while _get_light(0) == TrafficSignal.Light.RED and red_left < 60.0:
		await wait_physics_frames(15)
		red_left += 0.25
		assert_eq(_get_lane(first), 0)
		assert_gt(_get_room(first), -0.2, "Not over the line")
		if red_left > 12.0 and _get_light(0) == TrafficSignal.Light.RED:
			assert_true(first.is_held())
	assert_lt(first.speed, 1.5)
	assert_between(_get_room(first), -0.2, 1.6)
	assert_lt(second.speed, 1.5)
	assert_between(first.place - second.place, 5.0, 9.0)
	assert_ne(_get_lane(crossing), 4, "The other road had green and is over the junction")
	await wait_physics_frames(8 * TICKS)
	assert_ne(_get_lane(first), 0, "Drove on at green")
	assert_ne(_get_lane(second), 0)


func test_yellow_stops_who_can_and_lets_the_others_go() -> void:
	await _add_traffic(_create_crossing(), 0)
	_wait_for(0, TrafficSignal.Light.YELLOW)
	var close := _add_car(0, 180.0)
	var far := _add_car(2, 120.0)
	assert_gt(close.speed, 10.0)
	await wait_physics_frames(roundi(_traffic.settings.yellow_seconds * TICKS))
	assert_ne(_get_lane(close), 0, "Too close to stop, so it drove on")
	await wait_physics_frames(5 * TICKS)
	assert_eq(_get_lane(far), 2)
	assert_lt(far.speed, 0.1)
	assert_between(_get_room(far), 0.2, 1.6)


func test_a_queue_gets_away_in_one_green() -> void:
	await _add_traffic(_create_crossing(), 0)
	_wait_for(4, TrafficSignal.Light.RED, 1.0)
	var queue: Array[TrafficCar] = []
	for index in 5:
		queue.append(_add_car(4, 185.0 - index * 9.0))
		queue[-1].speed = 0.0
	var waited := 0.0
	while _get_light(4) != TrafficSignal.Light.GREEN and waited < 60.0:
		await wait_physics_frames(30)
		waited += 0.5
	for car in queue:
		assert_lt(car.speed, 1.5)
		assert_eq(_get_lane(car), 4)
	var green := _traffic.graph.get_way(4).light.get_green_seconds(1)
	await wait_physics_frames(roundi(green * TICKS))
	for car in queue:
		assert_ne(_get_lane(car), 4, "Away within the green time")


func test_is_red_for_and_the_player_who_runs_a_red_light() -> void:
	await _add_traffic(_create_crossing(), 0)
	_wait_for(0, TrafficSignal.Light.RED, 1.0)
	var east := Vector3(1.0, 0.0, 0.0)
	assert_true(_traffic.is_red_for(Vector3(-20.0, 0.0, 1.75), east))
	assert_true(_traffic.is_red_for(Vector3(-7.0, 0.0, 1.75), east), "Just past the line")
	assert_false(_traffic.is_red_for(Vector3(-20.0, 0.0, 1.75), -east), "Drives away from the junction")
	assert_false(_traffic.is_red_for(Vector3(-80.0, 0.0, 1.75), east), "Too far before the line")
	assert_false(_traffic.is_red_for(Vector3(30.0, 0.0, 1.75), east), "Over the junction")
	_wait_for(6, TrafficSignal.Light.GREEN, 1.0)
	assert_true(_traffic.is_red_for(Vector3(-20.0, 0.0, 1.75), east))
	assert_false(_traffic.is_red_for(Vector3(1.75, 0.0, 20.0), Vector3(0.0, 0.0, -1.0)), "The crossing road has green")
	_wait_for(0, TrafficSignal.Light.YELLOW)
	assert_false(_traffic.is_red_for(Vector3(-20.0, 0.0, 1.75), east))

	watch_signals(_traffic)
	var car := _add_car(0, 150.0)
	_player.position = car.global_position + Vector3(0.0, 0.1, 3.0)
	await wait_physics_frames(2)
	var taken := _traffic.steal(car)
	# Green: nothing happens.
	_wait_for(0, TrafficSignal.Light.GREEN)
	for step in 6 * TICKS:
		taken.linear_velocity = Vector3(14.0, taken.linear_velocity.y, 0.0)
		await get_tree().physics_frame
	assert_gt(taken.global_position.x, 10.0)
	assert_signal_not_emitted(_traffic, "ran_red_light")
	# Red, on the road that crosses.
	_wait_for(4, TrafficSignal.Light.RED, 1.0)
	taken.teleport(Transform3D(Basis(Vector3.UP, PI), Vector3(-1.75, 0.3, -40.0)))
	for step in 5 * TICKS:
		taken.linear_velocity = Vector3(0.0, taken.linear_velocity.y, 14.0)
		await get_tree().physics_frame
	assert_gt(taken.global_position.z, 0.0)
	assert_signal_emit_count(_traffic, "ran_red_light", 1)
	if get_signal_emit_count(_traffic, "ran_red_light") == 1:
		var at: Vector3 = get_signal_parameters(_traffic, "ran_red_light")[0]
		assert_lt(at.distance_to(Vector3(-1.75, 0.0, -9.0)), 0.5)


## Two minutes at real junctions with lights: nobody runs a red light, the queues get away and nobody stays stuck.
func test_two_minutes_at_a_real_junction(junction: Vector2 = use_parameters(JUNCTIONS)) -> void:
	_player.position = Vector3(junction.x + 25.0, 0.1, junction.y + 25.0)
	await _add_traffic(null, 24)
	_traffic.random.seed = 7
	await wait_physics_frames(3 * TICKS)
	var rooms: Dictionary[TrafficCar, float] = {}
	var ways: Dictionary[TrafficCar, LaneGraph.Way] = {}
	var still: Dictionary[TrafficCar, int] = {}
	var red_runs := 0
	var passed := 0
	var longest := 0
	var overlaps := 0
	var looks := 0
	var held := 0
	var used := 0
	var worst := 0
	_traffic.set_physics_process(false)
	for step in 120 * TICKS:
		await get_tree().physics_frame
		var start := Time.get_ticks_usec()
		_traffic._physics_process(1.0 / TICKS)
		var took := Time.get_ticks_usec() - start
		used += took
		worst = maxi(worst, took)
		for car in _traffic.cars:
			if car.state != TrafficCar.State.DRIVING or car.route.is_empty():
				continue
			var way := car.route[0]
			if way.light != null:
				var room := _get_room(car)
				if ways.get(car) == way and rooms[car] > -0.5 and room <= -0.5:
					passed += 1
					if way.light.get_light(way.phase, _traffic.light_time) == TrafficSignal.Light.RED and car.speed > 0.3:
						red_runs += 1
				rooms[car] = room
			ways[car] = way
		if step % TICKS != 0:
			continue
		for car in _traffic.cars:
			looks += 1
			held += 1 if car.is_held() else 0
			still[car] = still.get(car, 0) + 1 if car.speed < 0.3 else 0
			longest = maxi(longest, still[car])
			for other in _traffic.cars:
				if other != car and Traffic.are_touching(car, TrafficCar.get_half_size(car), other,
						TrafficCar.get_half_size(other), -0.1):
					overlaps += 1
	gut.p("%d cars passed a light, %d ran red, longest stop %d s, at a light %.0f%%, overlaps %.2f%%" % [
		passed, red_runs, longest, 100.0 * held / looks, 100.0 * overlaps / looks])
	gut.p("Script time: mean %.2f ms, worst %.2f ms per physics step" % [used / (120.0 * TICKS) / 1000.0, worst / 1000.0])
	assert_gt(passed, 4)
	assert_eq(red_runs, 0)
	assert_lt(longest, 75, "Nobody waits longer than one cycle and a bit")
	assert_gt(held, 0, "Somebody waited for a light")
	assert_lt(float(overlaps) / looks, 0.02)
	assert_lt(used / (120.0 * TICKS) / 1000.0, 1.5)
