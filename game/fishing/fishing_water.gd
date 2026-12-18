class_name FishingWater
extends RefCounted
## All water of the map as edges in a grid, read once from data/water.json (made by tools/export_water.py).
## Every edge has the water on its left, so the way into the water is known without a polygon test.

const FILE: String = "res://fishing/data/water.json"
const CELL: float = 16.0
const DITCH: StringName = &"ditch"
const CANAL: StringName = &"canal"
const POND: StringName = &"pond"
const LAKE: StringName = &"lake"
## Water narrower than this is a ditch, narrower than the second a canal.
const DITCH_WIDTH: float = 4.5
const CANAL_WIDTH: float = 11.0
## Wide water with at least this many square meters is a lake.
const LAKE_AREA: float = 12000.0
## The other bank is looked for up to this far.
const MAX_WIDTH: float = 60.0
## Open water is measured up to this far from a point.
const MAX_OPEN: float = 16.0
## The float stays this far from a bank.
const BANK_SPACE: float = 0.7

static var level: float = -0.45

static var _is_loaded: bool = false
static var _from: PackedVector2Array = PackedVector2Array()
static var _to: PackedVector2Array = PackedVector2Array()
static var _area: PackedFloat32Array = PackedFloat32Array()
static var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


## Reads the file and builds the grid. Takes a moment, so call it while the game loads.
static func load_water() -> void:
	if _is_loaded:
		return
	_is_loaded = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not data is Dictionary:
		push_error("Cannot read " + FILE)
		return
	level = float((data as Dictionary).get("level", level))
	for water: Dictionary in (data as Dictionary).get("water", []):
		for ring: Array in water["rings"]:
			_add_ring(ring, float(water["area"]))


static func get_edge_count() -> int:
	load_water()
	return _from.size()


## The nearest water edge within reach of a position, or an empty dictionary.
## "edge" is the point on the bank, "direction" points into the water, "cast" is a point on the water in front of it,
## "kind" is ditch, canal, pond or lake, "width" the distance to the other bank in meters (at most MAX_WIDTH),
## "area" the square meters of the whole water, "distance" how far the position is from the edge and
## "in_water" whether the position is in it.
static func find(position: Vector3, reach: float) -> Dictionary:
	load_water()
	var at := Vector2(position.x, position.z)
	var best := -1
	var best_distance := reach * reach
	var best_point := Vector2.ZERO
	var low := _get_cell(at - Vector2(reach, reach))
	var high := _get_cell(at + Vector2(reach, reach))
	for cx: int in range(low.x, high.x + 1):
		for cy: int in range(low.y, high.y + 1):
			for edge: int in _cells.get(Vector2i(cx, cy), PackedInt32Array()):
				var point := Geometry2D.get_closest_point_to_segment(at, _from[edge], _to[edge])
				var distance := at.distance_squared_to(point)
				if distance < best_distance:
					best = edge
					best_distance = distance
					best_point = point
	if best < 0:
		return {}
	var along := (_to[best] - _from[best]).normalized()
	var inward := Vector2(-along.y, along.x)
	var width := _measure_width(best_point, inward)
	var area := _area[best]
	var kind := POND
	if width < DITCH_WIDTH:
		kind = DITCH
	elif width < CANAL_WIDTH:
		kind = CANAL
	elif area >= LAKE_AREA:
		kind = LAKE
	var result := {
		"edge": Vector3(best_point.x, level, best_point.y), "direction": Vector3(inward.x, 0.0, inward.y),
		"kind": kind, "width": width, "area": area, "distance": sqrt(best_distance),
		"in_water": inward.dot(at - best_point) > 0.0,
	}
	result["cast"] = get_cast_point(result, minf(width * 0.5, 4.0))
	return result


## A point on the water, the wanted distance from the bank, but never on or over the other bank.
static func get_cast_point(water: Dictionary, distance: float) -> Vector3:
	var width: float = water["width"]
	var farthest := maxf(width - BANK_SPACE, width * 0.5)
	var nearest := minf(BANK_SPACE, width * 0.5)
	return (water["edge"] as Vector3) + (water["direction"] as Vector3) * clampf(distance, nearest, farthest)


## How open the water is around a point: twice the distance to the nearest bank, at most twice MAX_OPEN.
static func get_open_width(point: Vector3) -> float:
	load_water()
	var at := Vector2(point.x, point.z)
	var best := MAX_OPEN * MAX_OPEN
	var low := _get_cell(at - Vector2(MAX_OPEN, MAX_OPEN))
	var high := _get_cell(at + Vector2(MAX_OPEN, MAX_OPEN))
	for cx: int in range(low.x, high.x + 1):
		for cy: int in range(low.y, high.y + 1):
			for edge: int in _cells.get(Vector2i(cx, cy), PackedInt32Array()):
				var near := Geometry2D.get_closest_point_to_segment(at, _from[edge], _to[edge])
				best = minf(best, at.distance_squared_to(near))
	return sqrt(best) * 2.0


## Distance from a point on a bank to the bank on the other side.
static func _measure_width(from: Vector2, inward: Vector2) -> float:
	var start := from + inward * 0.05
	var end := from + inward * MAX_WIDTH
	var best := MAX_WIDTH
	var seen: Dictionary[int, bool] = {}
	var steps := ceili(MAX_WIDTH / (CELL * 0.5))
	for step: int in steps + 1:
		var along := minf(step * CELL * 0.5, MAX_WIDTH)
		# Further cells cannot hold a nearer bank.
		if along - CELL > best:
			break
		for edge: int in _cells.get(_get_cell(from + inward * along), PackedInt32Array()):
			if seen.has(edge):
				continue
			seen[edge] = true
			var hit: Variant = Geometry2D.segment_intersects_segment(start, end, _from[edge], _to[edge])
			if hit != null:
				best = minf(best, from.distance_to(hit as Vector2))
	return best


static func _get_cell(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.y / CELL))


static func _add_ring(ring: Array, area: float) -> void:
	var count := ring.size() >> 1
	for i: int in count:
		var next := (i + 1) % count
		var from := Vector2(ring[i * 2], ring[i * 2 + 1])
		var to := Vector2(ring[next * 2], ring[next * 2 + 1])
		if from.is_equal_approx(to):
			continue
		var edge := _from.size()
		_from.append(from)
		_to.append(to)
		_area.append(area)
		# Every cell within a cell size of the edge, so a ray that passes a cell corner still finds it.
		var steps := ceili(from.distance_to(to) / (CELL * 0.5))
		var last := Vector2i(1 << 30, 0)
		for step: int in steps + 1:
			var cell := _get_cell(from.lerp(to, float(step) / steps))
			if cell == last:
				continue
			last = cell
			for dx: int in range(-1, 2):
				for dy: int in range(-1, 2):
					var key := cell + Vector2i(dx, dy)
					var list: PackedInt32Array = _cells.get(key, PackedInt32Array())
					if not list.has(edge):
						list.append(edge)
						_cells[key] = list
