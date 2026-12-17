class_name CarBuilder
extends RefCounted
## Makes the meshes of a car type: one opaque surface for car.gdshader, and one with the windows.

const PAINT: float = 1.0
const METAL: float = 0.8
const GLASS: float = 0.6
const MATTE: float = 0.4
const LAMP: float = 0.2

const TRIM := Color(0.09, 0.09, 0.1)
const DARK := Color(0.05, 0.05, 0.055)
const SEAT := Color(0.17, 0.17, 0.19)
const WINDOW := Color(0.07, 0.09, 0.11)
const SILVER := Color(0.68, 0.7, 0.73)
const PLATE := Color(0.95, 0.75, 0.1)
const SKIN := Color(0.85, 0.65, 0.52)
const HAIR := Color(0.23, 0.16, 0.11)
const SHIRT := Color(0.24, 0.33, 0.44)
const EDGE: float = 0.045

enum Part { BODY, REAR_WHEEL, FRONT_WHEEL, DRIVER }

var _type: CarType
var _size: Vector3
var _solid: SurfaceTool
var _windows: SurfaceTool
var _part: Part = Part.BODY
var _axle: Vector3 = Vector3.ZERO


func _init(type: CarType) -> void:
	_type = type
	_size = type.get_size()


## The car for in traffic ("drive"), without wheels and driver ("body"), without interior ("parked"),
## for in the distance ("far") and one wheel around the origin ("wheel").
static func build_all(type: CarType, paint: Material, glass: Material) -> Dictionary[String, ArrayMesh]:
	var meshes: Dictionary[String, ArrayMesh] = {}
	for part: String in ["drive", "body", "parked", "far", "wheel"]:
		var builder := CarBuilder.new(type)
		meshes[part] = builder._build(part, paint, glass)
	return meshes


func _build(part: String, paint: Material, glass: Material) -> ArrayMesh:
	_solid = _start()
	var is_open := part == "drive" or part == "body"
	_windows = _start() if is_open else _solid
	if part == "wheel":
		_add_wheel(Vector3.ZERO, 1.0, 16)
	else:
		_add_hull(part != "far")
		_add_cabin(is_open, part != "far")
		if part != "far":
			_add_details()
		if is_open:
			_add_interior()
		if part != "body":
			_add_wheels(8 if part == "far" else 16, part != "far")
	if part == "drive":
		_add_driver()
	var mesh := _finish(_solid, paint, null)
	if is_open:
		mesh = _finish(_windows, glass, mesh)
	return mesh


static func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _finish(tool: SurfaceTool, material: Material, mesh: ArrayMesh) -> ArrayMesh:
	tool.index()
	tool.set_material(material)
	return tool.commit(mesh)


# --- Shapes ---------------------------------------------------------------------------------

func _face(points: PackedVector3Array, outward: Vector3, color: Color, look: float, tool: SurfaceTool = _solid) -> void:
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal == Vector3.ZERO:
		return
	# Godot sees clockwise triangles as front faces.
	var is_clockwise := normal.dot(outward) < 0.0
	if is_clockwise:
		normal = -normal
	for i in range(1, points.size() - 1):
		var order: PackedInt32Array = [0, i, i + 1] if is_clockwise else [0, i + 1, i]
		for index in order:
			tool.set_normal(normal)
			tool.set_color(Color(color, look))
			tool.set_uv(Vector2(_axle.y, _axle.z))
			tool.set_uv2(Vector2(_part, _axle.x))
			tool.add_vertex(points[index])


## Solid with a quad at the bottom and one at the top. Corners go around in the same order.
func _block(low: PackedVector3Array, high: PackedVector3Array, color: Color, look: float) -> void:
	var middle := Vector3.ZERO
	for i in 4:
		middle += (low[i] + high[i]) * 0.125
	_face(low, Vector3.DOWN, color, look)
	_face(high, Vector3.UP, color, look)
	for i in 4:
		var side: PackedVector3Array = [low[i], low[(i + 1) % 4], high[(i + 1) % 4], high[i]]
		_face(side, (side[0] + side[2]) * 0.5 - middle, color, look)


func _box(center: Vector3, size: Vector3, color: Color, look: float = MATTE) -> void:
	var half := size * 0.5
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(center + Vector3(corner.x * half.x, -half.y, corner.y * half.z))
		high.append(center + Vector3(corner.x * half.x, half.y, corner.y * half.z))
	_block(low, high, color, look)


## Flat board on a slanted line, for pillars.
func _bar(from: Vector3, to: Vector3, along: Vector3, outward: Vector3, width: float) -> void:
	var side := along.normalized() * width * 0.5
	var lift := outward.normalized() * 0.012
	_face([from - side + lift, from + side + lift, to + side + lift, to - side + lift], outward, Color.WHITE, PAINT)


# --- Body -----------------------------------------------------------------------------------

## Side view of the body as (z, height), with room for the wheels.
func _get_profile(with_arches: bool) -> PackedVector2Array:
	var front := -_size.z * 0.5
	var back := _size.z * 0.5
	var t := _type
	var profile: PackedVector2Array = [
		Vector2(front + 0.1, t.sill), Vector2(front, t.sill + 0.14), Vector2(front, t.nose - 0.16),
		Vector2(front + 0.12, t.nose), Vector2(t.windscreen.x, t.waist)]
	if t.has_cargo:
		profile.append_array([Vector2(t.cargo_from, t.waist), Vector2(t.cargo_from, _size.y - 0.03),
				Vector2(back - 0.08, _size.y - 0.03)])
	else:
		profile.append_array([Vector2(t.rear_window.x, t.waist), Vector2(back - 0.04, t.waist - 0.05)])
	profile.append_array([Vector2(back, t.sill + 0.2), Vector2(back - 0.08, t.sill)])
	if not with_arches:
		return profile
	for axle: float in [t.rear_axle, t.front_axle]:
		var radius := t.wheel_radius + 0.07
		var start := asin(clampf((t.sill - t.wheel_radius) / radius, -1.0, 1.0))
		for i in 8:
			var angle := lerpf(start, PI - start, i / 7.0)
			profile.append(Vector2(axle + cos(angle) * radius, t.wheel_radius + sin(angle) * radius))
	return profile


func _add_hull(is_detailed: bool) -> void:
	var profile := _get_profile(is_detailed)
	var count := profile.size()
	var turns := 1.0 if Geometry2D.is_polygon_clockwise(profile) else -1.0
	var normals := PackedVector2Array()
	for i in count:
		var step := profile[(i + 1) % count] - profile[i]
		normals.append(Vector2(-step.y, step.x).normalized() * turns)
	var inner := PackedVector2Array()
	for i in count:
		var corner := (normals[i] + normals[i - 1]).normalized()
		inner.append(profile[i] - corner * EDGE / maxf(corner.dot(normals[i]), 0.5))
	var half := _size.x * 0.5
	for i in count:
		var j := (i + 1) % count
		var outward := Vector3(0.0, normals[i].y, normals[i].x)
		_face([_at(-half + EDGE, profile[i]), _at(half - EDGE, profile[i]), _at(half - EDGE, profile[j]),
				_at(-half + EDGE, profile[j])], outward, Color.WHITE, PAINT)
		for side: float in [-1.0, 1.0]:
			_face([_at(side * (half - EDGE), profile[i]), _at(side * half, inner[i]), _at(side * half, inner[j]),
					_at(side * (half - EDGE), profile[j])], outward + Vector3(side, 0.0, 0.0), Color.WHITE, PAINT)
	var triangles := Geometry2D.triangulate_polygon(inner)
	for i in range(0, triangles.size(), 3):
		for side: float in [-1.0, 1.0]:
			_face([_at(side * half, inner[triangles[i]]), _at(side * half, inner[triangles[i + 1]]),
					_at(side * half, inner[triangles[i + 2]])], Vector3(side, 0.0, 0.0), Color.WHITE, PAINT)
	if is_detailed:
		# What is seen behind the wheels, below the hood.
		var low := _type.sill + 0.04
		var high := _type.nose - 0.02
		_box(Vector3(0.0, (low + high) * 0.5, 0.0),
				Vector3(_size.x - 2.0 * _type.wheel_width - 0.16, high - low, _size.z - 0.5), DARK)


static func _at(x: float, spot: Vector2) -> Vector3:
	return Vector3(x, spot.y, spot.x)


## Corners of the cabin: front left, front right, back right, back left.
func _get_cabin(height: float) -> PackedVector3Array:
	var share := (height - _type.waist) / (_size.y - 0.05 - _type.waist)
	var half := _size.x * 0.5 - 0.05 - _type.lean * share
	var front := lerpf(_type.windscreen.x, _type.windscreen.y, share)
	var rear := lerpf(_type.rear_window.x, _type.rear_window.y, share)
	return [Vector3(-half, height, front), Vector3(half, height, front), Vector3(half, height, rear), Vector3(-half, height, rear)]


func _add_cabin(is_open: bool, is_detailed: bool) -> void:
	var low := _get_cabin(_type.waist)
	var high := _get_cabin(_size.y - 0.05)
	var middle := Vector3(0.0, (_type.waist + _size.y) * 0.5, (low[0].z + low[2].z) * 0.5)
	for i in 4:
		if i == 2 and _type.has_cargo:
			continue
		var j := (i + 1) % 4
		var side: PackedVector3Array = [low[i], low[j], high[j], high[i]]
		_face(side, (side[0] + side[2]) * 0.5 - middle, WINDOW, GLASS, _windows if is_open else _solid)
	# The roof sticks out a little.
	var edge: PackedVector3Array = [
		Vector3(-0.02, 0, -0.04), Vector3(0.02, 0, -0.04), Vector3(0.02, 0, 0.04), Vector3(-0.02, 0, 0.04)]
	var under := PackedVector3Array()
	var over := PackedVector3Array()
	for i in 4:
		under.append(high[i] + edge[i] - Vector3(0.0, 0.015, 0.0))
		over.append(high[i] * Vector3(0.95, 1.0, 1.0) + Vector3(0.0, 0.05, 0.0))
	_block(under, over, Color.WHITE, PAINT)
	if is_detailed:
		_add_pillars(low, high)


func _add_pillars(low: PackedVector3Array, high: PackedVector3Array) -> void:
	for i in 4:
		if i > 1 and _type.has_cargo:
			continue
		var sideways := Vector3(signf(low[i].x), 0.0, 0.0)
		var back := Vector3(0.0, 0.0, 1.0 if i < 2 else -1.0)
		_bar(low[i] + back * 0.04, high[i] + back * 0.04, back, sideways, 0.08)
		_bar(low[i] - sideways * 0.04, high[i] - sideways * 0.04, sideways, -back, 0.08)
	if _type.has_cargo:
		return
	# Between the doors.
	for share: float in [0.42] if _type.rear_window.x < 2.0 else [0.36, 0.72]:
		for side: float in [-1.0, 1.0]:
			var mirror := Vector3(side, 1.0, 1.0)
			_bar(low[1].lerp(low[2], share) * mirror, high[1].lerp(high[2], share) * mirror, Vector3.BACK,
					Vector3(side, 0.0, 0.0), 0.09)


func _add_details() -> void:
	var t := _type
	var front := -_size.z * 0.5
	var back := _size.z * 0.5
	var half := _size.x * 0.5
	for end: float in [front, back]:
		_box(Vector3(0.0, t.sill + 0.1, end), Vector3(_size.x * 0.97, 0.16, 0.1), TRIM)
		_box(Vector3(0.0, t.sill + 0.22 if end < 0.0 else t.waist - 0.28, end + signf(end) * 0.03),
				Vector3(0.5, 0.11, 0.06), PLATE)
	_box(Vector3(0.0, t.nose - 0.17, front - 0.005), Vector3(_size.x * 0.46, 0.11, 0.04), DARK)
	var rear_lamp := Vector3(0.1, 0.34, 0.05) if t.has_cargo else Vector3(0.14, 0.2, 0.05)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (half - 0.22), t.nose - 0.14, front + 0.01), Vector3(0.34, 0.13, 0.07), Color(1.0, 0.96, 0.84), LAMP)
		_box(Vector3(side * (half - 0.12), t.waist - 0.19, back - 0.005), rear_lamp, Color(0.72, 0.03, 0.03), LAMP)
		_box(Vector3(side * (half + 0.07), t.waist + 0.08, t.windscreen.x + 0.32), Vector3(0.16, 0.12, 0.08), TRIM)
		_box(Vector3(side * (half + 0.003), t.sill + 0.04, (t.front_axle + t.rear_axle) * 0.5),
				Vector3(0.02, 0.09, t.get_wheelbase() - 2.0 * t.wheel_radius - 0.18), TRIM)
		# The gaps between the doors, and the handles.
		var doors: PackedFloat32Array = [t.windscreen.x + 0.18, t.windscreen.x + 1.18]
		if not t.has_cargo and t.rear_axle - t.wheel_radius - doors[1] > 0.5:
			doors.append(minf(doors[1] + 0.9, t.rear_axle - t.wheel_radius + 0.12))
		for i in doors.size():
			_box(Vector3(side * half, (t.sill + t.waist) * 0.5 + 0.05, doors[i]),
					Vector3(0.008, t.waist - t.sill - 0.16, 0.014), DARK)
			if i > 0:
				_box(Vector3(side * (half + 0.008), t.waist - 0.11, doors[i] - 0.15), Vector3(0.025, 0.025, 0.15), TRIM)
	if t.has_cargo:
		_box(Vector3(0.0, (t.sill + _size.y) * 0.5, back), Vector3(0.014, _size.y - t.sill - 0.3, 0.012), DARK)


func _add_wheels(segments: int, has_rims: bool) -> void:
	for is_front: bool in [true, false]:
		for side: float in [-1.0, 1.0]:
			_part = Part.FRONT_WHEEL if is_front else Part.REAR_WHEEL
			_axle = Vector3(side * (_size.x * 0.5 - _type.wheel_width * 0.5 - 0.01), _type.wheel_radius,
					_type.front_axle if is_front else _type.rear_axle)
			_add_wheel(_axle, side if has_rims else 0.0, segments)
	_part = Part.BODY
	_axle = Vector3.ZERO


## The rim is on the outside, `side` is -1 on the left. Zero has no rim.
func _add_wheel(center: Vector3, side: float, segments: int) -> void:
	var half := _type.wheel_width * 0.5
	var ring := PackedVector3Array()
	for i in segments:
		var angle := TAU * i / segments
		ring.append(Vector3(0.0, sin(angle), cos(angle)) * _type.wheel_radius)
	for i in segments:
		var a := ring[i]
		var b := ring[(i + 1) % segments]
		_face([center + a + Vector3.LEFT * half, center + b + Vector3.LEFT * half, center + b + Vector3.RIGHT * half,
				center + a + Vector3.RIGHT * half], a + b, DARK, MATTE)
	for end: float in [-1.0, 1.0]:
		var disc := PackedVector3Array()
		for at in ring:
			disc.append(center + at + Vector3.RIGHT * end * half)
		_face(disc, Vector3.RIGHT * end, DARK, MATTE)
		# A loose wheel is used on both sides of the car.
		if side == 0.0 or (end != side and center != Vector3.ZERO):
			continue
		var out := Vector3.RIGHT * end * (half + 0.006)
		for i in 5:
			var along := Vector3(0.0, sin(TAU * i / 5.0), cos(TAU * i / 5.0)) * _type.wheel_radius * 0.72
			var across := Vector3.RIGHT.cross(along).normalized()
			_face([center + out - across * 0.055, center + out + across * 0.055, center + out + along + across * 0.07,
					center + out + along - across * 0.07], out, SILVER, METAL)


# --- Inside ---------------------------------------------------------------------------------

func _get_seat() -> Vector3:
	return Vector3(-_size.x * 0.23, _type.waist - 0.42, lerpf(_type.windscreen.x, _type.windscreen.y, 0.5) + 0.95)


func _add_interior() -> void:
	var seat := _get_seat()
	_box(Vector3(0.0, _type.waist - 0.01, _type.windscreen.x + 0.32), Vector3(_size.x - 0.2, 0.06, 0.5), TRIM)
	for side: float in [1.0, -1.0]:
		var place := seat * Vector3(side, 1.0, 1.0)
		_box(place + Vector3(0.0, 0.42, 0.3), Vector3(0.46, 0.62, 0.12), SEAT)
		_box(place + Vector3(0.0, 0.8, 0.3), Vector3(0.24, 0.16, 0.08), SEAT)
	if not _type.has_cargo:
		_box(Vector3(0.0, _type.waist + 0.06, seat.z + 1.05), Vector3(_size.x - 0.34, 0.3, 0.12), SEAT)
	# The steering wheel.
	_box(seat + Vector3(0.0, 0.5, -0.42), Vector3(0.36, 0.34, 0.03), DARK)


func _add_driver() -> void:
	_part = Part.DRIVER
	var seat := _get_seat()
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		low.append(seat + Vector3(corner.x * 0.19, 0.1, corner.y * 0.12 + 0.1))
		high.append(seat + Vector3(corner.x * 0.17, 0.62, corner.y * 0.08 + 0.14))
	_block(low, high, SHIRT, MATTE)
	var head := seat + Vector3(0.0, minf(0.79, _size.y - 0.2 - seat.y), 0.1)
	_box(head + Vector3(0.0, -0.13, 0.02), Vector3(0.1, 0.1, 0.1), SKIN)
	_box(head, Vector3(0.17, 0.22, 0.19), SKIN)
	_box(head + Vector3(0.0, 0.07, 0.03), Vector3(0.19, 0.12, 0.2), HAIR)
	var out := Vector3(0.045, 0.0, 0.0)
	var up := Vector3(0.0, 0.045, 0.0)
	for side: float in [-1.0, 1.0]:
		var shoulder := seat + Vector3(side * 0.21, 0.54, 0.1)
		var hand := seat + Vector3(side * 0.15, 0.55, -0.38)
		_block([hand - out - up, hand + out - up, shoulder + out - up, shoulder - out - up],
				[hand - out + up, hand + out + up, shoulder + out + up, shoulder - out + up], SHIRT, MATTE)
		_box(hand, Vector3(0.08, 0.1, 0.08), SKIN)
	_part = Part.BODY
