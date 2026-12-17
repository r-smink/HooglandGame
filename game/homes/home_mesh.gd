class_name HomeMesh
extends RefCounted
## Collects the shapes, colliders, lights and texts of one interior as plain data, so it can be
## filled in a thread. commit() turns everything into a few nodes on the main thread.

const PLAIN: StringName = &"plain"
const GLOW: StringName = &"glow"
const GLASS: StringName = &"glass"
const MATERIALS: Dictionary[StringName, String] = {
	&"plain": "res://homes/materials/plain.tres",
	&"glow": "res://homes/materials/glow.tres",
	&"glass": "res://homes/materials/glass.tres",
	&"planks": "res://homes/materials/planks.tres",
	&"floor_tiles": "res://homes/materials/floor_tiles.tres",
	&"concrete": "res://homes/materials/concrete.tres",
	&"brick": "res://homes/materials/brick.tres",
}


class Surface:
	var vertices: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	var indices: PackedInt32Array = []


## Brightness of all lamps together.
const LIGHT_SCALE: float = 0.85

## Shapes are placed relative to this.
var pen: Transform3D = Transform3D.IDENTITY

var _surfaces: Dictionary[StringName, Surface] = {}
## Each collider is [Transform3D, size, layer].
var _colliders: Array[Array] = []
var _lights: Array[Dictionary] = []
var _labels: Array[Dictionary] = []

static var _box_corners: PackedVector3Array = []
static var _flat_indices: PackedInt32Array = []
static var _bevel_indices: PackedInt32Array = []


static func _static_init() -> void:
	for corner in 8:
		_box_corners.append(Vector3(
				1.0 if corner & 1 else -1.0, 1.0 if corner & 2 else -1.0, 1.0 if corner & 4 else -1.0))
	# Vertex index is corner * 3 + axis of the face it belongs to.
	for axis in 3:
		var u := 1 << ((axis + 1) % 3)
		var v := 1 << ((axis + 2) % 3)
		for side: int in [0, 1 << axis]:
			_add_quad(_flat_indices, [side * 3 + axis, (side | u) * 3 + axis,
					(side | u | v) * 3 + axis, (side | v) * 3 + axis])
		# The edges that run along this axis.
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		for edge: int in [0, u, v, u | v]:
			var far := edge | (1 << axis)
			_add_quad(_bevel_indices, [edge * 3 + a, far * 3 + a, far * 3 + b, edge * 3 + b])
	for corner in 8:
		_add_triangle(_bevel_indices, corner * 3, corner * 3 + 1, corner * 3 + 2)


static func _unit_vertex(index: int) -> Vector3:
	@warning_ignore("integer_division")
	var corner := _box_corners[index / 3]
	var at := corner * 0.8
	at[index % 3] = corner[index % 3]
	return at


static func _add_triangle(target: PackedInt32Array, a: int, b: int, c: int) -> void:
	var pa := _unit_vertex(a)
	var pb := _unit_vertex(b)
	var pc := _unit_vertex(c)
	# Godot sees clockwise triangles as front faces.
	if (pb - pa).cross(pc - pa).dot(pa + pb + pc) > 0.0:
		target.append_array([a, c, b])
	else:
		target.append_array([a, b, c])


static func _add_quad(target: PackedInt32Array, q: PackedInt32Array) -> void:
	_add_triangle(target, q[0], q[1], q[2])
	_add_triangle(target, q[0], q[2], q[3])


# --- Shapes ---------------------------------------------------------------------------------

## Box with soft edges. `sides` gives the color per face: +X, -X, +Y, -Y, +Z, -Z.
func box(center: Vector3, size: Vector3, color: Color, bevel: float = 0.0, surface: StringName = PLAIN,
		sides: PackedColorArray = [], turn: Basis = Basis.IDENTITY) -> void:
	var target := _get_surface(surface)
	var first := target.vertices.size()
	var half := size * 0.5
	var soft := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.9)
	var at := pen * Transform3D(turn, center)
	for corner in 8:
		var sign_of := _box_corners[corner]
		for axis in 3:
			var local := sign_of * (half - Vector3.ONE * soft)
			local[axis] = sign_of[axis] * half[axis]
			target.vertices.append(at * local)
			target.normals.append(at.basis[axis] * sign_of[axis])
			target.colors.append(color if sides.is_empty() else sides[axis * 2 + (0 if sign_of[axis] > 0.0 else 1)])
	for index in _flat_indices:
		target.indices.append(first + index)
	if soft > 0.0:
		for index in _bevel_indices:
			target.indices.append(first + index)


## Upright cylinder or cone, standing on `base`.
func cylinder(base: Vector3, radius: float, height: float, color: Color, top_radius: float = -1.0,
		segments: int = 14, surface: StringName = PLAIN, turn: Basis = Basis.IDENTITY) -> void:
	var target := _get_surface(surface)
	var upper := radius if top_radius < 0.0 else top_radius
	var at := pen * Transform3D(turn, base)
	var first := target.vertices.size()
	var lean := (radius - upper) / maxf(height, 0.001)
	for i in segments + 1:
		var angle := TAU * i / segments
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var normal := at.basis * Vector3(out.x, lean, out.z).normalized()
		_add_vertex(target, at * (out * radius), normal, color)
		_add_vertex(target, at * (out * upper + Vector3.UP * height), normal, color)
	for i in segments:
		var a := first + i * 2
		target.indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	for cap in 2:
		var middle := target.vertices.size()
		var normal := at.basis.y * (1.0 if cap == 1 else -1.0)
		_add_vertex(target, at * Vector3(0.0, height * cap, 0.0), normal, color)
		for i in segments + 1:
			_add_vertex(target, target.vertices[first + i * 2 + cap], normal, color)
		for i in segments:
			if cap == 1:
				target.indices.append_array([middle, middle + 1 + i, middle + 2 + i])
			else:
				target.indices.append_array([middle, middle + 2 + i, middle + 1 + i])


func ball(center: Vector3, radii: Vector3, color: Color, segments: int = 12, rings: int = 8,
		surface: StringName = PLAIN) -> void:
	var target := _get_surface(surface)
	var at := pen * Transform3D(Basis.IDENTITY, center)
	var first := target.vertices.size()
	for i in rings + 1:
		var polar := PI * i / rings
		for j in segments + 1:
			var around := TAU * j / segments
			var unit := Vector3(sin(polar) * cos(around), cos(polar), sin(polar) * sin(around))
			_add_vertex(target, at * (unit * radii), (at.basis * (unit / radii)).normalized(), color)
	var row := segments + 1
	for i in rings:
		for j in segments:
			var a := first + i * row + j
			target.indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])


## Flat quad. Points run clockwise when seen from the front.
func quad(points: PackedVector3Array, normal: Vector3, color: Color, surface: StringName) -> void:
	var target := _get_surface(surface)
	var first := target.vertices.size()
	for point in points:
		_add_vertex(target, pen * point, pen.basis * normal, color)
	target.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func collider(center: Vector3, size: Vector3, layer: int, turn: Basis = Basis.IDENTITY) -> void:
	_colliders.append([pen * Transform3D(turn, center), size, layer])


func light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	_lights.append({"at": pen * at, "color": color, "energy": energy, "reach": reach})


## Text that faces +Z.
func label(text: String, at: Vector3, height: float, color: Color) -> void:
	_labels.append({"text": text, "at": pen * Transform3D(Basis.IDENTITY, at), "height": height, "color": color})


func get_collider_count() -> int:
	return _colliders.size()


func get_triangle_count() -> int:
	var total := 0
	for surface: Surface in _surfaces.values():
		total += surface.indices.size()
	@warning_ignore("integer_division")
	return total / 3


func _get_surface(surface: StringName) -> Surface:
	if not _surfaces.has(surface):
		_surfaces[surface] = Surface.new()
	return _surfaces[surface]


func _add_vertex(target: Surface, at: Vector3, normal: Vector3, color: Color) -> void:
	target.vertices.append(at)
	target.normals.append(normal)
	target.colors.append(color)


# --- Nodes ----------------------------------------------------------------------------------

func commit() -> Node3D:
	var root := Node3D.new()
	var mesh := ArrayMesh.new()
	for key in _surfaces:
		var surface := _surfaces[key]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.vertices
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_COLOR] = surface.colors
		arrays[Mesh.ARRAY_INDEX] = surface.indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load(MATERIALS[key]))
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)
	_commit_colliders(root)
	for data in _lights:
		var lamp := OmniLight3D.new()
		lamp.position = data["at"]
		lamp.light_color = data["color"]
		lamp.light_energy = float(data["energy"]) * LIGHT_SCALE
		lamp.omni_range = data["reach"]
		lamp.light_specular = 0.3
		root.add_child(lamp)
	for data in _labels:
		var text := Label3D.new()
		text.text = data["text"]
		text.transform = data["at"]
		text.font_size = 96
		text.outline_size = 0
		text.pixel_size = float(data["height"]) / 96.0
		text.modulate = data["color"]
		text.double_sided = false
		root.add_child(text)
	return root


func _commit_colliders(root: Node3D) -> void:
	var bodies: Dictionary[int, StaticBody3D] = {}
	for data in _colliders:
		var layer: int = data[2]
		if not bodies.has(layer):
			var body := StaticBody3D.new()
			body.collision_layer = layer
			body.collision_mask = 0
			bodies[layer] = body
		var shape := BoxShape3D.new()
		shape.size = data[1]
		var node := CollisionShape3D.new()
		node.shape = shape
		node.transform = data[0]
		bodies[layer].add_child(node)
	for body: StaticBody3D in bodies.values():
		root.add_child(body)
