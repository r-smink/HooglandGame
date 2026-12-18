class_name BikeGround
extends RefCounted
## Tells roads and paths from rough ground, with the lines of streets.json. Everything far from a road is rough.

const FILE: String = "res://world/generated/streets.json"
const CELL_SIZE: float = 64.0
## Further than this from the middle of every street or path the ground is rough, in meters. Yards, squares and
## parking places between the houses lie closer than this.
const ROAD_REACH: float = 40.0
## Kinds of road that are rough themselves.
const ROUGH_KINDS: Array[String] = ["track"]

var _starts: PackedVector2Array = []
var _ends: PackedVector2Array = []
## Segment numbers per grid cell, for every cell within reach of the segment.
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


## Null when the world has no streets, as in a test level.
static func load_from(path: String = FILE) -> BikeGround:
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return null
	var ground := BikeGround.new()
	for street: Dictionary in (data as Dictionary).get("streets", []):
		if ROUGH_KINDS.has(str(street.get("kind", ""))):
			continue
		var points: Array = street.get("points", [])
		for i in points.size() - 1:
			var from: Array = points[i]
			var to: Array = points[i + 1]
			ground.add_road(Vector2(from[0], from[1]), Vector2(to[0], to[1]))
	return ground


func add_road(from: Vector2, to: Vector2) -> void:
	var number := _starts.size()
	_starts.append(from)
	_ends.append(to)
	var reach := Vector2.ONE * ROAD_REACH
	var first := _cell_of(from.min(to) - reach)
	var last := _cell_of(from.max(to) + reach)
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var cell := Vector2i(x, y)
			var numbers: PackedInt32Array = _cells.get(cell, PackedInt32Array())
			numbers.append(number)
			_cells[cell] = numbers


func is_rough(position: Vector3) -> bool:
	var point := Vector2(position.x, position.z)
	for segment: int in _cells.get(_cell_of(point), PackedInt32Array()):
		var closest := Geometry2D.get_closest_point_to_segment(point, _starts[segment], _ends[segment])
		if point.distance_squared_to(closest) < ROAD_REACH * ROAD_REACH:
			return false
	return true


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
