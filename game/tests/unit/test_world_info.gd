extends GutTest


func _create_info() -> WorldInfo:
	return WorldInfo.from_dictionary({
		"bounds": [-300, -200, 500, 250],
		"chunks": [[-1, 0], [0, 0]],
		"minimap": {"bounds": [-256, 0, 256, 256]},
		"places": [{"name": "Kerk", "x": 10, "z": -20, "yaw": 1.5}],
	})


func test_reads_all_fields() -> void:
	var info := _create_info()
	assert_eq(info.bounds, Rect2(-300, -200, 800, 450))
	assert_eq(info.minimap_bounds, Rect2(-256, 0, 512, 256))
	assert_true(info.chunks.has(Vector2i(-1, 0)))
	assert_eq(info.places[0].name, "Kerk")
	assert_eq(info.places[0].position, Vector3(10, 0, -20))
	assert_eq(info.get_chunk_area(), Rect2(-256, 0, 512, 256))


func test_chunk_math_with_negative_positions() -> void:
	assert_eq(WorldInfo.get_chunk_at(Vector3(-0.1, 0, 256)), Vector2i(-1, 1))
	assert_eq(WorldInfo.get_chunk_distance(Vector2i(0, 0), Vector3(10, 5, 10)), 0.0)
	assert_almost_eq(WorldInfo.get_chunk_distance(Vector2i(0, 0), Vector3(-30, 0, -40)), 50.0, 0.001)


func test_missing_file_gives_null() -> void:
	assert_null(WorldInfo.load_from("res://does_not_exist.json"))
