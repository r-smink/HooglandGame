class_name FestivalVest
extends RefCounted
## The yellow safety vest of the hero on night 1. A few boxes on the chest bone of the body, sized from the torso
## mesh, so it fits every hero. It goes with the body: hidden in a vehicle, lying down when the hero falls over.

const NODE_NAME: String = "FestVest"
const SPINE_PATH: String = "Hips/Spine"
const YELLOW := Color(0.98, 0.86, 0.1)
const STRIPE := Color(0.82, 0.84, 0.86)
## The vest is this much wider and deeper than the torso.
const LOOSE := Vector3(1.1, 1.0, 1.18)
## Share of the torso height that the vest covers, from the bottom.
const COVER: float = 0.78
## A torso when the body has no mesh to measure, in meters around the spine bone.
const FALLBACK := AABB(Vector3(-0.2, -0.05, -0.13), Vector3(0.4, 0.5, 0.26))


## Puts the vest on. Returns false when the player has no body with a spine.
static func put_on(player: Node3D) -> bool:
	var spine := _find_spine(player)
	if spine == null:
		return false
	if spine.has_node(NODE_NAME):
		return true
	spine.add_child(build(_measure(spine)))
	return true


static func take_off(player: Node3D) -> void:
	var spine := _find_spine(player)
	if spine != null and spine.has_node(NODE_NAME):
		var vest := spine.get_node(NODE_NAME)
		spine.remove_child(vest)
		vest.queue_free()


static func is_worn(player: Node3D) -> bool:
	var spine := _find_spine(player)
	return spine != null and spine.has_node(NODE_NAME)


## A vest for a torso box in the space of the spine bone.
static func build(torso: AABB) -> Node3D:
	var vest := Node3D.new()
	vest.name = NODE_NAME
	var size := Vector3(torso.size.x * LOOSE.x, torso.size.y * COVER, torso.size.z * LOOSE.z)
	var center := Vector3(torso.get_center().x, torso.position.y + size.y * 0.5, torso.get_center().z)
	_add_box(vest, center, size, YELLOW, true)
	for height: float in [0.3, 0.62]:
		var at := Vector3(center.x, torso.position.y + size.y * height, center.z)
		_add_box(vest, at, Vector3(size.x + 0.012, size.y * 0.07, size.z + 0.012), STRIPE, false)
	return vest


static func _find_spine(player: Node3D) -> Node3D:
	if player == null:
		return null
	var visual := player.find_child("Visual", true, false)
	if visual == null:
		return null
	for body in visual.get_children():
		if body.has_node(SPINE_PATH):
			return body.get_node(SPINE_PATH) as Node3D
	return null


## The torso mesh as a box in the space of the spine bone.
static func _measure(spine: Node3D) -> AABB:
	var torso := spine.get_node_or_null("Mesh") as MeshInstance3D
	if torso == null or torso.mesh == null:
		return FALLBACK
	var box := torso.transform * torso.mesh.get_aabb()
	return box if box.size.length() > 0.05 and box.size.length() < 3.0 else FALLBACK


static func _add_box(vest: Node3D, center: Vector3, size: Vector3, color: Color, is_bright: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.5
	if is_bright:
		# A safety vest glows a little in the lamp light.
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.15
	mesh.material = material
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.position = center
	vest.add_child(box)
