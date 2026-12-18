class_name FishingRod
extends Node3D
## The rod, the float, the line and the fish on the hook, built from simple shapes. The rod points along -Z,
## its origin is the grip.

const LENGTH: float = 2.6
const BUTT: float = 0.28
const TIP := Vector3(0, 0, BUTT - LENGTH)
## Place of the left hand, on the reel.
const REEL := Vector3(-0.05, -0.05, -0.14)
const LINE_PARTS: int = 10
const BLANK := Color("2f3b36")
const CORK := Color("b08a5a")
const STEEL := Color("5a5f66")
const FLOAT_TOP := Color("ff4a1c")
const FLOAT_BODY := Color("f4f1e6")
const LINE := Color(0.92, 0.94, 0.9, 0.75)
const RING := Color(0.9, 0.96, 1.0)
const RING_SECONDS: float = 1.6

## The float, in world space.
var bobber: Node3D = null
## The catch that hangs on the line, in world space.
var fish: Node3D = null

var _line: MeshInstance3D = null
var _line_mesh := ImmediateMesh.new()
var _rings: Array[MeshInstance3D] = []
var _ring_age: PackedFloat32Array = [INF, INF, INF]
var _fish_body: MeshInstance3D = null


func _ready() -> void:
	_add(self, _cylinder(0.004, 0.011, LENGTH), BLANK, Vector3(0, 0, BUTT - LENGTH * 0.5), -PI * 0.5)
	_add(self, _cylinder(0.016, 0.018, 0.46), CORK, Vector3(0, 0, BUTT - 0.23), -PI * 0.5)
	var reel := _add(self, _cylinder(0.04, 0.04, 0.035), STEEL, Vector3(0, -0.05, -0.14), 0.0)
	reel.rotation.z = PI * 0.5

	bobber = _create_world_node()
	var body := SphereMesh.new()
	body.radius = 0.05
	body.height = 0.14
	body.radial_segments = 10
	body.rings = 5
	_add(bobber, body, FLOAT_BODY, Vector3.ZERO, 0.0)
	_add(bobber, _cylinder(0.012, 0.018, 0.16), FLOAT_TOP, Vector3(0, 0.12, 0), 0.0)

	fish = _create_world_node()
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 10
	shape.rings = 5
	_fish_body = _add(fish, shape, Color.WHITE, Vector3(0, -0.5, 0), 0.0)
	_fish_body.scale = Vector3(0.14, 1.0, 0.3)
	var tail := PrismMesh.new()
	tail.size = Vector3(0.3, 0.28, 0.03)
	var fin := _add(fish, tail, Color.WHITE, Vector3(0, -1.08, 0), 0.0)
	fin.rotation.y = PI * 0.5
	fin.material_override = _fish_body.material_override

	_line = MeshInstance3D.new()
	_line.top_level = true
	_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.mesh = _line_mesh
	_line.material_override = _material(LINE, true)
	add_child(_line)
	for i: int in _ring_age.size():
		var torus := TorusMesh.new()
		torus.inner_radius = 0.9
		torus.outer_radius = 1.0
		torus.rings = 24
		torus.ring_segments = 3
		var ring := MeshInstance3D.new()
		ring.top_level = true
		ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.mesh = torus
		ring.material_override = _material(RING, true)
		ring.hide()
		add_child(ring)
		_rings.append(ring)
	put_away()


func put_away() -> void:
	hide()
	bobber.hide()
	fish.hide()
	_line.hide()
	for ring in _rings:
		ring.hide()
	_ring_age.fill(INF)


func get_tip() -> Vector3:
	return global_transform * TIP


## Size and colour of the catch. length is in meters.
func show_fish(color: Color, length: float) -> void:
	(_fish_body.material_override as StandardMaterial3D).albedo_color = color
	fish.scale = Vector3.ONE * length
	fish.show()
	fish.reset_physics_interpolation()


## Starts a ring on the water at a point.
func add_ring(at: Vector3) -> void:
	var oldest := 0
	for i: int in _ring_age.size():
		if _ring_age[i] > _ring_age[oldest]:
			oldest = i
	_ring_age[oldest] = 0.0
	_rings[oldest].global_position = at
	_rings[oldest].show()


## Draws the line from the tip to a point, hanging down by sag meters, and lets the rings grow.
func update_line(to: Vector3, sag: float, delta: float) -> void:
	for i: int in _rings.size():
		if _ring_age[i] > RING_SECONDS:
			_rings[i].hide()
			continue
		_ring_age[i] += delta
		var share := _ring_age[i] / RING_SECONDS
		_rings[i].scale = Vector3(0.15 + share * 0.9, 0.02, 0.15 + share * 0.9)
		(_rings[i].material_override as StandardMaterial3D).albedo_color = Color(RING, 0.55 * (1.0 - share))
	_line_mesh.clear_surfaces()
	_line.visible = visible
	if not visible:
		return
	var from := get_global_transform_interpolated() * TIP
	var middle := from.lerp(to, 0.5) + Vector3.DOWN * sag
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in LINE_PARTS + 1:
		var share := float(i) / LINE_PARTS
		_line_mesh.surface_add_vertex(from.lerp(middle, share).lerp(middle.lerp(to, share), share))
	_line_mesh.surface_end()


func _create_world_node() -> Node3D:
	var node := Node3D.new()
	node.top_level = true
	add_child(node)
	return node


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


static func _material(color: Color, is_clear: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if is_clear:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


static func _add(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, pitch: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(color)
	part.position = at
	part.rotation.x = pitch
	parent.add_child(part)
	return part
