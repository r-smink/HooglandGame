extends GutTest

const DATA_FOLDER: String = "res://vehicles/data"


func test_all_vehicle_data_is_valid() -> void:
	var files := DirAccess.get_files_at(DATA_FOLDER)
	assert_gt(files.size(), 0)
	for file in files:
		var data: VehicleData = load(DATA_FOLDER.path_join(file))
		assert_not_null(data, file)
		assert_false(data.display_name.is_empty(), file + " has a name")
		assert_gt(data.mass, 0.0, file + " mass")
		assert_gt(data.engine_force, 0.0, file + " engine force")
		assert_gt(data.top_speed_kmh, data.reverse_speed_kmh, file + " top speed")
		assert_gt(data.seats, 0, file + " seats")
