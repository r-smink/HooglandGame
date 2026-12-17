extends GutTest
## Checks the lanes, the car types and the parked cars.

static var _graph: LaneGraph


func before_all() -> void:
	_graph = LaneGraph.load_from()


func after_all() -> void:
	_graph = null


func _get_settings() -> TrafficSettings:
	return load("res://traffic/traffic_settings.tres")


func test_every_lane_goes_on_or_leaves_the_map() -> void:
	assert_gt(_graph.lane_count, 1000)
	for id in _graph.lane_count:
		var way := _graph.get_way(id)
		if way.next.is_empty() and way.flags & LaneGraph.EXIT == 0:
			fail_test("Lane %d ends" % id)
			return
		for link_id in way.next:
			var link := _graph.get_way(link_id)
			var after := _graph.get_way(link.next[0])
			if link.points[0].distance_to(way.points[-1]) > 0.3 or link.points[-1].distance_to(after.points[0]) > 0.3:
				fail_test("Link %d does not fit on lane %d" % [link_id, id])
				return
	pass_test("All lanes go on")


func test_way_samples_and_projects() -> void:
	var graph := LaneGraph.from_dictionary({
		"lanes": [[5, 36, 0, [], 0, 0, 10000, 0, 0, 5000]], "links": []})
	var way := graph.get_way(0)
	assert_almost_eq(way.length, 150.0, 0.01)
	assert_eq(way.sample(120.0), Vector4(100.0, 20.0, 0.0, 1.0))
	assert_almost_eq(way.sample(-2.0).x, -2.0, 0.001)
	assert_almost_eq(way.sample(152.0).y, 52.0, 0.001)
	assert_almost_eq(way.project(Vector2(50.0, 3.0)), 50.0, 0.001)
	assert_lt(way.get_limit(100.0), 4.0, "Slow in the corner")
	assert_almost_eq(way.get_limit(10.0), 10.0, 0.01)
	assert_has(graph.get_lanes_near(Vector2(60.0, 10.0), 20.0), 0)
	assert_eq(graph.get_lanes_near(Vector2(600.0, 10.0), 20.0).size(), 0)


func test_five_types_with_meshes_and_colors() -> void:
	var types := _get_settings().types
	assert_eq(types.size(), 5)
	for type in types:
		assert_eq(type.vehicle.type_id, &"car", type.id)
		assert_gt(type.colors.size(), 3, type.id)
		for part: String in ["drive", "body", "parked", "far", "wheel"]:
			var mesh := type.get_mesh(part)
			assert_not_null(mesh, "%s %s" % [type.id, part])
			assert_lte(mesh.get_surface_count(), 2)
		var size := type.get_mesh("parked").get_aabb().size
		assert_almost_eq(size.x, type.get_size().x, 0.35, type.id)
		assert_almost_eq(size.y, type.get_size().y, 0.1, type.id)
		assert_almost_eq(size.z, type.get_size().z, 0.25, type.id)


func test_density_has_a_value_for_every_kind_of_road() -> void:
	assert_eq(_get_settings().density.size(), 7)


func test_parked_cars_are_always_the_same() -> void:
	var seen: Array[Array] = []
	for attempt in 2:
		var traffic: Traffic = preload("res://traffic/traffic.tscn").instantiate()
		traffic.graph = _graph
		add_child_autofree(traffic)
		var cars: Array = []
		var occupied := 0
		for number in 400:
			cars.append([traffic.parked.is_occupied(number), traffic.parked.get_type_index(number), traffic.parked.get_paint(number)])
			occupied += 1 if traffic.parked.is_occupied(number) else 0
		seen.append(cars)
		assert_between(occupied / 400.0, 0.5, 0.75)
	assert_eq(seen[0], seen[1])


func test_boxes_touch() -> void:
	var a := Node3D.new()
	var b := Node3D.new()
	add_child_autofree(a)
	add_child_autofree(b)
	var half := Vector2(1.0, 2.0)
	b.position = Vector3(2.5, 0.0, 0.0)
	assert_false(Traffic.are_touching(a, half, b, half, 0.0))
	assert_true(Traffic.are_touching(a, half, b, half, 0.6))
	b.rotation.y = PI / 2.0
	assert_true(Traffic.are_touching(a, half, b, half, 0.0))


func test_prompt_is_translated() -> void:
	assert_ne(tr("PROMPT_STEAL_CAR"), "PROMPT_STEAL_CAR")
