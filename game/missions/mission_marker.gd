class_name MissionMarker
extends Node3D
## Colored beam on the ground. Optionally a zone where the player can press E.

signal used

const BEAM_HEIGHT: float = 12.0
const INDOOR_HEIGHT: float = 1.2
const INTERACT_RADIUS: float = 2.2


static func create(color: Color, radius: float, is_indoor: bool, prompt: String = "") -> MissionMarker:
	var marker := MissionMarker.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = INDOOR_HEIGHT if is_indoor else BEAM_HEIGHT
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh.rings = 1
	var material := ShaderMaterial.new()
	material.shader = preload("res://missions/mission_marker.gdshader")
	material.set_shader_parameter("color", color)
	mesh.material = material
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.position.y = mesh.height * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(beam)
	if not prompt.is_empty():
		marker._add_zone(prompt)
	return marker


func _add_zone(prompt: String) -> void:
	var zone := Interactable.new()
	zone.prompt_key = prompt
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = INTERACT_RADIUS
	shape.shape = sphere
	zone.add_child(shape)
	zone.position.y = 1.0
	zone.interacted.connect(func(_player: Player) -> void: used.emit())
	add_child(zone)
