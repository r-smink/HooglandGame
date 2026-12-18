class_name LaneGraph
extends RefCounted
## The lanes of all car roads, made by tools/mapgen/mapgen/lanes.py. See there for the file format.

const FILE: String = "res://traffic/data/lanes.json"
const CELL: float = 64.0
const ROUNDABOUT: int = 1
const EXIT: int = 2
## Comfortable sideways acceleration in bends and braking before them, in m/s2.
const BEND_ACCELERATION: float = 2.2
const BEND_BRAKING: float = 2.2
const SLOWEST: float = 2.2
## A corner between two long straight parts counts as a bend of this length.
const LONGEST_BEND: float = 8.0


## A lane, or a link over a junction between two lanes.
class Way:
	var id: int
	var kind: int = 0
	var flags: int = 0
	var speed: float = 8.0
	var is_link: bool = false
	var points: PackedVector2Array
	## Distance from the start per point.
	var at: PackedFloat32Array
	## Highest speed per point, with room to brake for the bends that follow.
	var limits: PackedFloat32Array
	var length: float = 0.0
	## Ids of the links after a lane, or the lane after a link.
	var next: PackedInt32Array
	## Only for links: the lane before it, links that go first and other links in the way.
	var source: int = -1
	var first: PackedInt32Array
	var crossing: PackedInt32Array
	## Cars that drive here. Only for links: cars that may go over it, and cars that will be there soon.
	var cars: Array[TrafficCar] = []
	var users: Array[TrafficCar] = []
	var coming: Array[TrafficCar] = []
	## Only for lanes with a traffic light: the junction, its phase and the stop line in meters from the start.
	var light: TrafficSignal = null
	var phase: int = 0
	var stop: float = 0.0

	## Position (x, y) and direction (z, w) at a distance from the start. Goes straight on past the ends.
	func sample(distance: float) -> Vector4:
		var index := clampi(at.bsearch(distance), 1, at.size() - 1)
		var from := points[index - 1]
		var along := (points[index] - from) / (at[index] - at[index - 1])
		var spot := from + along * (distance - at[index - 1])
		return Vector4(spot.x, spot.y, along.x, along.y)

	## Distance from the start to the point that is closest to a position.
	func project(position: Vector2) -> float:
		var best := 0.0
		var best_distance := INF
		for i in range(1, points.size()):
			var spot := Geometry2D.get_closest_point_to_segment(position, points[i - 1], points[i])
			var distance := spot.distance_squared_to(position)
			if distance < best_distance:
				best_distance = distance
				best = at[i - 1] + spot.distance_to(points[i - 1])
		return best

	func get_limit(distance: float) -> float:
		var index := clampi(at.bsearch(distance), 1, at.size() - 1)
		return minf(speed, sqrt(limits[index] ** 2 + 2.0 * BEND_BRAKING * maxf(at[index] - distance, 0.0)))


var lane_count: int = 0
## x, z, yaw and 1 for a pavement, per parking spot, as in the file.
var spots: Array = []
var signals: Array[TrafficSignal] = []

var _lanes: Array = []
var _links: Array = []
var _ways: Dictionary[int, Way] = {}
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## Per lane with a traffic light: the number of the signal and of its head.
var _heads: Dictionary[int, Vector2i] = {}


static func load_from(file: String = FILE) -> LaneGraph:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if data is Dictionary:
		return from_dictionary(data)
	push_error("Not a lane file: " + file)
	return LaneGraph.new()


static func from_dictionary(dictionary: Dictionary) -> LaneGraph:
	var graph := LaneGraph.new()
	graph._lanes = dictionary["lanes"]
	graph._links = dictionary["links"]
	graph.spots = dictionary.get("spots", [])
	graph.lane_count = graph._lanes.size()
	for id in graph.lane_count:
		graph._add_to_cells(id)
	for data: Array in dictionary.get("signals", []):
		var item := TrafficSignal.from_data(data)
		for head in item.lanes.size():
			graph._heads[item.lanes[head]] = Vector2i(graph.signals.size(), head)
		graph.signals.append(item)
	return graph


func _add_to_cells(id: int) -> void:
	var lane: Array = _lanes[id]
	var spot := Vector2.ZERO
	var last_cell := Vector2i.MAX
	for i in range(4, lane.size(), 2):
		var step := Vector2(float(lane[i]), float(lane[i + 1])) * 0.01
		# Long straight parts have few points.
		var parts := 1 if i == 4 else ceili(step.length() / (CELL * 0.5))
		for part in parts:
			spot += step / parts
			var cell := Vector2i((spot / CELL).floor())
			if cell == last_cell:
				continue
			last_cell = cell
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(id)


## Ids of the lanes that come near a position.
func get_lanes_near(center: Vector2, radius: float) -> PackedInt32Array:
	var found: Dictionary[int, bool] = {}
	var low := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var high := Vector2i(((center + Vector2.ONE * radius) / CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for id: int in _cells.get(Vector2i(x, y), PackedInt32Array()):
				found[id] = true
	return PackedInt32Array(found.keys())


## Lanes have the ids from 0, links come after the lanes.
func get_way(id: int) -> Way:
	var way: Way = _ways.get(id)
	if way == null:
		way = _create_lane(id) if id < lane_count else _create_link(id)
		_ways[id] = way
	return way


func _create_lane(id: int) -> Way:
	var data: Array = _lanes[id]
	var way := Way.new()
	way.id = id
	way.kind = int(data[0])
	way.speed = float(data[1]) / 3.6
	way.flags = int(data[2])
	way.next = _to_ids(data[3])
	_set_points(way, data)
	if _heads.has(id):
		way.light = signals[_heads[id].x]
		way.phase = way.light.phases[_heads[id].y]
		way.stop = way.light.stops[_heads[id].y]
	return way


func _create_link(id: int) -> Way:
	var data: Array = _links[id - lane_count]
	var way := Way.new()
	way.id = id
	way.is_link = true
	way.source = int(data[0])
	way.next = [int(data[1])]
	var before: Array = _lanes[way.source]
	var after: Array = _lanes[way.next[0]]
	way.kind = int(after[0])
	way.speed = maxf(float(before[1]), float(after[1])) / 3.6
	way.first = _to_ids(data[2])
	way.crossing = _to_ids(data[3])
	_set_points(way, data)
	return way


func _to_ids(links: Array) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for link: float in links:
		ids.append(int(link) + lane_count)
	return ids


static func _set_points(way: Way, data: Array) -> void:
	var spot := Vector2.ZERO
	for i in range(4, data.size(), 2):
		var step := Vector2(float(data[i]), float(data[i + 1])) * 0.01
		spot += step
		if i > 4:
			way.length += step.length()
		way.points.append(spot)
		way.at.append(way.length)
	var last := way.points.size() - 1
	way.limits.resize(last + 1)
	way.limits.fill(way.speed)
	for i in range(1, last):
		var before := way.points[i] - way.points[i - 1]
		var after := way.points[i + 1] - way.points[i]
		var bend := absf(before.angle_to(after)) / minf((before.length() + after.length()) * 0.5, LONGEST_BEND)
		if bend > 0.001:
			way.limits[i] = clampf(sqrt(BEND_ACCELERATION / bend), SLOWEST, way.speed)
	for i in range(last - 1, -1, -1):
		var room := way.at[i + 1] - way.at[i]
		way.limits[i] = minf(way.limits[i], sqrt(way.limits[i + 1] ** 2 + 2.0 * BEND_BRAKING * room))
