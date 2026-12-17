class_name StreetIndex
extends RefCounted
## Finds the street and district at a position, based on streets.json.

const CELL_SIZE: float = 64.0
const MAX_DISTANCE: float = 25.0
## Another street must be this much closer before the answer changes.
const SWITCH_MARGIN: float = 4.0

var _starts: PackedVector2Array = []
var _ends: PackedVector2Array = []
var _names: PackedStringArray = []
## Segment numbers per grid cell.
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _districts: Array[District] = []
var _current_street: String = ""


class District:
	var name: String
	var rings: Array[PackedVector2Array] = []
	var bounds: Rect2
	var area: float = 0.0

	func contains(point: Vector2) -> bool:
		if not bounds.has_point(point):
			return false
		# Even-odd over all rings, so holes and separate parts both work.
		var inside := false
		for ring in rings:
			if Geometry2D.is_point_in_polygon(point, ring):
				inside = not inside
		return inside


static func load_from(path: String) -> StreetIndex:
	var index := StreetIndex.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		var content: Dictionary = data
		index.setup(content)
	else:
		push_error("Cannot read streets from " + path)
	return index


func setup(data: Dictionary) -> void:
	for street: Dictionary in data.get("streets", []):
		var street_name: String = street["name"]
		if street_name.is_empty():
			continue
		var points := _to_points(street["points"])
		for i in points.size() - 1:
			_add_segment(points[i], points[i + 1], street_name)
	for entry: Dictionary in data.get("districts", []):
		_add_district(entry)
	_districts.sort_custom(func(a: District, b: District) -> bool: return a.area < b.area)


## Returns the nearest named street, or an empty text when there is none close by.
func get_street(position: Vector3) -> String:
	var point := Vector2(position.x, position.z)
	var best := ""
	var best_distance := MAX_DISTANCE
	var current_distance := INF
	var reach := Vector2.ONE * MAX_DISTANCE
	var first := _cell_of(point - reach)
	var last := _cell_of(point + reach)
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			for segment: int in _cells.get(Vector2i(x, y), PackedInt32Array()):
				var closest := Geometry2D.get_closest_point_to_segment(
						point, _starts[segment], _ends[segment])
				var distance := point.distance_to(closest)
				if _names[segment] == _current_street:
					current_distance = minf(current_distance, distance)
				if distance < best_distance:
					best = _names[segment]
					best_distance = distance
	if current_distance > MAX_DISTANCE or best_distance + SWITCH_MARGIN < current_distance:
		_current_street = best
	return _current_street


## Returns the smallest district that contains the position, or an empty text.
func get_district(position: Vector3) -> String:
	var point := Vector2(position.x, position.z)
	for district in _districts:
		if district.contains(point):
			return district.name
	return ""


func _add_segment(from: Vector2, to: Vector2, street_name: String) -> void:
	var number := _names.size()
	_starts.append(from)
	_ends.append(to)
	_names.append(street_name)
	var first := _cell_of(from.min(to))
	var last := _cell_of(from.max(to))
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var cell := Vector2i(x, y)
			var members: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			members.append(number)
			_cells[cell] = members


func _add_district(entry: Dictionary) -> void:
	var district := District.new()
	district.name = entry["name"]
	for ring: Array in entry["rings"]:
		var points := _to_points(ring)
		if points.size() < 3:
			continue
		var bounds := Rect2(points[0], Vector2.ZERO)
		var twice_area := 0.0
		for i in points.size():
			bounds = bounds.expand(points[i])
			twice_area += points[i].cross(points[(i + 1) % points.size()])
		district.bounds = bounds if district.rings.is_empty() else district.bounds.merge(bounds)
		district.area += absf(twice_area) * 0.5
		district.rings.append(points)
	_districts.append(district)


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())


func _to_points(source: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pair: Array in source:
		points.append(Vector2(pair[0], pair[1]))
	return points
