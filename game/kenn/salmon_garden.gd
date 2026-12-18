class_name SalmonGarden
extends Node3D
## The back garden of Kenn: a smoker with a little chimney, a stack of wood, a garden table with two chairs and a
## crate of beer. Built from boxes and tubes, and put on the ground as soon as the world below it is loaded.

const POINT: StringName = &"kenn_garden"
const PROMPT: String = "SALMON_PROMPT_SMOKE"
## Places as seen from the point, looking away from the house: x to the right, -z ahead.
const SMOKER := Vector3(0, 0, -1.8)
const WOOD := Vector3(1.5, 0, -1.9)
const TABLE := Vector3(-1.7, 0, 0.9)
const CHAIR_REACH: float = 0.95
const CRATE := Vector3(-1.7, 0, -0.05)
## Where the hero stands to smoke, looking at the smoker.
const HERO := Vector3(0, 0, -0.95)
## Where the host stands, and the turn of the body in degrees.
const HOST := Vector3(-1.15, 0, -1.35)
const HOST_YAW: float = -70.0
const ZONE_SIZE := Vector3(1.6, 2.0, 1.6)
const CHIMNEY_TOP := Vector3(0.16, 1.78, -0.08)

const STEEL := Color(0.24, 0.25, 0.27)
const BRIGHT := Color(0.66, 0.68, 0.7)
const WOOD_LIGHT := Color(0.62, 0.45, 0.27)
const WOOD_DARK := Color(0.4, 0.27, 0.15)
const BARK := Color(0.3, 0.21, 0.13)
const CRATE_COLOR := Color(0.18, 0.42, 0.24)
const GLASS := Color(0.32, 0.2, 0.08)
const SMOKE := Color(0.82, 0.82, 0.8, 0.34)

var zone: Interactable = null

var _is_snapped: bool = false
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _props: Node3D = null
var _solid: StaticBody3D = null
var _smoke: CPUParticles3D = null


## The middle of the garden, looking away from the house.
static func get_place() -> Transform3D:
	return WorldPoints.resolve(POINT)


## Where the host stands on an evening, as a place in the world.
static func get_host_place() -> Transform3D:
	return get_place() * Transform3D(Basis(Vector3.UP, deg_to_rad(HOST_YAW)), HOST)


func _ready() -> void:
	global_transform = get_place()
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = PhysicsLayers.PROPS
	_solid.collision_mask = 0
	add_child(_solid)
	_build_smoker()
	_build_wood()
	_build_table()
	_build_crate()
	_build_zone()
	_build_smoke()


func _physics_process(_delta: float) -> void:
	_snap_to_ground()


func is_smoking() -> bool:
	return _smoke.emitting


## Smoke from the chimney: thin while the fire waits, thick while the salmon is in.
func set_smoke(is_on: bool, is_thick: bool = false) -> void:
	_smoke.emitting = is_on
	_smoke.speed_scale = 1.5 if is_thick else 0.8


## Everything stands on y 0 until the ground below it is loaded.
func _snap_to_ground() -> void:
	if _is_snapped or not is_inside_tree():
		return
	var at := global_transform * SMOKER
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_is_snapped = true
		global_position.y = (hit["position"] as Vector3).y


## A steel cabinet on four legs, with a door, a dial, a flap and a chimney.
func _build_smoker() -> void:
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.2, 0.2]:
			_add_tube(SMOKER + Vector3(x, 0, z), SMOKER + Vector3(x, 0.32, z), 0.025, STEEL)
	_add_box(SMOKER + Vector3(0, 0.9, 0), Vector3(0.62, 1.16, 0.5), STEEL, 0.0)
	# The door looks at the hero.
	_add_box(SMOKER + Vector3(0, 0.93, 0.255), Vector3(0.52, 0.98, 0.02), Color(0.3, 0.31, 0.33), 0.0)
	_add_box(SMOKER + Vector3(0.2, 0.95, 0.28), Vector3(0.03, 0.2, 0.03), BRIGHT, 0.0)
	_add_tube(SMOKER + Vector3(-0.08, 1.2, 0.262), SMOKER + Vector3(-0.08, 1.2, 0.275), 0.06, BRIGHT)
	# The drawer for the wood, at the bottom.
	_add_box(SMOKER + Vector3(0, 0.4, 0.262), Vector3(0.46, 0.1, 0.02), Color(0.16, 0.16, 0.17), 0.0)
	_add_box(SMOKER + Vector3(0, 0.4, 0.28), Vector3(0.14, 0.025, 0.025), BRIGHT, 0.0)
	_add_tube(SMOKER + Vector3(0.16, 1.48, -0.08), SMOKER + CHIMNEY_TOP, 0.05, STEEL)
	_add_tube(SMOKER + CHIMNEY_TOP + Vector3(0, 0.03, 0), SMOKER + CHIMNEY_TOP + Vector3(0, 0.05, 0), 0.085, STEEL)
	# The flap on top.
	_add_box(SMOKER + Vector3(-0.14, 1.495, 0.02), Vector3(0.2, 0.02, 0.16), BRIGHT, 0.2)
	_add_collider(SMOKER + Vector3(0, 0.75, 0), Vector3(0.66, 1.5, 0.54))


## Logs in three layers, between two posts.
func _build_wood() -> void:
	var radius := 0.075
	for layer in 3:
		for index in 5 - layer:
			var x := (index - (4 - layer) * 0.5) * radius * 2.05
			var y := radius + layer * radius * 1.8
			_add_tube(WOOD + Vector3(x, y, -0.25), WOOD + Vector3(x, y, 0.25), radius, BARK if (index + layer) % 2 == 0 else WOOD_DARK)
	for x: float in [-0.44, 0.44]:
		_add_box(WOOD + Vector3(x, 0.26, 0), Vector3(0.05, 0.52, 0.05), WOOD_LIGHT, 0.0)
	# A hatchet block with a few chips beside it.
	_add_tube(WOOD + Vector3(0.85, 0, 0.35), WOOD + Vector3(0.85, 0.34, 0.35), 0.19, WOOD_LIGHT)
	_add_box(WOOD + Vector3(0.6, 0.015, 0.7), Vector3(0.14, 0.03, 0.05), WOOD_LIGHT, 0.6)
	_add_box(WOOD + Vector3(0.45, 0.015, 0.5), Vector3(0.1, 0.03, 0.04), WOOD_LIGHT, 2.1)
	_add_collider(WOOD + Vector3(0, 0.25, 0), Vector3(0.95, 0.5, 0.55))
	_add_collider(WOOD + Vector3(0.85, 0.17, 0.35), Vector3(0.36, 0.34, 0.36))


## A garden table of planks with a chair at both ends, two bottles and a plate.
func _build_table() -> void:
	_add_box(TABLE + Vector3(0, 0.72, 0), Vector3(1.2, 0.05, 0.75), WOOD_LIGHT, 0.0)
	for x: float in [-0.52, 0.52]:
		for z: float in [-0.3, 0.3]:
			_add_box(TABLE + Vector3(x, 0.35, z), Vector3(0.06, 0.7, 0.06), WOOD_DARK, 0.0)
	for side: float in [-1.0, 1.0]:
		var seat := TABLE + Vector3(side * CHAIR_REACH, 0, 0)
		_add_box(seat + Vector3(0, 0.44, 0), Vector3(0.44, 0.04, 0.44), WOOD_LIGHT, 0.0)
		_add_box(seat + Vector3(side * 0.21, 0.72, 0), Vector3(0.04, 0.52, 0.44), WOOD_LIGHT, 0.0)
		for x: float in [-0.19, 0.19]:
			for z: float in [-0.19, 0.19]:
				_add_box(seat + Vector3(x, 0.21, z), Vector3(0.04, 0.42, 0.04), WOOD_DARK, 0.0)
		_add_bottle(TABLE + Vector3(side * 0.32, 0.745, 0.12 * side))
	# The plate for the salmon.
	_add_tube(TABLE + Vector3(0, 0.745, -0.05), TABLE + Vector3(0, 0.76, -0.05), 0.15, Color(0.92, 0.91, 0.87))
	_add_collider(TABLE + Vector3(0, 0.37, 0), Vector3(1.2, 0.74, 0.75))
	for side: float in [-1.0, 1.0]:
		_add_collider(TABLE + Vector3(side * CHAIR_REACH, 0.24, 0), Vector3(0.44, 0.48, 0.44))


## A plain crate with the necks of the bottles sticking out. No label: it is nobody's brand.
func _build_crate() -> void:
	_add_box(CRATE + Vector3(0, 0.13, 0), Vector3(0.4, 0.26, 0.3), CRATE_COLOR, 0.25)
	var turn := Basis(Vector3.UP, 0.25)
	for column in 4:
		for row in 3:
			var at := turn * Vector3((column - 1.5) * 0.09, 0, (row - 1.0) * 0.09)
			_add_tube(CRATE + at + Vector3(0, 0.24, 0), CRATE + at + Vector3(0, 0.32, 0), 0.017, GLASS)
	_add_collider(CRATE + Vector3(0, 0.14, 0), Vector3(0.44, 0.28, 0.36))


func _add_bottle(at: Vector3) -> void:
	_add_tube(at, at + Vector3(0, 0.15, 0), 0.03, GLASS)
	_add_tube(at + Vector3(0, 0.15, 0), at + Vector3(0, 0.23, 0), 0.013, GLASS)


## The zone in front of the smoker with "E - Zalm roken".
func _build_zone() -> void:
	zone = Interactable.new()
	zone.name = "Zone"
	zone.prompt_key = PROMPT
	zone.enabled = false
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ZONE_SIZE
	shape.shape = box
	shape.position.y = ZONE_SIZE.y * 0.5
	zone.add_child(shape)
	zone.position = HERO
	add_child(zone)


## Soft grey puffs that rise from the chimney and fade.
func _build_smoke() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = fade
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 64
	puff.height = 64
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = material
	var life := Gradient.new()
	life.set_color(0, Color(SMOKE, 0.0))
	life.add_point(0.15, SMOKE)
	life.set_color(2, Color(SMOKE, 0.0))
	_smoke = CPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.mesh = quad
	_smoke.amount = 22
	_smoke.lifetime = 4.0
	_smoke.direction = Vector3.UP
	_smoke.spread = 14.0
	_smoke.gravity = Vector3(0.12, 0.1, 0.05)
	_smoke.initial_velocity_min = 0.35
	_smoke.initial_velocity_max = 0.6
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.1
	_smoke.color_ramp = life
	_smoke.position = SMOKER + CHIMNEY_TOP + Vector3(0, 0.08, 0)
	_smoke.emitting = false
	add_child(_smoke)


func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.6
		_materials[color] = material
	return _materials[color]


func _add_box(center: Vector3, size: Vector3, color: Color, yaw: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_props.add_child(instance)


func _add_tube(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	instance.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
	_props.add_child(instance)


func _add_collider(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	_solid.add_child(shape)
