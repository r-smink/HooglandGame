extends GutTest
## Streams small test chunks from the user folder.

const FOLDER: String = "user://test_world"
const GRID: int = 8

var _streamer: WorldStreamer
var _target: Node3D


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var root := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(256, 1, 256)
	shape.shape = box
	shape.position = Vector3(128, -0.5, 128)
	root.add_child(shape)
	shape.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	for x in GRID:
		for y in GRID:
			ResourceSaver.save(scene, FOLDER.path_join("chunk_%d_%d.scn" % [x, y]))


func after_all() -> void:
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


func before_each() -> void:
	var chunks := []
	for x in GRID:
		for y in GRID:
			chunks.append([x, y])
	_streamer = WorldStreamer.new()
	_streamer.load_radius = 400.0
	_streamer.unload_radius = 500.0
	_streamer.setup(WorldInfo.from_dictionary({"bounds": [0, 0, 2048, 2048], "chunks": chunks}), FOLDER)
	_target = Node3D.new()
	add_child_autofree(_target)
	add_child_autofree(_streamer)


func test_load_around_gives_ground() -> void:
	watch_signals(_streamer)
	var spot := Vector3(700, 0, 700)
	assert_false(_streamer.is_ground_ready(spot))
	assert_true(await _streamer.load_around(spot))
	assert_true(_streamer.is_ground_ready(spot))
	assert_true(_streamer.is_ground_ready(spot + Vector3(190, 0, 0)))
	assert_signal_emitted(_streamer, "load_progress")
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN)
	assert_false(_streamer.get_world_3d().direct_space_state.intersect_ray(query).is_empty())


func test_one_chunk_per_frame_and_nearest_first() -> void:
	var order: Array[Vector2i] = []
	_streamer.chunk_loaded.connect(func(chunk: Vector2i) -> void: order.append(chunk))
	_target.position = Vector3(1000, 0, 1000)
	_streamer.target = _target
	var previous := 0
	var largest_step := 0
	for i in 200:
		await get_tree().process_frame
		largest_step = maxi(largest_step, order.size() - previous)
		previous = order.size()
	assert_eq(largest_step, 1)
	assert_gt(order.size(), 9)
	# Loads run in parallel, so the nearest chunk is among the first ones.
	assert_true(order.slice(0, _streamer.max_parallel_loads).has(Vector2i(3, 3)))


func test_unloads_behind_the_target() -> void:
	_streamer.target = _target
	await _streamer.load_around(Vector3(100, 0, 100))
	_target.position = Vector3(1900, 0, 1900)
	await _streamer.load_around(_target.position)
	await wait_seconds(0.5)
	assert_false(_streamer.is_ground_ready(Vector3(100, 0, 100)))
	assert_true(_streamer.is_ground_ready(_target.position))


func test_newer_load_replaces_older_one() -> void:
	var results: Array[bool] = []
	var first := func() -> void: results.append(await _streamer.load_around(Vector3(100, 0, 100)))
	first.call()
	assert_true(await _streamer.load_around(Vector3(1900, 0, 1900)))
	assert_eq(results.size(), 1)
	assert_false(results[0])
