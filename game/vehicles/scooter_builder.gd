class_name ScooterBuilder
extends RefCounted
## Makes the meshes of a scooter from boxes, tubes and side profiles. Forward is -Z, the wheels stand on y 0.

const WHEEL_RADIUS: float = 0.24
const WHEEL_WIDTH: float = 0.11
const FRONT_AXLE: float = -0.68
const REAR_AXLE: float = 0.62
## The delivery box behind the seat.
const BOX_CENTER := Vector3(0, 1.0, 0.86)
const BOX_SIZE := Vector3(0.44, 0.4, 0.44)

const TIRE := Color(0.06, 0.06, 0.065)
const RIM := Color(0.62, 0.64, 0.67)
const SEAT := Color(0.1, 0.09, 0.09)
const DARK := Color(0.13, 0.13, 0.14)
const CHROME := Color(0.72, 0.74, 0.77)
const LAMP := Color(1.0, 0.95, 0.75)
const TAIL := Color(0.8, 0.08, 0.06)
const PLATE := Color(0.95, 0.75, 0.1)
const BOX := Color(0.78, 0.12, 0.1)
const BOX_LID := Color(0.93, 0.9, 0.84)

static var _material: StandardMaterial3D = null
static var _cache: Dictionary[String, Dictionary] = {}

var _tool: SurfaceTool


## The meshes "body", "fork" (around the front axle, along the steering axis) and "wheel" (around its axle).
static func build(paint: Color, has_box: bool) -> Dictionary:
	var key := "%s %s" % [paint.to_html(false), has_box]
	if not _cache.has(key):
		var builder := ScooterBuilder.new()
		_cache[key] = {
			"body": builder._build_body(paint, has_box), "fork": builder._build_fork(paint), "wheel": builder._build_wheel()}
	return _cache[key]


static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.55
		_material.metallic_specular = 0.6
	return _material


func _start() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)


func _finish() -> ArrayMesh:
	_tool.generate_normals()
	_tool.set_material(get_material())
	return _tool.commit()


func _build_body(paint: Color, has_box: bool) -> ArrayMesh:
	_start()
	var trim := paint.darkened(0.35)
	# Floor between the feet, and the tunnel below it.
	_box(Vector3(0, 0.3, -0.16), Vector3(0.4, 0.06, 0.66), paint)
	_box(Vector3(0, 0.24, -0.1), Vector3(0.2, 0.08, 0.7), DARK)
	# Leg shield, leaning back to the handlebar.
	_profile([Vector2(-0.52, 0.3), Vector2(-0.44, 0.3), Vector2(-0.31, 0.9), Vector2(-0.38, 0.93)], 0.23, paint)
	_profile([Vector2(-0.46, 0.5), Vector2(-0.4, 0.5), Vector2(-0.3, 0.86), Vector2(-0.33, 0.9)], 0.07, trim)
	# Rear body over the engine and the wheel.
	_profile([Vector2(0.14, 0.27), Vector2(0.06, 0.5), Vector2(0.08, 0.7), Vector2(0.8, 0.72), Vector2(0.96, 0.62),
			Vector2(0.92, 0.46), Vector2(0.4, 0.3)], 0.19, paint)
	_profile([Vector2(0.3, 0.3), Vector2(0.62, 0.52), Vector2(0.9, 0.48), Vector2(0.86, 0.4), Vector2(0.6, 0.3)], 0.2, trim)
	_profile([Vector2(0.04, 0.7), Vector2(0.02, 0.77), Vector2(0.12, 0.81), Vector2(0.56, 0.81), Vector2(0.78, 0.84),
			Vector2(0.84, 0.72)], 0.15, SEAT)
	_box(Vector3(0, 0.6, 0.965), Vector3(0.16, 0.07, 0.02), TAIL)
	_box(Vector3(0, 0.47, 0.95), Vector3(0.2, 0.11, 0.015), PLATE)
	# Exhaust on the right.
	_tube(Vector3(0.21, 0.3, 0.3), Vector3(0.22, 0.33, 0.9), 0.055, CHROME, 10)
	if has_box:
		_box(Vector3(0, 0.78, BOX_CENTER.z), Vector3(0.3, 0.04, 0.4), DARK)
		_box(BOX_CENTER - Vector3(0, 0.02, 0), BOX_SIZE - Vector3(0, 0.04, 0), BOX)
		_box(BOX_CENTER + Vector3(0, BOX_SIZE.y * 0.5 - 0.02, 0), Vector3(BOX_SIZE.x + 0.02, 0.04, BOX_SIZE.z + 0.02), BOX_LID)
	return _finish()


## Everything that turns with the handlebar. The steering axis is the y axis, the front axle is the origin.
func _build_fork(paint: Color) -> ArrayMesh:
	_start()
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.09, 0.0, 0.0), Vector3(side * 0.09, 0.36, 0.0), 0.022, CHROME, 8)
	_tube(Vector3(0, 0.34, 0.0), Vector3(0, 0.86, 0.0), 0.035, DARK, 8)
	# Mudguard over the wheel.
	_profile([Vector2(-0.27, 0.12), Vector2(-0.2, 0.25), Vector2(0.0, 0.31), Vector2(0.2, 0.25), Vector2(0.27, 0.12),
			Vector2(0.18, 0.2), Vector2(0.0, 0.265), Vector2(-0.18, 0.2)], 0.085, paint, true)
	# Head with the lamp, the handlebar, the grips and the mirrors.
	_box(Vector3(0, 0.88, -0.02), Vector3(0.24, 0.15, 0.2), paint)
	_box(Vector3(0, 0.89, -0.125), Vector3(0.14, 0.09, 0.02), LAMP)
	_tube(Vector3(-0.33, 0.93, 0.03), Vector3(0.33, 0.93, 0.03), 0.018, CHROME, 8)
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.22, 0.93, 0.03), Vector3(side * 0.34, 0.93, 0.03), 0.026, SEAT, 8)
		_tube(Vector3(side * 0.2, 0.93, 0.03), Vector3(side * 0.27, 1.12, 0.02), 0.008, CHROME, 6)
		_box(Vector3(side * 0.28, 1.14, 0.02), Vector3(0.11, 0.07, 0.015), DARK)
	return _finish()


func _build_wheel() -> ArrayMesh:
	_start()
	var half := WHEEL_WIDTH * 0.5
	_tube(Vector3(-half, 0, 0), Vector3(half, 0, 0), WHEEL_RADIUS, TIRE, 16)
	_tube(Vector3(-half - 0.006, 0, 0), Vector3(half + 0.006, 0, 0), WHEEL_RADIUS * 0.58, RIM, 12)
	# A mark on the rim shows that the wheel turns.
	_box(Vector3(0, WHEEL_RADIUS * 0.4, 0), Vector3(WHEEL_WIDTH + 0.02, WHEEL_RADIUS * 0.3, 0.04), DARK)
	return _finish()


## A triangle that faces away from the inside point.
func _triangle(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	_tool.set_color(color)
	var is_flipped := (b - a).cross(c - a).dot((a + b + c) / 3.0 - inside) > 0.0
	for point: Vector3 in ([a, c, b] if is_flipped else [a, b, c]):
		_tool.add_vertex(point)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, color: Color) -> void:
	_triangle(a, b, c, inside, color)
	_triangle(a, c, d, inside, color)


func _box(center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := center + normal * half[axis]
			_quad(middle - u - v, middle + u - v, middle + u + v, middle - u + v, center, color)


## A closed tube between two points.
func _tube(from: Vector3, to: Vector3, radius: float, color: Color, sides: int) -> void:
	var axis := (to - from).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized() * radius
	var inside := (from + to) * 0.5
	for i in sides:
		var a := u.rotated(axis, TAU * i / sides)
		var b := u.rotated(axis, TAU * (i + 1) / sides)
		_quad(from + a, from + b, to + b, to + a, inside, color)
		_triangle(from, from + a, from + b, inside, color)
		_triangle(to, to + a, to + b, inside, color)


## A side view as (z, y) points, as wide as two times half_width. A ribbon is a strip: the second half of the
## points runs back below the first half.
func _profile(points: Array[Vector2], half_width: float, color: Color, is_ribbon: bool = false) -> void:
	var middle := Vector2.ZERO
	for point in points:
		middle += point / points.size()
	var count := points.size()
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		var inside := Vector3(0, middle.y, middle.x)
		if is_ribbon:
			# The nearest point of the other edge lies inside.
			var other := points[count - 1 - i]
			inside = Vector3(0, (a.y + b.y + other.y * 2.0) / 4.0, (a.x + b.x + other.x * 2.0) / 4.0)
		_quad(Vector3(-half_width, a.y, a.x), Vector3(half_width, a.y, a.x), Vector3(half_width, b.y, b.x),
				Vector3(-half_width, b.y, b.x), inside, color)
	for side: float in [-1.0, 1.0]:
		var x := side * half_width
		if is_ribbon:
			@warning_ignore("integer_division")
			for i in count / 2 - 1:
				var a := points[i]
				var b := points[i + 1]
				var c := points[count - 2 - i]
				var d := points[count - 1 - i]
				_quad(Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), Vector3(x, c.y, c.x), Vector3(x, d.y, d.x),
						Vector3(0, a.y, a.x), color)
		else:
			for i in range(1, count - 1):
				_triangle(Vector3(x, points[0].y, points[0].x), Vector3(x, points[i].y, points[i].x),
						Vector3(x, points[i + 1].y, points[i + 1].x), Vector3(0, middle.y, middle.x), color)
