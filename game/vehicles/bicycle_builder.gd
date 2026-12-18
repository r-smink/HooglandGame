class_name BicycleBuilder
extends RefCounted
## Makes the meshes of a Dutch city bike from tubes, boxes and side profiles. Forward is -Z, the wheels stand on y 0.

const WHEEL_RADIUS: float = 0.34
const FRONT_AXLE := Vector3(0, WHEEL_RADIUS, -0.58)
const REAR_AXLE := Vector3(0, WHEEL_RADIUS, 0.52)
## The axle of the pedals.
const BRACKET := Vector3(0, 0.29, 0.06)
const CRANK_LENGTH: float = 0.17
## Sideways distance of a pedal from the middle.
const PEDAL_OUT: float = 0.125
## Top of the saddle for a rider of 1.85 m.
const SADDLE := Vector3(0, 0.94, 0.3)
## The steering axis leans back by this angle, in radians.
const FORK_TILT: float = 0.349
## A grip of the handlebar, as seen from the fork: x to the right, y along the steering axis.
const GRIP := Vector3(0.26, 0.74, 0.25)
const BELL := Vector3(-0.15, 0.775, 0.1)
const CARRIER_HEIGHT: float = 0.74

const TIRE := Color(0.07, 0.07, 0.075)
const RIM := Color(0.7, 0.72, 0.75)
const SEAT := Color(0.16, 0.1, 0.07)
const DARK := Color(0.12, 0.12, 0.13)
const CHROME := Color(0.75, 0.77, 0.8)
const LAMP := Color(1.0, 0.95, 0.75)
const TAIL := Color(0.8, 0.08, 0.06)
const GRIP_COLOR := Color(0.2, 0.13, 0.09)
const BATTERY := Color(0.56, 0.58, 0.6)
const CHARGE := Color(0.35, 0.95, 0.4)
const SCREEN := Color(0.45, 0.82, 0.95)

static var _cache: Dictionary[String, Dictionary] = {}

var _tool: SurfaceTool


## The meshes "frame", "saddle" (with its post), "mudguard" (rear, around the rear axle), "fork" (around the front
## axle, along the steering axis), "wheel" and "crank" (around their axles), "pedal" and "chain" (a chain that fell off).
## Only for an electric bike: "electric" (the battery on the carrier and the motor in the rear wheel, placed like the
## frame) and "display" (on the handlebar, placed like the fork).
static func build(paint: Color) -> Dictionary:
	var key := paint.to_html(false)
	if not _cache.has(key):
		var builder := BicycleBuilder.new()
		_cache[key] = {
			"frame": builder._build_frame(paint), "saddle": builder._build_saddle(),
			"mudguard": builder._build_mudguard(paint), "fork": builder._build_fork(paint),
			"wheel": builder._build_wheel(), "crank": builder._build_crank(), "pedal": builder._build_pedal(),
			"chain": builder._build_chain(), "electric": builder._build_electric(),
			"display": builder._build_display()}
	return _cache[key]


func _start() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(-1)


func _finish() -> ArrayMesh:
	_tool.generate_normals()
	_tool.set_material(ScooterBuilder.get_material())
	return _tool.commit()


func _build_frame(paint: Color) -> ArrayMesh:
	_start()
	var axis := Vector3(0, cos(FORK_TILT), sin(FORK_TILT))
	var head_low := FRONT_AXLE + axis * 0.4
	var head_top := FRONT_AXLE + axis * 0.66
	var cluster := Vector3(0, 0.8, 0.245)
	_tube(head_low, head_top, 0.024, paint, 8)
	_tube(head_top - axis * 0.04, cluster + Vector3(0, 0.0, -0.01), 0.017, paint, 8)
	_tube(head_low + axis * 0.03, BRACKET, 0.02, paint, 8)
	_tube(BRACKET, cluster + Vector3(0, 0.04, 0.012), 0.018, paint, 8)
	_tube(BRACKET + Vector3(-0.05, 0, 0), BRACKET + Vector3(0.05, 0, 0), 0.03, paint, 8)
	for side: float in [-1.0, 1.0]:
		var axle := REAR_AXLE + Vector3(side * 0.065, 0, 0)
		_tube(cluster + Vector3(side * 0.02, -0.02, 0), axle, 0.011, paint, 6)
		_tube(BRACKET + Vector3(side * 0.035, 0, 0), axle, 0.012, paint, 6)
		# Carrier: two rails and a stay to the axle.
		_tube(Vector3(side * 0.07, CARRIER_HEIGHT, 0.26), Vector3(side * 0.07, CARRIER_HEIGHT, 0.92), 0.009, DARK, 6)
		_tube(Vector3(side * 0.07, CARRIER_HEIGHT, 0.78), axle, 0.007, DARK, 6)
	for z: float in [0.26, 0.48, 0.7, 0.92]:
		_tube(Vector3(-0.07, CARRIER_HEIGHT, z), Vector3(0.07, CARRIER_HEIGHT, z), 0.008, DARK, 6)
	_tube(Vector3(0, CARRIER_HEIGHT, 0.26), cluster + Vector3(0, -0.03, 0.0), 0.008, DARK, 6)
	# Rear light and the closed chain guard on the right.
	_box(Vector3(0, CARRIER_HEIGHT - 0.035, 0.935), Vector3(0.09, 0.05, 0.02), TAIL)
	_profile_at(0.062, [Vector2(-0.08, 0.2), Vector2(-0.08, 0.38), Vector2(0.52, 0.4), Vector2(0.6, 0.34),
			Vector2(0.52, 0.28)], 0.012, DARK)
	# Kickstand, folded up.
	_tube(BRACKET + Vector3(-0.05, -0.03, 0.06), BRACKET + Vector3(-0.07, -0.06, 0.36), 0.008, CHROME, 6)
	return _finish()


func _build_saddle() -> ArrayMesh:
	_start()
	_tube(Vector3(0, 0.6, 0.18), Vector3(0, 0.89, 0.283), 0.013, CHROME, 8)
	_profile([Vector2(0.14, 0.885), Vector2(0.16, 0.93), Vector2(0.3, 0.945), Vector2(0.44, 0.94), Vector2(0.45, 0.895)],
			0.035, SEAT)
	_profile([Vector2(0.28, 0.885), Vector2(0.28, 0.945), Vector2(0.44, 0.945), Vector2(0.45, 0.895)], 0.085, SEAT)
	# Two springs below a wide saddle.
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.05, 0.84, 0.4), Vector3(side * 0.05, 0.895, 0.4), 0.016, CHROME, 6)
	return _finish()


## The rear mudguard, around the rear axle.
func _build_mudguard(paint: Color) -> ArrayMesh:
	_start()
	_arc(Vector3.ZERO, WHEEL_RADIUS + 0.035, deg_to_rad(-65.0), deg_to_rad(125.0), 0.032, paint.darkened(0.15))
	_box(Vector3(0, -0.14, WHEEL_RADIUS + 0.03), Vector3(0.05, 0.035, 0.012), Color(0.9, 0.9, 0.86))
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.055, 0, 0), Vector3(side * 0.034, 0.14, WHEEL_RADIUS + 0.015), 0.004, CHROME, 4)
	return _finish()


## Everything that turns with the handlebar. The steering axis is the y axis, the front axle is the origin.
func _build_fork(paint: Color) -> ArrayMesh:
	_start()
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.055, 0.0, 0.0), Vector3(side * 0.045, 0.4, 0.0), 0.013, paint, 6)
		_tube(Vector3(side * 0.055, 0, 0), Vector3(side * 0.034, 0.25, -0.28), 0.004, CHROME, 4)
	_tube(Vector3(-0.05, 0.4, 0), Vector3(0.05, 0.4, 0), 0.016, paint, 6)
	_tube(Vector3(0, 0.4, 0), Vector3(0, 0.78, 0), 0.014, CHROME, 8)
	# The front mudguard. The fork leans back, so the arc is turned forward to sit level.
	_arc(Vector3.ZERO, WHEEL_RADIUS + 0.035, deg_to_rad(-95.0), deg_to_rad(70.0), 0.03, paint.darkened(0.15))
	# Lamp on the fork crown.
	_tube(Vector3(0, 0.45, -0.03), Vector3(0, 0.45, -0.1), 0.04, CHROME, 10)
	_tube(Vector3(0, 0.45, -0.1), Vector3(0, 0.45, -0.105), 0.033, LAMP, 10)
	# Stem and the handlebar that sweeps back to the rider.
	_tube(Vector3(0, 0.78, 0), Vector3(0, 0.78, -0.05), 0.014, CHROME, 6)
	for side: float in [-1.0, 1.0]:
		var bend := Vector3(side * 0.2, 0.775, -0.01)
		var grip_start := Vector3(side * GRIP.x, GRIP.y, GRIP.z - 0.06)
		var grip_end := Vector3(side * GRIP.x, GRIP.y, GRIP.z + 0.06)
		_tube(Vector3(0, 0.78, -0.05), bend, 0.011, CHROME, 6)
		_tube(bend, grip_start, 0.011, CHROME, 6)
		_tube(grip_start, grip_end, 0.017, GRIP_COLOR, 8)
		# Brake lever.
		_tube(grip_start + Vector3(0, -0.01, -0.02), grip_end + Vector3(side * -0.03, -0.035, -0.04), 0.005, CHROME, 4)
	# The bell on the left.
	_tube(BELL - Vector3(0, 0.03, 0), BELL, 0.008, DARK, 6)
	_tube(BELL, BELL + Vector3(0, 0.024, 0), 0.034, CHROME, 12)
	_tube(BELL + Vector3(0, 0.024, 0), BELL + Vector3(0, 0.036, 0), 0.022, CHROME, 12)
	return _finish()


func _build_wheel() -> ArrayMesh:
	_start()
	var parts := 20
	for i in parts:
		var a := TAU * i / parts
		var b := TAU * (i + 1) / parts
		var from := Vector3(0, cos(a), sin(a))
		var to := Vector3(0, cos(b), sin(b))
		_tube(from * (WHEEL_RADIUS - 0.02), to * (WHEEL_RADIUS - 0.02), 0.021, TIRE, 6)
		_tube(from * (WHEEL_RADIUS - 0.046), to * (WHEEL_RADIUS - 0.046), 0.011, RIM, 4)
	for i in 6:
		var way := Vector3(0, cos(PI * i / 6.0), sin(PI * i / 6.0)) * (WHEEL_RADIUS - 0.05)
		_tube(-way, way, 0.0035, RIM, 4)
	_tube(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.022, CHROME, 8)
	# A reflector between the spokes shows that the wheel turns.
	_box(Vector3(0, WHEEL_RADIUS * 0.62, 0), Vector3(0.012, 0.035, 0.09), Color(0.95, 0.6, 0.1))
	return _finish()


## The chain wheel on the right and both arms. The right arm points down.
func _build_crank() -> ArrayMesh:
	_start()
	_tube(Vector3(0.045, 0, 0), Vector3(0.052, 0, 0), 0.085, CHROME, 14)
	_tube(Vector3(0.07, 0, 0), Vector3(0.085, -CRANK_LENGTH, 0), 0.011, CHROME, 6)
	_tube(Vector3(-0.07, 0, 0), Vector3(-0.085, CRANK_LENGTH, 0), 0.011, CHROME, 6)
	_tube(Vector3(-0.075, 0, 0), Vector3(0.075, 0, 0), 0.012, DARK, 6)
	return _finish()


func _build_pedal() -> ArrayMesh:
	_start()
	_box(Vector3.ZERO, Vector3(0.085, 0.022, 0.07), DARK)
	_box(Vector3(0, 0, 0.036), Vector3(0.07, 0.014, 0.006), Color(0.95, 0.6, 0.1))
	_box(Vector3(0, 0, -0.036), Vector3(0.07, 0.014, 0.006), Color(0.95, 0.6, 0.1))
	return _finish()


## A chain that hangs from the pedals to the ground and drags behind.
func _build_chain() -> ArrayMesh:
	_start()
	var from := BRACKET + Vector3(0.05, -0.06, 0)
	var points: Array[Vector3] = [from, Vector3(0.06, 0.05, 0.16), Vector3(0.07, 0.012, 0.3), Vector3(0.05, 0.012, 0.52)]
	for i in points.size() - 1:
		_tube(points[i], points[i + 1], 0.007, DARK, 4)
	return _finish()


## What Willem adds to make a bike electric: a battery on the carrier, a motor in the hub of the rear wheel and the
## cable between them.
func _build_electric() -> ArrayMesh:
	_start()
	var top := CARRIER_HEIGHT + 0.009
	_box(Vector3(0, top + 0.034, 0.6), Vector3(0.15, 0.068, 0.5), BATTERY)
	_box(Vector3(0, top + 0.034, 0.335), Vector3(0.156, 0.074, 0.03), DARK)
	_box(Vector3(0, top + 0.034, 0.865), Vector3(0.156, 0.074, 0.03), DARK)
	# A grip on top, and a row of lights at the back that shows the charge.
	_box(Vector3(0, top + 0.074, 0.6), Vector3(0.03, 0.012, 0.16), DARK)
	for i in 4:
		_box(Vector3(-0.045 + 0.03 * i, top + 0.045, 0.882), Vector3(0.018, 0.012, 0.006), CHARGE)
	_tube(REAR_AXLE + Vector3(-0.046, 0, 0), REAR_AXLE + Vector3(0.046, 0, 0), 0.085, DARK, 16)
	_tube(REAR_AXLE + Vector3(-0.05, 0, 0), REAR_AXLE + Vector3(0.05, 0, 0), 0.05, CHROME, 12)
	_tube(Vector3(-0.084, top, 0.76), REAR_AXLE + Vector3(-0.084, 0.03, 0.01), 0.005, DARK, 4)
	_tube(REAR_AXLE + Vector3(-0.084, 0.03, 0.01), REAR_AXLE + Vector3(-0.05, 0, 0), 0.005, DARK, 4)
	return _finish()


## A small screen on the handlebar, right of the stem. Placed like the fork.
func _build_display() -> ArrayMesh:
	_start()
	var at := Vector3(0.075, 0.805, -0.03)
	_tube(at + Vector3(0, -0.028, 0), at, 0.008, DARK, 6)
	_box(at, Vector3(0.08, 0.02, 0.058), DARK)
	_box(at + Vector3(0, 0.011, 0), Vector3(0.064, 0.004, 0.042), SCREEN)
	return _finish()


## A strip of mudguard around the x axis through center. The angles start at the top and go to the back.
func _arc(center: Vector3, radius: float, from: float, to: float, half_width: float, color: Color) -> void:
	var parts := 10
	for i in parts:
		var a := lerpf(from, to, float(i) / parts)
		var b := lerpf(from, to, float(i + 1) / parts)
		var start := center + Vector3(0, cos(a), sin(a)) * radius
		var end := center + Vector3(0, cos(b), sin(b)) * radius
		var middle := (start + end) * 0.5
		var out := (middle - center).normalized()
		var size := Vector3(half_width * 2.0, 0.008, start.distance_to(end) + 0.004)
		_turned_box(middle, _basis_along(out), size, color)


## A basis with y along out, x to the right.
func _basis_along(out: Vector3) -> Basis:
	var forward := Vector3.RIGHT.cross(out).normalized()
	return Basis(Vector3.RIGHT, out, forward)


func _turned_box(center: Vector3, basis: Basis, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := normal * half[axis]
			_quad(center + basis * (middle - u - v), center + basis * (middle + u - v), center + basis * (middle + u + v),
					center + basis * (middle - u + v), center, color)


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
	_turned_box(center, Basis.IDENTITY, size, color)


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


## A side view as (z, y) points around the middle of the bike, as wide as two times half_width.
func _profile(points: Array[Vector2], half_width: float, color: Color) -> void:
	_profile_at(0.0, points, half_width, color)


## The same at a distance x from the middle.
func _profile_at(x: float, points: Array[Vector2], half_width: float, color: Color) -> void:
	var middle := Vector2.ZERO
	for point in points:
		middle += point / points.size()
	var inside := Vector3(x, middle.y, middle.x)
	var count := points.size()
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		_quad(Vector3(x - half_width, a.y, a.x), Vector3(x + half_width, a.y, a.x), Vector3(x + half_width, b.y, b.x),
				Vector3(x - half_width, b.y, b.x), inside, color)
	for side: float in [-1.0, 1.0]:
		var at := x + side * half_width
		for i in range(1, count - 1):
			_triangle(Vector3(at, points[0].y, points[0].x), Vector3(at, points[i].y, points[i].x),
					Vector3(at, points[i + 1].y, points[i + 1].x), inside, color)
