class_name WalkNetwork
extends RefCounted
## Pavements, footpaths and crossings as a graph, made by tools/mapgen/mapgen/walkways.py.

const FILE: String = "res://street/data/walkways.json"
const CELL: float = 32.0

## Positions as (x, z).
var points: PackedVector2Array = []
var activity: PackedByteArray = []

## The neighbors of point i are at _first[i] up to _first[i + 1].
var _first: PackedInt32Array = []
var _neighbors: PackedInt32Array = []
var _is_crossing: PackedByteArray = []
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


static func load_from(path: String = FILE) -> WalkNetwork:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return from_dictionary(data)
	push_error("No walking network in " + path)
	return from_dictionary({"points": [], "activity": "", "links": [], "crossings": []})


static func from_dictionary(data: Dictionary) -> WalkNetwork:
	var network := WalkNetwork.new()
	# Numbers of a JSON file are floats, packed arrays convert them at once.
	var numbers := PackedFloat32Array(data["points"] as Array)
	var count := floori(numbers.size() / 2.0)
	network.points.resize(count)
	for i in count:
		var at := Vector2(numbers[i * 2], numbers[i * 2 + 1]) * 0.1
		network.points[i] = at
		var cell := Vector2i((at / CELL).floor())
		if not network._cells.has(cell):
			network._cells[cell] = PackedInt32Array()
		network._cells[cell].append(i)
	network.activity = str(data["activity"]).to_ascii_buffer()
	for i in count:
		network.activity[i] -= 48
	network._add_links(PackedInt32Array(data["links"] as Array), PackedInt32Array(data["crossings"] as Array))
	return network


func _add_links(links: PackedInt32Array, crossings: PackedInt32Array) -> void:
	_first.resize(points.size() + 1)
	_first.fill(0)
	for point in links:
		_first[point + 1] += 1
	for i in points.size():
		_first[i + 1] += _first[i]
	_neighbors.resize(links.size())
	_is_crossing.resize(links.size())
	var next := _first.duplicate()
	var crossing := PackedByteArray()
	crossing.resize(links.size())
	crossing.fill(0)
	for link in crossings:
		crossing[link * 2] = 1
	for i in range(0, links.size(), 2):
		var a := links[i]
		var b := links[i + 1]
		_neighbors[next[a]] = b
		_neighbors[next[b]] = a
		_is_crossing[next[a]] = crossing[i]
		_is_crossing[next[b]] = crossing[i]
		next[a] += 1
		next[b] += 1


func get_position(point: int) -> Vector3:
	return Vector3(points[point].x, 0.0, points[point].y)


func get_neighbors(point: int) -> PackedInt32Array:
	return _neighbors.slice(_first[point], _first[point + 1])


func is_crossing(from: int, to: int) -> bool:
	for i in range(_first[from], _first[from + 1]):
		if _neighbors[i] == to:
			return _is_crossing[i] == 1
	return false


func get_points_near(at: Vector3, radius: float) -> PackedInt32Array:
	var result := PackedInt32Array()
	var center := Vector2(at.x, at.z)
	var low := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var high := Vector2i(((center + Vector2.ONE * radius) / CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for point: int in _cells.get(Vector2i(x, y), PackedInt32Array()):
				if points[point].distance_squared_to(center) < radius * radius:
					result.append(point)
	return result


## The nearest points first. Empty when there is nothing within the radius.
func get_nearest(at: Vector3, radius: float = 60.0) -> Array[int]:
	var center := Vector2(at.x, at.z)
	var result: Array[int] = []
	result.assign(Array(get_points_near(at, radius)))
	result.sort_custom(func(a: int, b: int) -> bool:
		return points[a].distance_squared_to(center) < points[b].distance_squared_to(center))
	return result


## Average activity of the given points, 0 without points.
func get_activity(around: PackedInt32Array) -> float:
	var total := 0.0
	for point in around:
		total += activity[point]
	return total / around.size() if not around.is_empty() else 0.0


## Where to go from a point. Likes to go straight on, avoids crossings and points in the list.
## With a danger the way that leads away from it is taken. Returns before in a dead end.
func choose_next(from: int, before: int, recent: PackedInt32Array, random: RandomNumberGenerator,
		danger: Vector3 = Vector3.INF) -> int:
	var at := points[from]
	var ahead := (at - points[before]).normalized() if before >= 0 and before != from else Vector2.ZERO
	var options := PackedInt32Array()
	var weights := PackedFloat32Array()
	var best := before
	var best_gain := -INF
	for i in range(_first[from], _first[from + 1]):
		var to := _neighbors[i]
		var way := (points[to] - at).normalized()
		if danger.is_finite():
			var gain := way.dot((at - Vector2(danger.x, danger.z)).normalized()) - (1.2 if to in recent else 0.0)
			if gain > best_gain:
				best_gain = gain
				best = to
			continue
		if to == before:
			continue
		var weight := 0.1 + pow(1.0 + way.dot(ahead), 2.0)
		if _is_crossing[i] == 1:
			weight *= 0.35
		if to in recent:
			weight *= 0.05
		options.append(to)
		weights.append(weight)
	if not options.is_empty():
		best = options[random.rand_weighted(weights)]
	return best
