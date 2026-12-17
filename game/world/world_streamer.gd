class_name WorldStreamer
extends Node3D
## Keeps the chunks around a target loaded. Files load in threads,
## and at most one chunk per frame enters the scene tree.

signal chunk_loaded(chunk: Vector2i)
signal chunk_unloaded(chunk: Vector2i)
## Progress of load_around().
signal load_progress(done: int, total: int)

const UPDATE_INTERVAL: float = 0.25

@export var load_radius: float = 900.0
@export var unload_radius: float = 1050.0
## Chunks within this distance must be present before load_around() returns.
@export var ready_radius: float = 200.0
@export var max_parallel_loads: int = 4

var target: Node3D = null
var chunk_folder: String = "res://world/generated"

var _info: WorldInfo = null
var _loaded: Dictionary[Vector2i, Node3D] = {}
var _loading: Dictionary[Vector2i, String] = {}
var _failed: Dictionary[Vector2i, bool] = {}
## Wanted chunks that are not loaded or loading, nearest last.
var _queue: Array[Vector2i] = []
var _since_update: float = INF
var _focus: Vector3 = Vector3.INF
var _focus_request: int = 0


func setup(info: WorldInfo, folder: String) -> void:
	_info = info
	chunk_folder = folder
	_since_update = INF


func get_loaded_chunk_count() -> int:
	return _loaded.size()


## Whether the ground at this position has collision.
func is_ground_ready(at: Vector3) -> bool:
	return _loaded.has(WorldInfo.get_chunk_at(at))


## Loads the surroundings of a position, for spawning and teleporting. Move the target there
## directly after this returns. Returns false when a newer call took over.
func load_around(at: Vector3) -> bool:
	_focus_request += 1
	var request := _focus_request
	_focus = at
	_since_update = INF
	var needed := _get_chunks_within(at, ready_radius)
	while true:
		var done := 0
		for chunk in needed:
			if _loaded.has(chunk) or _failed.has(chunk):
				done += 1
		load_progress.emit(done, needed.size())
		if done == needed.size():
			break
		await get_tree().process_frame
		if request != _focus_request:
			return false
	# New collision shapes exist after the next physics step.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if request != _focus_request:
		return false
	_focus = Vector3.INF
	return true


func _exit_tree() -> void:
	# Threaded loads must be collected, or the engine reports leaks.
	for chunk in _loading:
		ResourceLoader.load_threaded_get(_loading[chunk])
	_loading.clear()


func _process(delta: float) -> void:
	if _info == null:
		return
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		_since_update = 0.0
		_update_wanted()
	_start_loads()
	_finish_one_load()


func _get_center() -> Vector3:
	if _focus.is_finite():
		return _focus
	return target.global_position if is_instance_valid(target) else Vector3.INF


func _update_wanted() -> void:
	var center := _get_center()
	if not center.is_finite():
		return
	_queue.clear()
	for chunk in _get_chunks_within(center, load_radius):
		if not _loaded.has(chunk) and not _loading.has(chunk) and not _failed.has(chunk):
			_queue.append(chunk)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldInfo.get_chunk_distance(a, center) > WorldInfo.get_chunk_distance(b, center))
	for chunk: Vector2i in _loaded.keys():
		if WorldInfo.get_chunk_distance(chunk, center) > unload_radius:
			_loaded[chunk].queue_free()
			_loaded.erase(chunk)
			chunk_unloaded.emit(chunk)


func _get_chunks_within(center: Vector3, radius: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if _info == null:
		return result
	var reach := Vector3(radius, 0.0, radius)
	var low := WorldInfo.get_chunk_at(center - reach)
	var high := WorldInfo.get_chunk_at(center + reach)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var chunk := Vector2i(x, y)
			if _info.chunks.has(chunk) and WorldInfo.get_chunk_distance(chunk, center) <= radius:
				result.append(chunk)
	return result


func _start_loads() -> void:
	while _loading.size() < max_parallel_loads and not _queue.is_empty():
		var chunk: Vector2i = _queue.pop_back()
		var path := chunk_folder.path_join("chunk_%d_%d.scn" % [chunk.x, chunk.y])
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_loading[chunk] = path
		else:
			push_error("Chunk is missing: " + path)
			_failed[chunk] = true


func _finish_one_load() -> void:
	for chunk: Vector2i in _loading.keys():
		var path := _loading[chunk]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_loading.erase(chunk)
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if scene == null:
			push_error("Chunk could not be loaded: " + path)
			_failed[chunk] = true
			continue
		var center := _get_center()
		if center.is_finite() and WorldInfo.get_chunk_distance(chunk, center) > unload_radius:
			continue
		var node: Node3D = scene.instantiate()
		node.position = Vector3(chunk.x, 0.0, chunk.y) * WorldInfo.CHUNK_SIZE
		add_child(node)
		_loaded[chunk] = node
		chunk_loaded.emit(chunk)
		return
