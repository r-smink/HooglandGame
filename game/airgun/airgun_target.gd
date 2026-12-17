class_name AirgunTarget
extends Node3D
## Something that the air rifle can hit. Has no physics body: the rifle asks for the middle and the radius.

const DUST := Color(0.78, 0.7, 0.58)

var settings: AirGunData


## Name for the event of a hit.
func get_kind() -> String:
	return ""


func get_center() -> Vector3:
	return global_position


func get_radius() -> float:
	return 0.1


func is_up() -> bool:
	return false


func hit(_direction: Vector3) -> void:
	pass


## A small cloud that removes itself.
static func add_puff(parent: Node, at: Vector3, size: float, amount: int) -> void:
	var puff := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 0.22
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _get_dot()
	mesh.material = material
	puff.mesh = mesh
	puff.emitting = false
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = amount
	puff.lifetime = 0.55
	puff.direction = Vector3.UP
	puff.spread = 80.0
	puff.gravity = Vector3(0, 0.4, 0)
	puff.initial_velocity_min = 0.5 * size
	puff.initial_velocity_max = 1.5 * size
	puff.damping_min = 2.0
	puff.damping_max = 3.0
	puff.scale_amount_min = 0.6 * size
	puff.scale_amount_max = 1.3 * size
	var fade := Gradient.new()
	fade.set_color(0, Color(DUST, 0.75))
	fade.set_color(1, Color(DUST, 0.0))
	puff.color_ramp = fade
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.finished.connect(puff.queue_free)
	parent.add_child(puff)
	puff.global_position = at
	puff.reset_physics_interpolation()
	puff.emitting = true


static func _get_dot() -> Texture2D:
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var edge := Gradient.new()
	edge.set_color(0, Color.WHITE)
	edge.set_color(1, Color(1, 1, 1, 0))
	dot.gradient = edge
	return dot
