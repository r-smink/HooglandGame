class_name MeshKit
extends RefCounted
## Builds simple meshes with vertex colors. Used by the asset builder only.

var _vertices: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _colors: PackedColorArray = []
var _uvs: PackedVector2Array = []
var _uv2s: PackedVector2Array = []
## Written to every next vertex, see the shaders.
var uv: Vector2 = Vector2.ZERO
var uv2: Vector2 = Vector2.ZERO
## Applied to every next shape.
var pose: Transform3D = Transform3D.IDENTITY


## A triangle that faces away from a point, or keeps its order when inside is infinite.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3 = Vector3.INF) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if inside.is_finite() and normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		normal = -normal
		var swap := b
		b = c
		c = swap
	for point: Vector3 in [a, b, c]:
		_vertices.append(pose * point)
		_normals.append((pose.basis * normal).normalized())
		_colors.append(color)
		_uvs.append(uv)
		_uv2s.append(uv2)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, inside: Vector3 = Vector3.INF) -> void:
	tri(a, b, c, color, inside)
	tri(a, c, d, color, inside)


## A leaf with another color at the foot, for crops.
func blade(a: Vector3, b: Vector3, c: Vector3, low: Color, high: Color) -> void:
	tri(a, b, c, low)
	_colors[-1] = high


func box(center: Vector3, size: Vector3, color: Color, turn: Vector3 = Vector3.ZERO) -> void:
	var half := size * 0.5
	var low: PackedVector3Array = [Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
			Vector3(half.x, -half.y, half.z), Vector3(-half.x, -half.y, half.z)]
	var high: PackedVector3Array = []
	for point in low:
		high.append(point + Vector3(0, size.y, 0))
	var before := pose
	pose = pose * Transform3D(Basis.from_euler(turn), center)
	tube([low, high], color)
	pose = before


## Connects rings of points and closes both ends. Smooth gives rounded shading.
func tube(rings: Array[PackedVector3Array], color: Color, smooth: bool = false, caps: bool = true) -> void:
	var first := _vertices.size()
	for i in rings.size() - 1:
		var lower := rings[i]
		var upper := rings[i + 1]
		var middle := (_middle(lower) + _middle(upper)) * 0.5
		for j in lower.size():
			var k := (j + 1) % lower.size()
			quad(lower[j], lower[k], upper[k], upper[j], color, middle)
	if smooth:
		_smooth_from(first)
	if caps:
		var inner := (_middle(rings[0]) + _middle(rings[-1])) * 0.5
		for ring: PackedVector3Array in [rings[0], rings[-1]]:
			var center := _middle(ring)
			for j in ring.size():
				tri(center, ring[j], ring[(j + 1) % ring.size()], color, inner)


## A cylinder or cone along an axis: 0 is x, 1 is y, 2 is z.
func cylinder(center: Vector3, axis: int, length: float, radius: float, color: Color,
		end_radius: float = -1.0, segments: int = 12) -> void:
	var rings: Array[PackedVector3Array] = []
	for side: float in [-0.5, 0.5]:
		var size := radius if side < 0.0 or end_radius < 0.0 else end_radius
		rings.append(circle(center + Vector3.ZERO, axis, side * length, size, segments))
	tube(rings, color, segments >= 10)


func circle(center: Vector3, axis: int, along: float, radius: float, segments: int) -> PackedVector3Array:
	var result: PackedVector3Array = []
	for i in segments:
		var angle := TAU * (i + 0.5) / segments
		var point := Vector3.ZERO
		point[axis] = along
		point[(axis + 1) % 3] = cos(angle) * radius
		point[(axis + 2) % 3] = sin(angle) * radius
		result.append(center + point)
	return result


## An upright ellipse at a z position, for bodies of animals.
static func oval(center: Vector3, half_width: float, half_height: float, segments: int = 8) -> PackedVector3Array:
	var result: PackedVector3Array = []
	for i in segments:
		var angle := TAU * (i + 0.5) / segments
		result.append(center + Vector3(cos(angle) * half_width, sin(angle) * half_height, 0.0))
	return result


func get_triangle_count() -> int:
	return int(_vertices.size() / 3.0)


## Adds what was built so far as a surface and starts a new one.
func commit(mesh: ArrayMesh, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _vertices.size():
		tool.set_normal(_normals[i])
		tool.set_color(_colors[i])
		tool.set_uv(_uvs[i])
		tool.set_uv2(_uv2s[i])
		tool.add_vertex(_vertices[i])
	tool.index()
	tool.set_material(material)
	tool.commit(mesh)
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_uvs.clear()
	_uv2s.clear()


func _smooth_from(first: int) -> void:
	var sums: Dictionary[Vector3, Vector3] = {}
	for i in range(first, _vertices.size()):
		var key := _vertices[i].snappedf(0.001)
		sums[key] = sums.get(key, Vector3.ZERO) + _normals[i]
	for i in range(first, _vertices.size()):
		_normals[i] = sums[_vertices[i].snappedf(0.001)].normalized()


static func _middle(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in ring:
		sum += point
	return sum / ring.size()
