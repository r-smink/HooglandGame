class_name SmokingLook
extends Node3D
## What is seen of a cigarette: the cigarette with a glowing tip in the right hand of the hero, thin smoke, a puff
## from the mouth after a drag, and the arm that holds it and lifts it. The body of the player is not ours: the
## cigarette is a child of its right forearm, and the arm is posed after the body has posed itself.

const BODY_PATH: String = "%Visual"
const ARM_PATH: String = "Hips/Spine/ArmRight"
const FOREARM_PATH: String = "Hips/Spine/ArmRight/ForearmRight"
const HEAD_PATH: String = "Hips/Spine/Head"
## From the elbow to the fingers of the base body.
const HAND_REACH: float = 0.375
const LENGTH: float = 0.085
const RADIUS: float = 0.0065
## The upper arm and the bend of the elbow in radians: holding the cigarette low, and at the mouth.
const HOLD_ARM := Vector3(0.12, 0.0, 0.0)
const HOLD_ELBOW: float = 1.15
const DRAG_ARM := Vector3(1.0, 0.0, -0.55)
const DRAG_ELBOW: float = 2.15
const BLEND_SPEED: float = 6.0
const PAPER := Color(0.95, 0.94, 0.9)
const FILTER := Color(0.82, 0.56, 0.28)
const EMBER := Color(1.0, 0.42, 0.1)
const SMOKE := Color(0.82, 0.82, 0.84, 0.32)

static var _dot: GradientTexture2D = null

## 0.0 holds the cigarette low, 1.0 has it at the mouth.
var lift: float = 0.0

var _player: Player = null
var _arm: Node3D = null
var _forearm: Node3D = null
var _head: Node3D = null
var _cigarette: Node3D = null
var _smoke: CPUParticles3D = null
var _puff: CPUParticles3D = null
var _weight: float = 0.0
var _is_shown: bool = false


func _ready() -> void:
	top_level = true
	_puff = _create_particles(14, 1.8, 0.35, 0.16)
	_puff.one_shot = true
	_puff.emitting = false
	_puff.explosiveness = 0.7
	_puff.spread = 22.0
	add_child(_puff)


## Puts the cigarette in the hand of the player. False when the body has no hand that we know.
func show_for(player: Player) -> bool:
	hide_all()
	_player = player
	var visual := player.get_node_or_null(BODY_PATH) as Node3D
	if visual == null:
		return false
	for body in visual.get_children():
		_forearm = body.get_node_or_null(FOREARM_PATH) as Node3D
		if _forearm != null:
			_arm = body.get_node(ARM_PATH) as Node3D
			_head = body.get_node_or_null(HEAD_PATH) as Node3D
			break
	if _forearm == null:
		return false
	_cigarette = _create_cigarette()
	var mesh := _forearm.get_node_or_null("Mesh") as Node3D
	_cigarette.position = Vector3(0.0, -HAND_REACH * (mesh.scale.y if mesh != null else 1.0), -0.02)
	_forearm.add_child(_cigarette)
	_is_shown = true
	lift = 0.0
	return true


func hide_all() -> void:
	_is_shown = false
	if is_instance_valid(_cigarette):
		_cigarette.queue_free()
	_cigarette = null
	_smoke = null


func is_shown() -> bool:
	return _is_shown and is_instance_valid(_cigarette)


## A cloud from the mouth, after a drag.
func puff() -> void:
	if not is_instance_valid(_head) or _player == null:
		return
	var visual := _player.get_node(BODY_PATH) as Node3D
	var forward := -visual.global_basis.z
	_puff.global_position = _head.global_position + Vector3.UP * 0.1 + forward * 0.16
	_puff.reset_physics_interpolation()
	_puff.direction = (forward + Vector3.UP * 0.25).normalized()
	_puff.restart()


## Call this after the player has moved: the body poses its arms in every step.
func pose(delta: float) -> void:
	_weight = move_toward(_weight, 1.0 if is_shown() else 0.0, BLEND_SPEED * delta)
	if _weight <= 0.0 or not is_instance_valid(_arm) or not is_instance_valid(_forearm):
		return
	_arm.rotation = _arm.rotation.lerp(HOLD_ARM.lerp(DRAG_ARM, lift), _weight)
	_forearm.rotation = _forearm.rotation.lerp(Vector3(lerpf(HOLD_ELBOW, DRAG_ELBOW, lift), 0.0, 0.0), _weight)


func _create_cigarette() -> Node3D:
	var root := Node3D.new()
	root.name = "Cigarette"
	# The cigarette lies along -Z, away from the palm, with the filter between the fingers.
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	root.add_child(_create_part(LENGTH * 0.72, PAPER, Vector3(0.0, 0.0, -LENGTH * 0.64), turn, false))
	root.add_child(_create_part(LENGTH * 0.28, FILTER, Vector3(0.0, 0.0, -LENGTH * 0.14), turn, false))
	root.add_child(_create_part(0.008, EMBER, Vector3(0.0, 0.0, -LENGTH - 0.004), turn, true))
	_smoke = _create_particles(8, 2.4, 0.1, 0.07)
	_smoke.position = Vector3(0.0, 0.0, -LENGTH)
	root.add_child(_smoke)
	return root


func _create_part(length: float, color: Color, at: Vector3, turn: Basis, is_glowing: bool) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if is_glowing:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.5
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.transform = Transform3D(turn, at)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## A few soft grey puffs that rise and fade. Cheap: no light, no shadow, no collision.
func _create_particles(amount: int, seconds: float, speed: float, size: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = seconds
	particles.local_coords = false
	particles.direction = Vector3.UP
	particles.spread = 12.0
	particles.gravity = Vector3(0.0, 0.12, 0.0)
	particles.initial_velocity_min = speed * 0.6
	particles.initial_velocity_max = speed
	particles.damping_min = 0.3
	particles.damping_max = 0.5
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	particles.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, SMOKE)
	fade.set_color(1, Color(SMOKE, 0.0))
	particles.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _get_dot()
	quad.material = material
	particles.mesh = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


## A round spot that fades to its edge.
static func _get_dot() -> Texture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(0.5, 0.0)
		var edge := Gradient.new()
		edge.set_color(0, Color.WHITE)
		edge.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		_dot.gradient = edge
	return _dot
