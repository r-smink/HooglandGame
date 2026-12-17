class_name WorldPoints
extends RefCounted
## Finds named positions. Missions, people and shops use names instead of coordinates.

const FILE: String = "res://world/points.json"

static var _points: Dictionary[StringName, Transform3D] = {}


## Adds or replaces a point at runtime, for example a spot inside a home.
static func register(point_name: StringName, at: Transform3D) -> void:
	_load()
	_points[point_name] = at


static func has_point(point_name: StringName) -> bool:
	_load()
	return _points.has(point_name)


static func get_names() -> Array[StringName]:
	_load()
	return _points.keys()


## Accepts a point name or coordinates [x, z], [x, z, yaw in degrees]. Unknown names give an infinite origin.
static func resolve(spec: Variant) -> Transform3D:
	_load()
	if spec is String or spec is StringName:
		return _points.get(StringName(str(spec)), Transform3D(Basis.IDENTITY, Vector3.INF))
	if spec is Array:
		var values: Array = spec
		if values.size() >= 2:
			var yaw := deg_to_rad(float(values[2])) if values.size() > 2 else 0.0
			return Transform3D(Basis(Vector3.UP, yaw), Vector3(float(values[0]), 0.0, float(values[1])))
	return Transform3D(Basis.IDENTITY, Vector3.INF)


static func _load() -> void:
	if not _points.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for point_name: String in data:
		_points[StringName(point_name)] = resolve_coordinates(data[point_name])


static func resolve_coordinates(values: Array) -> Transform3D:
	var yaw := deg_to_rad(float(values[2])) if values.size() > 2 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(float(values[0]), 0.0, float(values[1])))
