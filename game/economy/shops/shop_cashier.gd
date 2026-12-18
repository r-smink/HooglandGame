class_name ShopCashier
extends Node3D
## A fictional cashier without a name: always the same person per shop, with an apron and a cap in the shop color.

const BODY: PackedScene = preload("res://people/person_visual.tscn")
const SPINE: String = "Hips/Spine"
const SHIRT: String = "ece7dc"
## Upper arm and forearm of somebody with the hands up, for the right arm. The left arm is mirrored.
const ARM_UP := Vector3(0.2, 0.0, 1.7)
const FOREARM_UP := Vector3(0.2, 0.0, 1.15)

var visual: PersonVisual = null

var _time: float = 0.0


## The same shop always gives the same person.
static func create_look(shop: StringName, apron: String) -> Dictionary:
	var look := ResidentLooks.create(5000 + absi(hash(String(shop))) % 1000)
	look.merge({"top": SHIRT, "top_style": "shirt", "pattern": "none", "build": "regular", "hat": "cap", "hat_color": apron}, true)
	return look


func setup(shop: StringName, apron: String) -> void:
	visual = BODY.instantiate()
	add_child(visual)
	visual.setup(create_look(shop, apron))
	var color := Color.from_string(apron, Color("4d6b48"))
	_add_cloth(SPINE, Vector3(0.0, 0.2, -0.125), Vector3(0.27, 0.36, 0.03), color)
	_add_cloth("Hips", Vector3(0.0, -0.17, -0.12), Vector3(0.36, 0.44, 0.03), color)
	_add_cloth(SPINE, Vector3(0.0, 0.42, -0.02), Vector3(0.2, 0.03, 0.24), color.darkened(0.25))
	# Nobody walks through the cashier, and the rifle refuses to fire this way.
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.CHARACTERS
	body.collision_mask = 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	add_child(body)


func _add_cloth(bone: String, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	visual.get_node(bone).add_child(part)


## `look_at_point` is where the eyes go, infinite for nowhere. `hands` is 0.0 to 1.0.
func update(delta: float, look_at_point: Vector3, hands: float) -> void:
	_time += delta
	visual.attention = look_at_point
	visual.animate(0.0, delta)
	raise_hands(visual, hands, _time)


## Puts both hands of a person in the air, after the person has posed itself. They tremble a little.
static func raise_hands(body: Node3D, weight: float, time: float) -> void:
	if weight <= 0.001:
		return
	for side_name: String in ["Right", "Left"]:
		var side := 1.0 if side_name == "Right" else -1.0
		var arm := body.get_node_or_null("%s/Arm%s" % [SPINE, side_name]) as Node3D
		if arm == null:
			continue
		var forearm := arm.get_node("Forearm" + side_name) as Node3D
		var tremble := sin(time * 21.0 + side) * 0.05
		arm.rotation = arm.rotation.lerp(Vector3(ARM_UP.x, 0.0, side * (ARM_UP.z + tremble)), weight)
		forearm.rotation = forearm.rotation.lerp(Vector3(FOREARM_UP.x, 0.0, side * (FOREARM_UP.z - tremble)), weight)
