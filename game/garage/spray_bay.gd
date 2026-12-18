class_name SprayBay
extends Node3D
## A marked place in the open air where a vehicle gets another colour. The origin is the middle of the bay on the
## ground, a vehicle drives in towards -Z. What is seen is only built while the player is near.

const PERSON: PackedScene = preload("res://people/person_visual.tscn")
const YELLOW := Color(0.95, 0.78, 0.1)
const STEEL := Color(0.62, 0.65, 0.67)
const DARK := Color(0.14, 0.15, 0.17)
const BOARD := Color(0.1, 0.16, 0.3)
const WOOD := Color(0.5, 0.37, 0.24)
const TANK := Color(0.75, 0.2, 0.12)
const SHEET := Color(0.56, 0.62, 0.66)
const CONCRETE := Color(0.5, 0.5, 0.49)
const TINS: Array[Color] = [
	Color(0.72, 0.1, 0.08), Color(0.93, 0.78, 0.12), Color(0.12, 0.36, 0.62), Color(0.16, 0.5, 0.22),
	Color(0.92, 0.92, 0.9)]
const OVERALLS: Array[Dictionary] = [
	{"skin": "#e0ae88", "hair": "#4a3a2c", "hair_style": "short", "top": "#2c4a7a", "bottom": "#2c4a7a",
		"shoes": "#2a2624", "top_style": "shirt", "hat": "cap", "hat_color": "#2c4a7a", "build": "regular"},
	{"skin": "#c99872", "hair": "#2a2420", "hair_style": "short", "top": "#3d4f47", "bottom": "#3d4f47",
		"shoes": "#2a2624", "top_style": "shirt", "hat": "none", "beard": true, "build": "broad"}]
## Height above y 0 of the lines on the ground, which has no physics here.
const LINE_HEIGHT: float = 0.04

var id: StringName = &""
var title: String = ""
## Half of the width and the length in which a vehicle has to stand.
var half := Vector2(1.8, 3.2)
## Distance to the wall with the roller door. 0 is a bay without a building: the corner of a friend.
var door_distance: float = 4.5
var is_free: bool = false
var look: int = 0

var _visual: Node3D = null
var _note: Label3D = null
var _note_text: String = ""
var _mechanic: PersonVisual = null


func setup(place_id: StringName, sign_text: String, at: Transform3D, size: Vector2, door: float) -> void:
	id = place_id
	name = String(place_id)
	title = sign_text
	transform = at
	half = size * 0.5
	door_distance = door


## Whether the middle of a vehicle stands in the bay.
func contains(vehicle: Node3D) -> bool:
	var at := global_transform.affine_inverse() * vehicle.global_position
	return absf(at.x) <= half.x and absf(at.z) <= half.y and absf(at.y) < 3.0


## Small text on the sign, for example when the bay opens.
func set_note(text: String) -> void:
	_note_text = text
	if _note != null:
		_note.text = text


func is_built() -> bool:
	return _visual != null


func set_built(is_wanted: bool) -> void:
	if is_wanted == is_built():
		return
	if not is_wanted:
		_visual.queue_free()
		_visual = null
		_note = null
		_mechanic = null
		return
	_visual = Node3D.new()
	add_child(_visual)
	var kit := MeshKit.new()
	_add_lines(kit)
	if door_distance > 0.0:
		_add_door(kit)
		_add_compressor(kit, Vector3(half.x + 0.9, 0, -door_distance + 0.7))
		_add_tins(kit, Vector3(-half.x - 0.8, 0, -door_distance + 0.5))
		_add_sign(Vector3(0, 3.55, -door_distance + 0.17), 0.0036)
		_add_mechanic(Vector3(half.x + 1.0, 0, -door_distance + 2.3), deg_to_rad(125.0))
	else:
		_add_sheet(kit)
		_add_board(kit)
		_add_compressor(kit, Vector3(half.x + 0.8, 0, -half.y + 0.4))
		_add_tins(kit, Vector3(half.x + 0.7, 0, -half.y + 1.7))
	var mesh := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.8
	kit.commit(mesh, material)
	var props := MeshInstance3D.new()
	props.mesh = mesh
	_visual.add_child(props)


func _process(delta: float) -> void:
	if _mechanic != null:
		_mechanic.update_motion(0.0, 0.0, true, delta)


## Yellow lines around the bay and a stop line at the end.
func _add_lines(kit: MeshKit) -> void:
	var thick := 0.12
	var y := LINE_HEIGHT * 0.75
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * half.x, y, 0), Vector3(thick, LINE_HEIGHT * 0.5, half.y * 2.0 + thick), YELLOW)
	kit.box(Vector3(0, y, -half.y), Vector3(half.x * 2.0, LINE_HEIGHT * 0.5, thick), YELLOW)
	for i in 4:
		var x := (i - 1.5) * half.x * 0.5
		kit.box(Vector3(x, y, half.y - 0.3), Vector3(0.5, LINE_HEIGHT * 0.5, thick), YELLOW, Vector3(0, 0.6, 0))


## A roller door against the wall, with a frame and the board for the name above it.
func _add_door(kit: MeshKit) -> void:
	var z := -door_distance
	# A concrete floor from the door to the end of the bay.
	var length := door_distance + half.y + 0.5
	kit.box(Vector3(0, LINE_HEIGHT * 0.25, half.y + 0.5 - length * 0.5),
			Vector3(half.x * 2.0 + 1.2, LINE_HEIGHT * 0.5, length), CONCRETE)
	var width := half.x * 2.0 - 0.3
	var height := 2.9
	kit.box(Vector3(0, height * 0.5, z + 0.05), Vector3(width, height, 0.06), STEEL)
	for i in 11:
		kit.box(Vector3(0, 0.14 + i * 0.26, z + 0.09), Vector3(width, 0.05, 0.03), STEEL.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * (width * 0.5 + 0.09), height * 0.5 + 0.06, z + 0.08), Vector3(0.18, height + 0.12, 0.16), DARK)
	kit.box(Vector3(0, height + 0.16, z + 0.1), Vector3(width + 0.36, 0.32, 0.2), DARK)
	kit.box(Vector3(0, 3.55, z + 0.08), Vector3(4.7, 0.95, 0.1), BOARD)
	kit.box(Vector3(0, 3.55, z + 0.1), Vector3(4.8, 1.05, 0.06), Color(0.9, 0.9, 0.88))
	kit.box(Vector3(0, 3.55, z + 0.12), Vector3(4.66, 0.91, 0.06), BOARD)


## A tank on two wheels with the motor on top.
func _add_compressor(kit: MeshKit, at: Vector3) -> void:
	kit.cylinder(at + Vector3(0, 0.42, 0), 2, 0.95, 0.24, TANK)
	kit.box(at + Vector3(0, 0.76, -0.12), Vector3(0.3, 0.24, 0.34), DARK)
	kit.cylinder(at + Vector3(0, 0.78, 0.22), 0, 0.2, 0.13, DARK)
	for side: float in [-1.0, 1.0]:
		kit.cylinder(at + Vector3(side * 0.27, 0.13, 0.3), 0, 0.06, 0.13, DARK)
	kit.box(at + Vector3(0, 0.09, -0.38), Vector3(0.3, 0.18, 0.05), DARK)
	kit.box(at + Vector3(0, 0.75, 0.52), Vector3(0.42, 0.04, 0.04), STEEL)
	for side: float in [-1.0, 1.0]:
		kit.box(at + Vector3(side * 0.2, 0.62, 0.5), Vector3(0.04, 0.3, 0.04), STEEL)
	_add_block(at + Vector3(0, 0.45, 0.05), Vector3(0.6, 0.9, 1.1))


## Paint tins in a small pile, each with the colour on the lid.
func _add_tins(kit: MeshKit, at: Vector3) -> void:
	var spots: Array[Vector3] = [
		Vector3(0, 0, 0), Vector3(0.36, 0, 0.05), Vector3(0.17, 0, 0.33), Vector3(0.18, 0.24, 0.1), Vector3(-0.3, 0, 0.4)]
	for i in spots.size():
		var foot := at + spots[i]
		kit.cylinder(foot + Vector3(0, 0.11, 0), 1, 0.22, 0.15, STEEL)
		kit.cylinder(foot + Vector3(0, 0.23, 0), 1, 0.02, 0.14, TINS[i % TINS.size()])
	_add_block(at + Vector3(0.1, 0.25, 0.2), Vector3(0.9, 0.5, 0.8))


## The corner of a friend: a sheet on the ground instead of a door.
func _add_sheet(kit: MeshKit) -> void:
	kit.box(Vector3(0, LINE_HEIGHT * 0.25, 0), Vector3(half.x * 2.0 - 0.2, LINE_HEIGHT * 0.5, half.y * 2.0 - 0.2), SHEET)


## A wooden board on two posts at the end of the bay, with the name and a note below it.
func _add_board(kit: MeshKit) -> void:
	var at := Vector3(0, 0, -half.y - 0.8)
	for side: float in [-1.0, 1.0]:
		kit.box(at + Vector3(side * 1.25, 1.1, 0), Vector3(0.08, 2.2, 0.08), WOOD.darkened(0.2))
	kit.box(at + Vector3(0, 1.6, 0.06), Vector3(3.1, 1.3, 0.05), WOOD)
	var label := _add_sign(at + Vector3(0, 1.95, 0.1), 0.0028)
	label.modulate = Color(0.12, 0.1, 0.08)
	_note = Label3D.new()
	_note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_note.position = at + Vector3(0, 1.42, 0.1)
	_note.pixel_size = 0.0036
	_note.font_size = 44
	_note.outline_size = 0
	_note.modulate = Color(0.12, 0.1, 0.08)
	_note.width = 780.0
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.text = _note_text
	_visual.add_child(_note)
	_add_block(at + Vector3(0, 1.1, 0), Vector3(2.7, 2.2, 0.12))


func _add_sign(at: Vector3, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = title
	label.position = at
	label.pixel_size = pixel_size
	label.font_size = 96
	label.outline_size = 0
	label.modulate = Color(0.97, 0.97, 0.94)
	_visual.add_child(label)
	return label


## Somebody in overalls who stands by. Fictional and without a name.
func _add_mechanic(at: Vector3, yaw: float) -> void:
	_mechanic = PERSON.instantiate()
	_mechanic.position = at
	_mechanic.rotation.y = yaw
	_visual.add_child(_mechanic)
	_mechanic.setup(OVERALLS[look % OVERALLS.size()])


## Something a vehicle bumps into.
func _add_block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.PROPS
	body.collision_mask = 0
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_visual.add_child(body)
