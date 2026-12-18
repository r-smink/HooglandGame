extends GutTest
## The route over the roads to the waypoint of the phone: the search, a new route after leaving it, arrival and
## the waypoint in a saved game.

const FROM := Vector2(473.9, -333.4)
const TO := Vector2(-128.7, 327.6)

static var _graph: LaneGraph = null

var _player: Player
var _navigation: Navigation
var _messages: Array[String] = []
var _blips: Dictionary[StringName, Vector3] = {}


func before_each() -> void:
	GameState.reset()
	_messages.clear()
	_blips.clear()
	if _graph == null:
		_graph = LaneGraph.load_from()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = preload("res://player/player.tscn").instantiate()
	add_child_autofree(_player)
	_place_player(FROM)
	_navigation = Navigation.new()
	_navigation.player = _player
	_navigation.graph = _graph
	add_child_autofree(_navigation)
	# The test decides when the navigation looks.
	_navigation.set_process(false)
	EventBus.message_requested.connect(_on_message)
	EventBus.blip_changed.connect(_on_blip_changed)
	await wait_physics_frames(2)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	EventBus.blip_changed.disconnect(_on_blip_changed)
	GameState.reset()


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_blip_changed(id: StringName, at: Vector3, _color: Color) -> void:
	if at.is_finite():
		_blips[id] = at
	else:
		_blips.erase(id)


func _place_player(at: Vector2) -> void:
	_player.global_position = Vector3(at.x, 0.1, at.y)


func _get_length(points: PackedVector3Array) -> float:
	var meters := 0.0
	for i in range(1, points.size()):
		meters += points[i].distance_to(points[i - 1])
	return meters


## Meters from a position to the nearest lane.
func _get_lane_distance(at: Vector2) -> float:
	var best := INF
	for lane in _graph.get_lanes_near(at, 30.0):
		var way := _graph.get_way(lane)
		var spot := way.sample(way.project(at))
		best = minf(best, Vector2(spot.x, spot.y).distance_to(at))
	return best


func test_route_follows_the_roads() -> void:
	var route := NavRoute.new(_graph)
	assert_true(route.find_now(FROM, TO), "There is a way through the village")
	assert_gt(route.points.size(), 10)
	assert_almost_eq(route.points[0], FROM, Vector2.ONE * 0.01)
	assert_almost_eq(route.points[-1], TO, Vector2.ONE * 0.01)
	var straight := FROM.distance_to(TO)
	var meters := 0.0
	var longest_step := 0.0
	var on_lane := 0
	for i in range(1, route.points.size()):
		var step := route.points[i].distance_to(route.points[i - 1])
		meters += step
		longest_step = maxf(longest_step, step)
		if i < route.points.size() - 1 and _get_lane_distance(route.points[i]) < 0.5:
			on_lane += 1
	assert_almost_eq(route.length, meters, 0.5, "The length is the sum of the steps")
	assert_gt(route.length, straight, "Roads are longer than a straight line")
	assert_lt(route.length, straight * 1.8, "Not much longer than sensible")
	# Lanes are straight between their points, links over a junction are short.
	assert_lt(longest_step, 400.0, "No jumps through the houses")
	assert_gt(float(on_lane) / route.points.size(), 0.6, "Most points lie on a lane, the others on a link")
	for i in range(1, route.points.size() - 1):
		if _get_lane_distance(route.points[i]) > 25.0:
			fail_test("Point %d is far from every road: %s" % [i, route.points[i]])
			break


func test_route_for_a_car_follows_the_lanes() -> void:
	var walker := NavRoute.new(_graph)
	var car := NavRoute.new(_graph)
	assert_true(walker.find_now(FROM, TO, true))
	assert_true(car.find_now(FROM, TO, false), "A car gets there too")
	assert_gt(car.length, FROM.distance_to(TO))
	assert_lt(walker.length, car.length + 30.0, "Ignoring one-way never makes the way much longer")
	var back := NavRoute.new(_graph)
	assert_true(back.find_now(TO, FROM), "And back again")
	assert_almost_eq(back.length, walker.length, walker.length * 0.15)


func test_short_route_on_one_road() -> void:
	var way := _graph.get_way(_graph.get_lanes_near(FROM, 120.0)[0])
	var from := way.sample(way.length * 0.2)
	var to := way.sample(way.length * 0.8)
	var route := NavRoute.new(_graph)
	assert_true(route.find_now(Vector2(from.x, from.y), Vector2(to.x, to.y)))
	assert_almost_eq(route.length, way.length * 0.6, 1.0, "Straight along the lane")
	assert_true(route.find_now(Vector2(to.x, to.y), Vector2(from.x, from.y)), "And against it, on foot")
	assert_lt(route.length, way.length * 0.6 + 25.0)


func test_waypoint_gives_a_route() -> void:
	watch_signals(_navigation)
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	_navigation.update(0.25)
	_navigation.find_now()
	assert_signal_emitted(_navigation, "route_changed")
	assert_true(_navigation.has_route())
	var route := _navigation.get_route()
	assert_lt(route[0].distance_to(Vector3(FROM.x, 0.0, FROM.y)), 1.0, "The line starts at the hero")
	assert_lt(route[-1].distance_to(Vector3(TO.x, 0.0, TO.y)), 0.2, "And ends on the waypoint")
	assert_almost_eq(_navigation.get_distance(), _get_length(route), 1.0)
	assert_true(_blips.has(Navigation.BLIP), "A mark on the minimap")
	assert_lt(_blips[Navigation.BLIP].distance_to(Vector3(TO.x, 0.0, TO.y)), 0.2)


func test_distance_counts_down_along_the_route() -> void:
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	_navigation.update(0.25)
	_navigation.find_now()
	var whole := _navigation.get_distance()
	var route := _navigation.get_route()
	var spot := route[mini(8, route.size() - 2)]
	_place_player(Vector2(spot.x, spot.z))
	_navigation.update(0.25)
	assert_lt(_navigation.get_distance(), whole - 1.0, "Less is left")
	assert_lt(_navigation.get_route().size(), route.size(), "The part behind the hero is gone")
	assert_almost_eq(_navigation.get_distance(), _get_length(_navigation.get_route()), 1.0)


func test_new_route_after_leaving_it() -> void:
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	_navigation.update(0.25)
	_navigation.find_now()
	var first := _navigation.get_route()
	watch_signals(_navigation)
	# A side street, far from the line.
	var elsewhere := Vector2(-35.98, -19.76)
	_place_player(elsewhere)
	for i in 4:
		_navigation.update(1.0)
	_navigation.find_now()
	assert_signal_emitted(_navigation, "route_changed", "A new route")
	var second := _navigation.get_route()
	assert_true(_navigation.has_route())
	assert_lt(second[0].distance_to(Vector3(elsewhere.x, 0.0, elsewhere.y)), 1.0, "It starts where the hero is now")
	assert_lt(second[-1].distance_to(Vector3(TO.x, 0.0, TO.y)), 0.2)
	assert_ne(first.size(), second.size())


func test_arrival_clears_the_waypoint() -> void:
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	_navigation.update(0.25)
	_navigation.find_now()
	_place_player(TO + Vector2(_navigation.settings.arrive_radius + 6.0, 0.0))
	_navigation.update(0.25)
	assert_true(PhoneState.has_waypoint(), "Not there yet")
	_place_player(TO + Vector2(_navigation.settings.arrive_radius - 2.0, 0.0))
	_navigation.update(0.25)
	assert_false(PhoneState.has_waypoint(), "The waypoint is gone")
	assert_false(_navigation.has_route())
	assert_eq(_navigation.get_distance(), 0.0)
	assert_false(_blips.has(Navigation.BLIP), "And so is its mark")
	assert_eq(_messages, [tr("NAV_ARRIVED")] as Array[String])


func test_switched_off_keeps_the_waypoint() -> void:
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	_navigation.update(0.25)
	_navigation.find_now()
	Navigation.set_on(false)
	_navigation.update(0.25)
	assert_false(_navigation.has_route(), "No line")
	assert_true(PhoneState.has_waypoint())
	assert_true(_blips.has(Navigation.BLIP))
	assert_almost_eq(_navigation.get_distance(), FROM.distance_to(TO), 1.0, "The distance in a straight line")
	Navigation.set_on(true)
	_navigation.update(0.25)
	_navigation.find_now()
	assert_true(_navigation.has_route(), "On again")


func test_waypoint_survives_save_and_load() -> void:
	PhoneState.set_waypoint(Vector3(TO.x, 0.0, TO.y))
	Navigation.set_on(false)
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.to_dictionary()))
	GameState.reset()
	_navigation.update(0.25)
	assert_false(PhoneState.has_waypoint())
	assert_false(_blips.has(Navigation.BLIP))
	GameState.from_dictionary(saved)
	assert_true(PhoneState.has_waypoint(), "The waypoint is in the saved game")
	assert_lt(PhoneState.get_waypoint().distance_to(Vector3(TO.x, 0.0, TO.y)), 0.2)
	assert_false(Navigation.is_on(), "And so is the switch")
	Navigation.set_on(true)
	# No event after loading: the navigation sees it by itself.
	_navigation.update(0.25)
	_navigation.find_now()
	assert_true(_blips.has(Navigation.BLIP))
	assert_true(_navigation.has_route())


func test_distance_as_text() -> void:
	assert_eq(Navigation.format_distance(42.4), "42 m")
	assert_eq(Navigation.format_distance(347.0), "350 m")
	assert_eq(Navigation.format_distance(1249.0), "1,2 km")
