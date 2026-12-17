class_name PropBuilder
extends RefCounted
## Models the small things of the stolen bike mission. The front is -Z. All but the bike are in centimeters.

const BRASS := Color("e3ad3a")
const BRASS_DARK := Color("8a5f1c")
const GOLD := Color("ffcd4a")
const STEEL := Color("c3c9cf")
const BRIGHT := Color("f4f7fa")
const DARK := Color("2a2a2e")
const RED := Color("cc332c")
const CREAM := Color("f4e8d0")
const CANVAS := Color("2f7f86")
const CANVAS_DARK := Color("25656b")
const LEATHER := Color("b97a42")
const PAPER := Color("fbf8ee")
const INK := Color("35508f")
const ORANGE := Color("f58220")
const CENTIMETER: float = 0.01
const TO_FRONT := Basis(Vector3.RIGHT, -PI / 2.0)
const TO_SIDE := Basis(Vector3.BACK, -PI / 2.0)

# The bike, in meters.
const WHEEL_RADIUS: float = 0.16
const REAR := Vector3(0, WHEEL_RADIUS, 0.27)
const FRONT := Vector3(0, WHEEL_RADIUS, -0.27)
const CRANK := Vector3(0, 0.15, 0.04)
const SEAT := Vector3(0, 0.37, 0.125)
const HEAD_TOP := Vector3(0, 0.42, -0.175)
const HEAD_LOW := Vector3(0, 0.345, -0.2)
const BAR := Vector3(0, 0.52, -0.145)
const SIDE_WHEEL := Vector3(0.17, 0.055, 0.3)


static func build_all(material: Material) -> Dictionary[String, ArrayMesh]:
	return {
		"mini_lock": _lock().commit(material), "mini_bags": _bags().commit(material),
		"mini_trumpet": _trumpet().commit(material), "keys": _keys().commit(material),
		"mini_bike": _bike().commit(material),
	}


static func _lock() -> PropPart:
	var part := PropPart.new(CENTIMETER)
	part.shine = PropPart.METAL
	part.box(Vector3(0, 1.35, 0), Vector3(3.3, 2.5, 1.5), BRASS, 0.28)
	for y: float in [0.28, 2.42]:
		part.box(Vector3(0, y, 0), Vector3(3.42, 0.4, 1.62), STEEL, 0.12)
	# The bow is cut on the right and bent a little.
	var bow: PackedVector3Array = [Vector3(-1.0, 2.5, 0)]
	bow.append_array(PropPart.arc(Vector3(0, 3.7, 0), Vector3(1.0, 0, 0), Vector3(0, 1.0, 0), PI, 0.75, 9))
	bow.append(Vector3(0.98, 4.2, 0.12))
	part.pipe(bow, 0.27, STEEL, BRIGHT, 8)
	part.pipe([Vector3(1.0, 2.5, 0), Vector3(1.0, 3.0, 0), Vector3(1.08, 3.3, -0.06)], 0.27, STEEL, BRIGHT, 8)
	part.shine = PropPart.MATTE
	for side: float in [-1.0, 1.0]:
		part.turn = Transform3D(Basis(Vector3.RIGHT, side * PI / 2.0), Vector3(0, 1.55, side * 0.73))
		part.lathe([Vector2(0, 0.05), Vector2(0.36, 0.05), Vector2(0.36, -0.05)], DARK, 10)
		part.turn = Transform3D.IDENTITY
		part.box(Vector3(0, 1.1, side * 0.74), Vector3(0.28, 0.8, 0.1), DARK)
	return part


static func _bags() -> PropPart:
	var part := PropPart.new(CENTIMETER)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 5.2, 0, 0)
		part.loft([Vector4(10.6, 1.7, 5.4, 5.4), Vector4(10.0, 2.1, 5.9, 5.9), Vector4(4.5, 2.7, 6.5, 6.5),
				Vector4(1.0, 2.5, 6.2, 6.2), Vector4(0.0, 1.8, 5.3, 5.3)], CANVAS, 0.0, 4.0, 16, at)
		part.loft([Vector4(11.2, 1.5, 5.3, 5.3), Vector4(10.8, 2.2, 6.2, 6.2), Vector4(6.4, 2.95, 6.8, 6.8),
				Vector4(6.1, 2.6, 6.4, 6.4)], CREAM, 0.0, 4.0, 16, at)
		for z: float in [-3.2, 3.2]:
			part.turn = Transform3D(Basis(Vector3.BACK, side * 0.12), at + Vector3(side * 2.75, 6.9, z))
			part.box(Vector3.ZERO, Vector3(0.35, 6.6, 1.1), LEATHER, 0.1)
			part.shine = PropPart.METAL
			part.box(Vector3(side * 0.1, -1.6, 0), Vector3(0.4, 1.2, 1.6), BRASS, 0.12)
			part.shine = PropPart.MATTE
		part.turn = Transform3D(Basis(Vector3.BACK, side * -PI / 2.0), at + Vector3(side * 2.65, 2.7, 0))
		part.lathe([Vector2(0, 0.35), Vector2(0.8, 0.3), Vector2(1.05, 0.0)], ORANGE, 10)
		part.turn = Transform3D.IDENTITY
	# The straps that go over the carrier.
	for z: float in [-3.2, 3.2]:
		part.pipe([Vector3(-6.6, 10.9, z), Vector3(-3.6, 11.7, z), Vector3(3.6, 11.7, z), Vector3(6.6, 10.9, z)],
				0.6, LEATHER, LEATHER, 6, Vector3(1, 0.45, 1))
	# A note with two lines of handwriting.
	part.turn = Transform3D(Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, 0.12), Vector3(5.6, 12.6, 0.3))
	part.box(Vector3.ZERO, Vector3(0.14, 6.4, 4.6), PAPER)
	for face: float in [-1.0, 1.0]:
		for row in 2:
			var line := PackedVector3Array()
			for i in 7:
				line.append(Vector3(face * 0.09, 2.0 - row * 1.3 + 0.22 * (1 if i % 2 else -1), (i / 3.0 - 1.0) * 1.7))
			part.pipe(line, 0.12, INK, INK, 3, Vector3(0.4, 1, 1))
	return part


static func _trumpet() -> PropPart:
	var part := PropPart.new(CENTIMETER)
	part.shine = PropPart.METAL
	var lead: PackedVector3Array = [Vector3(0.9, 0, 7.6)]
	lead.append_array(PropPart.arc(Vector3(0.9, -1.6, -3.0), Vector3(0, 1.6, 0), Vector3(0, 0, -1.6), 0.0, PI, 7))
	lead.append(Vector3(0.9, -3.2, -1.5))
	part.pipe(lead, 0.4, BRASS, BRASS, 8)
	var back: PackedVector3Array = [Vector3(0, -3.2, 1.5)]
	back.append_array(PropPart.arc(Vector3(0, -1.6, 4.6), Vector3(0, -1.6, 0), Vector3(0, 0, 1.6), 0.0, PI, 7))
	back.append(Vector3(0, 0, -2.4))
	part.pipe(back, 0.45, BRASS, BRASS, 8)
	part.turn = Transform3D(TO_FRONT, Vector3.ZERO)
	part.lathe([Vector2(2.95, 8.0), Vector2(3.1, 7.9), Vector2(3.05, 7.75), Vector2(2.0, 7.0), Vector2(1.25, 5.8),
			Vector2(0.8, 4.2), Vector2(0.45, 2.2)], BRASS, 18)
	part.lathe([Vector2(0.0, 4.4), Vector2(0.6, 4.4), Vector2(1.1, 5.9), Vector2(1.85, 7.15), Vector2(2.95, 8.0)],
			BRASS_DARK, 18)
	part.turn.origin = Vector3(0.9, 0, 0)
	part.lathe([Vector2(0.4, -7.2), Vector2(0.45, -7.9), Vector2(0.85, -8.8), Vector2(0.85, -9.1), Vector2(0.5, -9.1),
			Vector2(0.0, -8.7)], STEEL, 10)
	for i in 3:
		part.shine = PropPart.METAL
		part.turn = Transform3D(Basis.IDENTITY, Vector3(0.45, 0, (i - 1) * 1.65))
		part.lathe([Vector2(0, 1.0), Vector2(0.65, 1.0), Vector2(0.75, 0.85), Vector2(0.75, -4.1), Vector2(0.6, -4.4),
				Vector2(0, -4.4)], BRASS, 10)
		part.lathe([Vector2(0.2, 2.0), Vector2(0.2, 0.9)], STEEL, 6)
		part.shine = PropPart.MATTE
		part.lathe([Vector2(0, 2.35), Vector2(0.5, 2.3), Vector2(0.6, 2.1), Vector2(0.5, 1.9), Vector2(0, 1.9)], RED, 10)
	return part


## Hangs down from the fingers at the origin. A bit larger than real, or nobody sees them from 4 m.
static func _keys() -> PropPart:
	var part := PropPart.new(CENTIMETER * 1.3)
	part.shine = PropPart.METAL
	part.turn = Transform3D(TO_FRONT, Vector3(0, -1.75, 0))
	part.ring(1.75, 0.32, STEEL, 18, 6)
	_key(part, -0.6, 0.45, GOLD, false)
	_key(part, 0.02, -0.55, STEEL, true)
	_key(part, 0.62, 0.35, GOLD, false)
	return part


## `lean` moves the key along the ring, `yaw` shows more of its side.
static func _key(part: PropPart, lean: float, yaw: float, color: Color, has_cap: bool) -> void:
	var on_ring := Vector3(sin(lean) * 1.75, -1.75 - cos(lean) * 1.75, 0)
	var place := Transform3D(Basis(Vector3.BACK, lean) * Basis(Vector3.UP, yaw), on_ring)
	part.turn = place * Transform3D(TO_FRONT, Vector3(0, -0.7, 0))
	part.shine = PropPart.MATTE if has_cap else PropPart.METAL
	part.lathe([Vector2(0.6, -0.22), Vector2(0.6, 0.22), Vector2(1.3, 0.22), Vector2(1.42, 0.0), Vector2(1.3, -0.22),
			Vector2(0.6, -0.22)], RED if has_cap else color, 12)
	part.shine = PropPart.METAL
	part.turn = place
	part.box(Vector3(0, -3.45, 0), Vector3(0.72, 3.1, 0.32), color, 0.08)
	for i in 3:
		part.box(Vector3(0.5, -3.5 - i * 0.62, 0), Vector3(0.6 - 0.2 * (i % 2), 0.38, 0.28), color)


static func _bike() -> PropPart:
	var part := PropPart.new()
	_bike_wheels(part)
	_bike_frame(part)
	_bike_handlebar(part)
	_bike_details(part)
	return part


static func _bike_wheels(part: PropPart) -> void:
	for axle: Vector3 in [REAR, FRONT]:
		part.turn = Transform3D(TO_SIDE, axle)
		part.shine = PropPart.MATTE
		part.ring(WHEEL_RADIUS - 0.018, 0.018, DARK, 18, 5)
		part.shine = PropPart.METAL
		part.ring(WHEEL_RADIUS - 0.038, 0.007, STEEL, 18, 3)
		part.lathe([Vector2(0, 0.034), Vector2(0.015, 0.034), Vector2(0.015, -0.034), Vector2(0, -0.034)], STEEL, 6)
		for i in 5:
			var spoke := Vector3(cos(PI * i / 5.0), 0, sin(PI * i / 5.0)) * (WHEEL_RADIUS - 0.04)
			part.pipe([-spoke, spoke], 0.0025, STEEL, STEEL, 3)
		# Mudguard.
		part.turn = Transform3D.IDENTITY
		part.shine = PropPart.MATTE
		var from := -0.1 if axle == REAR else 0.75
		var to := 2.2 if axle == REAR else 2.6
		part.pipe(PropPart.arc(axle, Vector3(0, 0, 0.176), Vector3(0, 0.176, 0), from, to, 5), 0.005, CREAM, CREAM, 4,
				Vector3(5, 1, 1))
	for side: float in [-1.0, 1.0]:
		var axle := SIDE_WHEEL * Vector3(side, 1, 1)
		part.turn = Transform3D(TO_SIDE, axle)
		part.lathe([Vector2(0, 0.012), Vector2(0.034, 0.012), Vector2(0.034, -0.012), Vector2(0, -0.012)], CREAM, 8)
		part.ring(0.043, 0.012, DARK, 11, 3)
		part.turn = Transform3D.IDENTITY
		part.shine = PropPart.METAL
		part.pipe([REAR + Vector3(side * 0.03, 0, 0), REAR + Vector3(side * 0.09, -0.01, 0.01),
				axle + Vector3(side * -0.025, 0.02, 0), axle + Vector3(side * 0.018, 0, 0)], 0.008, STEEL, STEEL, 4)
		part.shine = PropPart.MATTE


static func _bike_frame(part: PropPart) -> void:
	part.shine = 0.35
	part.pipe([HEAD_TOP + Vector3(0, 0.015, -0.005), HEAD_LOW - Vector3(0, 0.015, -0.005)], 0.02, RED, RED, 6)
	part.pipe([HEAD_LOW + Vector3(0, 0.01, 0), Vector3(0, 0.22, -0.09), CRANK], 0.017, RED, RED, 6)
	part.pipe([HEAD_TOP, Vector3(0, 0.335, -0.06), Vector3(0, 0.285, 0.03), Vector3(0, 0.275, 0.09)], 0.013, RED, RED, 6)
	part.pipe([CRANK, SEAT], 0.015, RED, RED, 6)
	for side: float in [-1.0, 1.0]:
		var wide := Vector3(side * 0.03, 0, 0)
		part.pipe([CRANK, CRANK + wide + Vector3(0, 0, 0.06), REAR + wide], 0.008, RED, RED, 4)
		part.pipe([Vector3(0, 0.32, 0.11), Vector3(0, 0.3, 0.14) + wide, REAR + wide], 0.007, RED, RED, 4)
		part.pipe([HEAD_LOW + wide * 0.3, HEAD_LOW + wide + Vector3(0, -0.03, -0.01), FRONT + wide], 0.009, RED, RED, 4)
	part.shine = PropPart.METAL
	part.pipe([SEAT, SEAT + Vector3(0, 0.05, 0.018)], 0.01, STEEL, STEEL, 5)
	part.pipe([HEAD_TOP, BAR], 0.01, STEEL, STEEL, 5)
	# Pedals.
	for side: float in [-1.0, 1.0]:
		var arm := CRANK + Vector3(side * 0.05, side * 0.02, side * -0.065)
		part.shine = PropPart.METAL
		part.pipe([CRANK, CRANK + Vector3(side * 0.05, 0, 0), arm], 0.007, STEEL, STEEL, 4)
		part.shine = PropPart.MATTE
		part.box(arm + Vector3(side * 0.035, 0, 0), Vector3(0.055, 0.016, 0.045), DARK)
	# Chain guard.
	part.turn = Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(0.037, 0.156, 0.14))
	part.box(Vector3.ZERO, Vector3(0.012, 0.055, 0.24), CREAM, 0.005)
	# Saddle: wide at the back, narrow nose.
	part.turn = Transform3D.IDENTITY
	var saddle := SEAT + Vector3(0, 0.065, 0.02)
	part.ellipsoid(saddle + Vector3(0, 0, 0.025), Vector3(0.058, 0.022, 0.05), LEATHER, Basis.IDENTITY, 8, 4)
	part.ellipsoid(saddle + Vector3(0, -0.002, -0.03), Vector3(0.026, 0.018, 0.07), LEATHER, Basis.IDENTITY, 6, 4)


static func _bike_handlebar(part: PropPart) -> void:
	part.shine = PropPart.METAL
	var bar := PackedVector3Array()
	for i in 7:
		var t := i / 3.0 - 1.0
		bar.append(BAR + Vector3(t * 0.17, 0.045 * smoothstep(0.1, 0.8, absf(t)), 0.075 * t * t))
	part.pipe(bar, 0.009, STEEL, STEEL, 5)
	# Bell.
	part.turn = Transform3D(Basis(Vector3.RIGHT, 0.2), BAR + Vector3(0.075, 0.045, 0.01))
	part.lathe([Vector2(0, 0.028), Vector2(0.006, 0.026), Vector2(0.007, 0.02), Vector2(0.018, 0.016),
			Vector2(0.027, -0.004), Vector2(0, -0.004)], BRASS, 8)
	# Lamp.
	part.turn = Transform3D(TO_FRONT, Vector3(0, 0.4, -0.2))
	part.lathe([Vector2(0.026, 0.045), Vector2(0.028, 0.035), Vector2(0.02, 0.005), Vector2(0, -0.005)], STEEL, 8)
	part.shine = PropPart.MATTE
	part.lathe([Vector2(0, 0.051), Vector2(0.016, 0.049), Vector2(0.026, 0.044)], Color("fff3c4"), 8)
	part.turn = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		var end := BAR + Vector3(side * 0.17, 0.045, 0.075)
		var along := Vector3(side * 0.8, 0.05, 0.65).normalized()
		part.pipe([end - along * 0.03, end + along * 0.035], 0.015, CREAM, RED, 6)
		# Ribbons that flutter from the grips.
		for i in 3:
			var ribbon: Color = [RED, CREAM, ORANGE][i]
			var tip := end + along * 0.035
			var drop := Vector3(side * (0.02 + i * 0.012), -0.05 - i * 0.008, 0.05 - i * 0.02)
			part.pipe([tip, tip + drop * 0.5 + Vector3(side * 0.012, 0.015, 0.008), tip + drop], 0.003, ribbon, ribbon, 3)


static func _bike_details(part: PropPart) -> void:
	# Carrier and rear reflector.
	part.shine = PropPart.METAL
	for side: float in [-1.0, 1.0]:
		part.pipe([Vector3(side * 0.02, 0.355, 0.14), Vector3(side * 0.035, 0.355, 0.2), Vector3(side * 0.035, 0.355, 0.36)],
				0.005, STEEL, STEEL, 4)
		part.pipe([Vector3(side * 0.035, 0.355, 0.33), REAR + Vector3(side * 0.036, 0, 0)], 0.004, STEEL, STEEL, 3)
	for z: float in [0.25, 0.355]:
		part.pipe([Vector3(-0.035, 0.355, z), Vector3(0.035, 0.355, z)], 0.004, STEEL, STEEL, 3)
	part.shine = PropPart.MATTE
	part.box(Vector3(0, 0.345, 0.367), Vector3(0.05, 0.026, 0.012), RED, 0.003)
	# Flag on a long pole.
	var foot := REAR + Vector3(-0.045, 0, 0.02)
	var top := foot + Vector3(0, 0.78, 0.06)
	part.pipe([foot, top], 0.004, CREAM, CREAM, 4)
	part.ellipsoid(top, Vector3.ONE * 0.011, RED, Basis.IDENTITY, 6, 3)
	part.pennant([top - Vector3(0, 0.01, 0), top - Vector3(0, 0.125, 0.009), top + Vector3(0.015, -0.07, 0.17)], ORANGE)
	# Golden badge of a proud owner.
	part.shine = PropPart.METAL
	part.turn = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, PI / 2.0), HEAD_LOW + Vector3(0, 0.012, -0.016))
	part.lathe([Vector2(0, 0.008), Vector2(0.013, 0.006), Vector2(0.015, 0)], BRASS, 7)
