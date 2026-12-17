class_name PropPart
extends BoonePart
## A BoonePart for small things: shapes can be turned, modelled in centimeters and made shiny.

const MATTE: float = 0.0
const METAL: float = 1.0
## Corners sharper than this (cosine) stay sharp in a lathe.
const SMOOTH_LIMIT: float = 0.6

## Place of everything that is added next.
var turn: Transform3D = Transform3D.IDENTITY
var shine: float = MATTE
var _unit: float


func _init(unit: float = 1.0) -> void:
	super()
	_unit = unit


func _vertex(at: Vector3, color: Color, uv: Vector2) -> void:
	super(turn * at * _unit, Color(color, shine), uv)


## Turns a profile of (radius, y) around the Y axis. The outside is on the left of its direction:
## a profile that runs from top to bottom is seen from outside.
func lathe(profile: PackedVector2Array, color: Color, segments: int = 12) -> void:
	_group += 1
	for i in profile.size() - 1:
		var from := profile[i]
		var to := profile[i + 1]
		var step := (to - from).normalized()
		if i > 0 and step.dot((from - profile[i - 1]).normalized()) < SMOOTH_LIMIT:
			_group += 1
		for j in segments:
			var a := TAU * j / segments
			var b := TAU * ((j + 1) % segments) / segments
			var middle := TAU * (j + 0.5) / segments
			var corners: PackedVector3Array = [_spin(from, a), _spin(from, b), _spin(to, b), _spin(to, a)]
			_quad(corners, _spin(Vector2(-step.y, step.x), middle), color, NO_UV)


func _spin(point: Vector2, angle: float) -> Vector3:
	return Vector3(cos(angle) * point.x, point.y, sin(angle) * point.x)


## Closes a round shape with as few triangles as possible.
func _cap(row: PackedVector3Array, outward: Vector3, tint: Color) -> void:
	for j in range(1, row.size() - 2):
		_triangle([row[0], row[j], row[j + 1]], outward, [tint, tint, tint], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## Ring around the Y axis.
func ring(radius: float, thickness: float, color: Color, segments: int = 16, sides: int = 6) -> void:
	var profile := PackedVector2Array()
	for i in sides + 1:
		var angle := -TAU * (i % sides) / sides
		profile.append(Vector2(radius + cos(angle) * thickness, sin(angle) * thickness))
	lathe(profile, color, segments)


## Round bar along a path with closed ends. `stretch` makes it wider or flatter per axis.
func pipe(path: PackedVector3Array, radius: float, color: Color, end_color: Color = color, segments: int = 6,
		stretch: Vector3 = Vector3.ONE) -> void:
	_group += 1
	var rows: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i == 0:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK)
		side = (side - along * side.dot(along)).normalized()
		var up := side.cross(along)
		var row := PackedVector3Array()
		for j in segments + 1:
			var angle := TAU * (j % segments) / segments
			row.append(path[i] + (side * cos(angle) + up * sin(angle)) * radius * stretch)
		rows.append(row)
	for i in path.size() - 1:
		for j in segments:
			var corners: PackedVector3Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			_quad(corners, (corners[0] + corners[2] - path[i] - path[i + 1]) * 0.5, color, NO_UV)
	_group += 1
	_cap(rows[0], path[0] - path[1], end_color)
	_group += 1
	_cap(rows[-1], path[-1] - path[-2], end_color)


## Box with slanted edges.
func box(center: Vector3, size: Vector3, color: Color, bevel: float = 0.0) -> void:
	var outer := size * 0.5
	var inner := outer - Vector3.ONE * bevel
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for s: float in [-1.0, 1.0]:
			var face := PackedVector3Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at := Vector3.ZERO
				at[axis] = s * outer[axis]
				at[u] = corner.x * inner[u]
				at[v] = corner.y * inner[v]
				face.append(center + at)
			_group += 1
			_quad(face, (face[0] + face[2]) * 0.5 - center, color, NO_UV)
			if bevel <= 0.0:
				continue
			# The edge between this side and the next axis.
			for t: float in [-1.0, 1.0]:
				var edge := PackedVector3Array()
				for end: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
					var at := Vector3.ZERO
					at[axis] = s * (inner[axis] if end.x > 0.0 else outer[axis])
					at[u] = t * (outer[u] if end.x > 0.0 else inner[u])
					at[v] = end.y * inner[v]
					edge.append(center + at)
				_group += 1
				_quad(edge, (edge[0] + edge[2]) * 0.5 - center, color, NO_UV)
	if bevel <= 0.0:
		return
	for i in 8:
		var sign_at := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var points := PackedVector3Array()
		for axis in 3:
			var at := inner
			at[axis] = outer[axis]
			points.append(center + at * sign_at)
		_group += 1
		_triangle(points, sign_at, [color, color, color], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## Thin triangle that can be seen from both sides.
func pennant(points: PackedVector3Array, color: Color) -> void:
	var normal := (points[1] - points[0]).cross(points[2] - points[0])
	for side: float in [-1.0, 1.0]:
		_group += 1
		_triangle(points, normal * side, [color, color, color], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


## Part of a circle. An angle of 0 points along `right`, a quarter turn along `up`.
static func arc(center: Vector3, right: Vector3, up: Vector3, from: float, to: float, steps: int) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in steps + 1:
		var angle := lerpf(from, to, float(i) / steps)
		path.append(center + right * cos(angle) + up * sin(angle))
	return path
