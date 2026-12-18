class_name ScooterWreck
extends Node3D
## The broken scooter of Ali in the garden of the hero. It cannot be ridden. E shows the checklist of the five parts,
## and every fitted part can be seen on it: plug cap, belt cover, carburettor, a new exhaust and the front wheel.
## Without a front wheel it rests on a crate. Forward is -Z, like the scooter.

signal inspected

const PROMPT_KEY: String = "PROMPT_SCOOTER_INSPECT"
## Nodes that show when part 1 to 5 is fitted.
const FITTED_NODES: Array[String] = ["PlugCap", "BeltCover", "Carburettor", "NewExhaust", "FrontWheel"]
## Nodes that show while part 4 or 5 is missing.
const MISSING_NODES: Dictionary[int, String] = {4: "OldExhaust", 5: "Crate"}
const FORK_TILT_DEGREES: float = 20.0
const LEAN_DEGREES: float = 4.0
const RUST := Color(0.45, 0.25, 0.13)
const WOOD := Color(0.55, 0.4, 0.22)
const METAL := Color(0.42, 0.43, 0.45)
const CABLE := Color(0.75, 0.1, 0.08)
const BLACK := Color(0.07, 0.07, 0.08)

var paint: Color = Color(0.45, 0.68, 0.62)

var _parts: Dictionary[String, Node3D] = {}
var _zone: Interactable = null


func _ready() -> void:
	var meshes := ScooterBuilder.build(paint, false)
	var lean := Node3D.new()
	lean.name = "Lean"
	lean.rotation.z = deg_to_rad(LEAN_DEGREES)
	add_child(lean)
	_add_mesh(lean, "Body", meshes["body"], Vector3.ZERO)
	_add_mesh(lean, "RearWheel", meshes["wheel"], Vector3(0, ScooterBuilder.WHEEL_RADIUS, ScooterBuilder.REAR_AXLE))
	var fork := Node3D.new()
	fork.name = "Fork"
	fork.position = Vector3(0, ScooterBuilder.WHEEL_RADIUS, ScooterBuilder.FRONT_AXLE)
	fork.rotation.x = deg_to_rad(FORK_TILT_DEGREES)
	lean.add_child(fork)
	_add_mesh(fork, "Mesh", meshes["fork"], Vector3.ZERO)
	_parts["FrontWheel"] = _add_mesh(fork, "FrontWheel", meshes["wheel"], Vector3.ZERO)
	_parts["Crate"] = _add_box(lean, "Crate", Vector3(0, 0.12, ScooterBuilder.FRONT_AXLE), Vector3(0.36, 0.24, 0.36), WOOD)
	_build_parts(lean)
	_add_body()
	_add_zone()
	update_look()


## Shows the parts that are fitted now. Call it when a part flag changes.
func update_look() -> void:
	for index in FITTED_NODES.size():
		var node: Node3D = _parts.get(FITTED_NODES[index])
		if node != null:
			node.visible = ScooterParts.is_fitted(index + 1)
	for number: int in MISSING_NODES:
		var missing: Node3D = _parts.get(MISSING_NODES[number])
		if missing != null:
			missing.visible = not ScooterParts.is_fitted(number)


## True when the look of part `number` (1 to 5) shows it fitted.
func shows_part(number: int) -> bool:
	var node: Node3D = _parts.get(FITTED_NODES[number - 1])
	return node != null and node.visible


## A node of the look by name, see FITTED_NODES and MISSING_NODES. Null when there is none.
func get_part_node(node_name: String) -> Node3D:
	return _parts.get(node_name)


func set_inspectable(is_on: bool) -> void:
	if _zone != null:
		_zone.enabled = is_on


func is_inspectable() -> bool:
	return _zone != null and _zone.enabled


func _build_parts(lean: Node3D) -> void:
	# Plug cap with its cable, on top of the engine.
	var plug := _add_box(lean, "PlugCap", Vector3(-0.1, 0.5, 0.42), Vector3(0.07, 0.07, 0.1), BLACK)
	_add_box(plug, "Cable", Vector3(0, 0.03, -0.18), Vector3(0.025, 0.025, 0.28), CABLE)
	_parts["PlugCap"] = plug
	# Cover over the belt on the left side.
	_parts["BeltCover"] = _add_box(lean, "BeltCover", Vector3(-0.215, 0.37, 0.56), Vector3(0.05, 0.2, 0.62), METAL)
	# Carburettor with an air filter, on the right.
	var carb := _add_box(lean, "Carburettor", Vector3(0.17, 0.46, 0.22), Vector3(0.1, 0.1, 0.12), ScooterBuilder.CHROME)
	_add_cylinder(carb, "Filter", Vector3(0.05, 0.04, 0.0), 0.06, 0.1, BLACK, Vector3(0, 0, PI / 2.0))
	_parts["Carburettor"] = carb
	# The old exhaust is rusty and hangs over the shiny one of the body. The new one is big and black.
	var along := Vector3(PI / 2.0, 0, 0)
	_parts["OldExhaust"] = _add_cylinder(lean, "OldExhaust", Vector3(0.215, 0.315, 0.6), 0.068, 0.64, RUST, along)
	var exhaust := _add_cylinder(lean, "NewExhaust", Vector3(0.225, 0.33, 0.62), 0.085, 0.66, BLACK, along)
	_add_cylinder(exhaust, "Tip", Vector3(0, 0.35, 0), 0.06, 0.08, ScooterBuilder.CHROME, Vector3.ZERO)
	_parts["NewExhaust"] = exhaust


func _add_body() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = PhysicsLayers.PROPS
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.75, 1.6)
	shape.shape = box
	shape.position.y = 0.6
	body.add_child(shape)
	add_child(body)


func _add_zone() -> void:
	_zone = Interactable.new()
	_zone.name = "InspectZone"
	_zone.prompt_key = PROMPT_KEY
	_zone.collision_layer = PhysicsLayers.INTERACTION
	_zone.collision_mask = 0
	_zone.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.6, 2.6)
	shape.shape = box
	_zone.add_child(shape)
	_zone.position.y = 0.8
	_zone.interacted.connect(func(_player: Player) -> void: inspected.emit())
	add_child(_zone)


func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


func _add_box(parent: Node3D, node_name: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = _get_material(color)
	return _add_mesh(parent, node_name, box, at)


func _add_cylinder(parent: Node3D, node_name: String, at: Vector3, radius: float, height: float, color: Color,
		turn: Vector3) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 12
	cylinder.rings = 1
	cylinder.material = _get_material(color)
	var instance := _add_mesh(parent, node_name, cylinder, at)
	instance.rotation = turn
	return instance


func _get_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	return material
