class_name JorritStove
extends Node3D
## The outdoor stove in Jorrit's back garden: a round cast iron belly on three legs with a chimney, a mouth with a
## fire in it, a warm light and a few soft flames. When the fire is put out, the flames and the light go and a thin
## smoke rises for a while. Built from primitives, put on the ground as soon as the world below it is loaded.

const IRON := Color(0.16, 0.15, 0.15)
const RUST := Color(0.36, 0.2, 0.12)
const MOUTH := Color(0.05, 0.04, 0.04)
const EMBER := Color(1.0, 0.45, 0.12)
const FIRE_LIGHT := Color(1.0, 0.62, 0.3)
const SMOKE := Color(0.78, 0.78, 0.76, 0.3)
## The belly. The mouth looks along +z of the stove point, back to the house and the lawn.
const BELLY := Vector3(0, 0.62, 0)
const BELLY_RADIUS: float = 0.34
const MOUTH_AT := Vector3(0, 0.6, 0.3)
const CHIMNEY_TOP := Vector3(0, 1.55, 0)

## Numbers from the "fire" part of jorrit_evening.json.
var numbers: Dictionary = {}

var _light: OmniLight3D = null
var _flames: CPUParticles3D = null
var _smoke: CPUParticles3D = null
var _embers: MeshInstance3D = null
var _is_burning: bool = false
var _smoke_left: float = 0.0
var _time: float = 0.0
var _is_snapped: bool = false
var _materials: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	_build_body()
	_build_fire()
	_build_smoke()
	set_burning(_is_burning)


func _process(delta: float) -> void:
	_time += delta
	if _is_burning:
		# A slow, soft breathing of the light, never a flicker that flashes.
		var flicker := float(numbers.get("flicker", 0.12))
		var speed := float(numbers.get("flicker_speed", 1.3))
		var wave := sin(_time * speed) * 0.6 + sin(_time * speed * 1.7 + 1.3) * 0.4
		_light.light_energy = float(numbers.get("light_energy", 1.6)) * (1.0 + flicker * wave)
	elif _smoke_left > 0.0:
		_smoke_left -= delta
		if _smoke_left <= 0.0:
			_smoke.emitting = false


func _physics_process(_delta: float) -> void:
	_snap_to_ground()


func is_burning() -> bool:
	return _is_burning


## True while the smoke of a fire that was put out still rises.
func is_smoking() -> bool:
	return _smoke != null and _smoke.emitting


## Lights the fire, or puts it out: then it smokes for "smoke_seconds".
func set_burning(is_on: bool) -> void:
	var was_burning := _is_burning
	_is_burning = is_on
	if _light == null:
		return
	_light.visible = is_on
	_flames.emitting = is_on
	_embers.visible = is_on
	if is_on:
		_smoke.emitting = true
		_smoke_left = 0.0
	elif was_burning:
		_smoke_left = float(numbers.get("smoke_seconds", 8.0))
	else:
		_smoke.emitting = false


func _snap_to_ground() -> void:
	if _is_snapped or not is_inside_tree():
		return
	var at := global_position
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_is_snapped = true
		global_position.y = (hit["position"] as Vector3).y


func _build_body() -> void:
	for index in 3:
		var turn := TAU * index / 3.0
		var foot := Vector3(sin(turn), 0, cos(turn)) * 0.3
		_add_tube(foot, BELLY + foot * 0.5 + Vector3(0, -0.2, 0), 0.025, IRON)
	var belly := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = BELLY_RADIUS
	sphere.height = BELLY_RADIUS * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.material = _get_material(IRON)
	belly.mesh = sphere
	belly.position = BELLY
	add_child(belly)
	# The mouth: a dark opening with a rusty rim.
	_add_box(MOUTH_AT + Vector3(0, 0, 0.01), Vector3(0.3, 0.24, 0.1), RUST)
	_add_box(MOUTH_AT + Vector3(0, 0, 0.04), Vector3(0.24, 0.18, 0.06), MOUTH)
	_add_tube(BELLY + Vector3(0, BELLY_RADIUS - 0.05, 0), CHIMNEY_TOP, 0.09, IRON)
	_add_tube(CHIMNEY_TOP, CHIMNEY_TOP + Vector3(0, 0.03, 0), 0.12, RUST)
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	solid.collision_layer = PhysicsLayers.PROPS
	solid.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.0, 0.7)
	shape.shape = box
	shape.position = Vector3(0, 0.5, 0)
	solid.add_child(shape)
	add_child(solid)


func _build_fire() -> void:
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = FIRE_LIGHT
	_light.omni_range = float(numbers.get("light_range", 7.0))
	_light.light_energy = float(numbers.get("light_energy", 1.6))
	_light.shadow_enabled = false
	_light.position = MOUTH_AT + Vector3(0, 0.05, 0.35)
	add_child(_light)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = EMBER
	_embers = MeshInstance3D.new()
	var bed := BoxMesh.new()
	bed.size = Vector3(0.2, 0.05, 0.05)
	bed.material = glow
	_embers.mesh = bed
	_embers.position = MOUTH_AT + Vector3(0, -0.07, 0.08)
	add_child(_embers)
	var flame := StandardMaterial3D.new()
	flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flame.vertex_color_use_as_albedo = true
	flame.albedo_texture = _make_puff()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.2)
	quad.material = flame
	var life := Gradient.new()
	life.set_color(0, Color(1.0, 0.8, 0.35, 0.9))
	life.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	_flames = CPUParticles3D.new()
	_flames.name = "Flames"
	_flames.mesh = quad
	_flames.amount = 14
	_flames.lifetime = 0.7
	_flames.direction = Vector3.UP
	_flames.spread = 12.0
	_flames.gravity = Vector3(0, 0.6, 0)
	_flames.initial_velocity_min = 0.1
	_flames.initial_velocity_max = 0.25
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(0.08, 0.01, 0.03)
	_flames.color_ramp = life
	_flames.position = MOUTH_AT + Vector3(0, -0.06, 0.08)
	add_child(_flames)


func _build_smoke() -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _make_puff()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	quad.material = material
	var life := Gradient.new()
	life.set_color(0, Color(SMOKE, 0.0))
	life.add_point(0.2, SMOKE)
	life.set_color(2, Color(SMOKE, 0.0))
	_smoke = CPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.mesh = quad
	_smoke.amount = 12
	_smoke.lifetime = 3.5
	_smoke.direction = Vector3.UP
	_smoke.spread = 12.0
	_smoke.gravity = Vector3(0.1, 0.1, 0.05)
	_smoke.initial_velocity_min = 0.3
	_smoke.initial_velocity_max = 0.5
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.0
	_smoke.color_ramp = life
	_smoke.position = CHIMNEY_TOP + Vector3(0, 0.08, 0)
	add_child(_smoke)


func _make_puff() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = fade
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 32
	puff.height = 32
	return puff


func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		_materials[color] = material
	return _materials[color]


func _add_box(center: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	add_child(instance)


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
	add_child(instance)
