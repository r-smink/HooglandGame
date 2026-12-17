extends SceneTree
## Turns the chunk files of the map pipeline into binary scenes, see docs/WORLD_FORMAT.md.
##
## godot --headless --path game -s <this file> -- <input folder> [output folder]

const DEFAULT_OUTPUT: String = "res://world/generated"
const MATERIAL_PATH: String = "res://world/materials/%s.tres"
const PROP_PATH: String = "res://world/props/%s.res"
const PROP_INFO_PATH: String = "res://world/props/props.json"
const PROP_CLUSTER: GDScript = preload("res://world/prop_cluster.gd")
const WORLD_LAYER: int = 1

const DETAILS: Array[String] = ["marking_white", "marking_red"]
const WATER: Array[String] = ["water"]
const BUILDINGS: Array[String] = ["facade", "roof_tile", "roof_flat"]
## Standing things that cast shadows. Everything not listed is ground.
const STRUCTURES: Array[String] = ["rail", "metal", "wood", "hedge", "brick_wall"]

const SIGN_VIEW_DISTANCE: float = 70.0
const SIGN_POST_HEIGHT: float = 2.6
const BOARD_HEIGHT: float = 0.2
const BOARD_SPACING: float = 0.24
const BOARD_PADDING: float = 0.14
const SIGN_FONT_SIZE: int = 64
## Makes the 64 px font about 0.11 m high.
const SIGN_PIXEL_SIZE: float = 0.0022

const FALLBACK_COLORS: Dictionary[String, Color] = {
	"asphalt": Color(0.25, 0.26, 0.28), "klinker": Color(0.5, 0.33, 0.28), "tiles": Color(0.6, 0.6, 0.58),
	"cycle_red": Color(0.55, 0.24, 0.2), "grass": Color(0.36, 0.5, 0.3), "meadow": Color(0.42, 0.58, 0.3),
	"dirt": Color(0.35, 0.27, 0.2), "water": Color(0.15, 0.28, 0.35), "hedge": Color(0.2, 0.35, 0.16),
	"sign_board": Color(0.02, 0.16, 0.5),
}

var _materials: Dictionary[String, Material] = {}
var _prop_meshes: Dictionary[String, Mesh] = {}
var _prop_info: Dictionary = {}


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		printerr("ERROR: usage: bake_world.gd -- <input folder> [output folder]")
		quit(1)
		return
	var output := arguments[1] if arguments.size() > 1 else DEFAULT_OUTPUT
	quit(_bake_all(arguments[0], output))


func _bake_all(input: String, output: String) -> int:
	var started := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(output)
	if FileAccess.file_exists(PROP_INFO_PATH):
		_prop_info = JSON.parse_string(FileAccess.get_file_as_string(PROP_INFO_PATH))

	var names: Array[String] = []
	for file in DirAccess.get_files_at(input):
		if file.begins_with("chunk_") and file.ends_with(".json"):
			names.append(file.get_basename())
	if names.is_empty():
		printerr("ERROR: no chunks found in " + input)
		return 1
	for file in DirAccess.get_files_at(output):
		if file.begins_with("chunk_") and file.ends_with(".scn") and not names.has(file.get_basename()):
			DirAccess.remove_absolute(output.path_join(file))

	for index in names.size():
		var chunk_name := names[index]
		var chunk := _bake_chunk(input.path_join(chunk_name))
		if chunk == null:
			return 1
		chunk.name = chunk_name
		var scene := PackedScene.new()
		var error := scene.pack(chunk)
		if error == OK:
			error = ResourceSaver.save(scene, output.path_join(chunk_name + ".scn"), ResourceSaver.FLAG_COMPRESS)
		chunk.free()
		if error != OK:
			printerr("ERROR: could not save %s, code %d" % [chunk_name, error])
			return 1
		if (index + 1) % 50 == 0:
			print("  %d of %d chunks" % [index + 1, names.size()])
	print("Baked %d chunks in %.1f s" % [names.size(), (Time.get_ticks_msec() - started) / 1000.0])
	return 0


func _bake_chunk(path: String) -> Node3D:
	var header: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var data := FileAccess.get_file_as_bytes(path + ".bin")
	if not header is Dictionary:
		printerr("ERROR: broken chunk header " + path)
		return null

	var chunk := Node3D.new()
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	_add(chunk, chunk, body, "Collision")

	var meshes: Dictionary[String, ArrayMesh] = {}
	var faces: Dictionary[String, PackedVector3Array] = {}
	var surfaces: Dictionary = header["surfaces"]
	for material: String in surfaces:
		var group := _group_of(material)
		if not meshes.has(group):
			meshes[group] = ArrayMesh.new()
			faces[group] = PackedVector3Array()
		var arrays := _read_surface(data, surfaces[material])
		var mesh := meshes[group]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(mesh.get_surface_count() - 1, material)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _get_material(material))
		if group != "Water" and group != "Details":
			faces[group].append_array(_get_faces(arrays))

	for group in meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = meshes[group]
		if group != "Buildings" and group != "Structures":
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(chunk, chunk, instance, group)
		if not faces[group].is_empty():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces[group])
			_add_shape(chunk, body, shape, Transform3D.IDENTITY, group + "Shape")

	var props: Dictionary = header["props"]
	for prop: String in props:
		var transforms: Array[Transform3D] = []
		for item: Array in props[prop]:
			var size: float = item[4]
			transforms.append(Transform3D(
					Basis(Vector3.UP, item[3]).scaled(Vector3.ONE * size), Vector3(item[0], item[1], item[2])))
		_add_props(chunk, prop, transforms, _get_view_distance(prop))
		_add_prop_colliders(chunk, body, prop, transforms)
	_add_signs(chunk, body, header["signs"])
	return chunk


func _group_of(material: String) -> String:
	if BUILDINGS.has(material):
		return "Buildings"
	if STRUCTURES.has(material):
		return "Structures"
	if DETAILS.has(material):
		return "Details"
	return "Water" if WATER.has(material) else "Ground"


func _read_surface(data: PackedByteArray, info: Dictionary) -> Array:
	var count: int = info["vertices"]
	var at: int = info["offset"]
	var blocks: Array[PackedByteArray] = []
	for size: int in [12, 12, 8, 8, 16]:
		blocks.append(data.slice(at, at + count * size))
		at += count * size
	var indices: int = info["indices"]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = blocks[0].to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = blocks[1].to_vector3_array()
	arrays[Mesh.ARRAY_INDEX] = data.slice(at, at + indices * 4).to_int32_array()
	# Skip attributes that only hold default values.
	if blocks[2].count(0) != blocks[2].size() or blocks[3].count(0) != blocks[3].size():
		arrays[Mesh.ARRAY_TEX_UV] = blocks[2].to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = blocks[3].to_vector2_array()
	var colors := blocks[4].to_color_array()
	if colors.count(Color.WHITE) != colors.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	return arrays


func _get_faces(arrays: Array) -> PackedVector3Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = points[indices[i]]
	return faces


func _get_material(material_name: String) -> Material:
	if not _materials.has(material_name):
		var path := MATERIAL_PATH % material_name
		if ResourceLoader.exists(path):
			_materials[material_name] = load(path)
		else:
			print("  no material %s, using a plain color" % material_name)
			var material := StandardMaterial3D.new()
			material.albedo_color = FALLBACK_COLORS.get(material_name, Color.WHITE)
			material.vertex_color_use_as_albedo = true
			_materials[material_name] = material
	return _materials[material_name]


# --- Props ---

func _get_prop_mesh(prop: String) -> Mesh:
	if not _prop_meshes.has(prop):
		var path := PROP_PATH % prop
		if ResourceLoader.exists(path):
			_prop_meshes[prop] = load(path)
		else:
			print("  no prop mesh %s, using a box" % prop)
			_prop_meshes[prop] = _create_fallback_prop(prop)
	return _prop_meshes[prop]


func _create_fallback_prop(prop: String) -> Mesh:
	var size := Vector3(0.6, 2.0, 0.6)
	if prop == "sign_board":
		size = Vector3(1.0, BOARD_HEIGHT, 0.03)
	elif prop == "sign_post":
		size = Vector3(0.06, SIGN_POST_HEIGHT, 0.06)
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	if prop != "sign_board":
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i].y += size.y * 0.5
		arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _get_material(prop))
	return mesh


func _get_view_distance(prop: String) -> float:
	var info: Dictionary = _prop_info.get(prop, {})
	return info.get("view_distance", 300.0)


## Adds multimeshes. Things with a short view distance are split into smaller cells,
## because the visibility range counts from the center of each multimesh.
func _add_props(chunk: Node3D, prop: String, transforms: Array[Transform3D], view_distance: float) -> void:
	var cell_size := 256.0
	if view_distance <= 110.0:
		cell_size = 64.0
	elif view_distance <= 200.0:
		cell_size = 128.0
	var cells: Dictionary[Vector2i, Array] = {}
	for item in transforms:
		var cell := Vector2i((Vector2(item.origin.x, item.origin.z) / cell_size).floor())
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(item)
	for cell in cells:
		var instance: MultiMeshInstance3D = PROP_CLUSTER.new()
		instance.set("prop_mesh", _get_prop_mesh(prop))
		for item: Transform3D in cells[cell]:
			instance.call("add_copy", item)
		instance.visibility_range_end = view_distance + _get_spread(cells[cell])
		if view_distance <= 110.0:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(chunk, chunk, instance, prop.to_pascal_case())


## Distance from the middle of a group to its furthest corner.
func _get_spread(transforms: Array) -> float:
	var first: Transform3D = transforms[0]
	var area := AABB(first.origin, Vector3.ZERO)
	for item: Transform3D in transforms:
		area = area.expand(item.origin)
	return area.size.length() * 0.5


func _add_prop_colliders(chunk: Node3D, body: StaticBody3D, prop: String, transforms: Array[Transform3D]) -> void:
	var info: Dictionary = _prop_info.get(prop, {})
	if not info.has("collider"):
		return
	var radius: float = info["collider"]["radius"]
	var height: float = info["collider"]["height"]
	# Sizes are rounded, so most copies share one shape.
	var shapes: Dictionary[float, CylinderShape3D] = {}
	for item in transforms:
		var size := snappedf(item.basis.get_scale().y, 0.1)
		if not shapes.has(size):
			var shape := CylinderShape3D.new()
			shape.radius = radius * size
			shape.height = height * size
			shapes[size] = shape
		var at := item.origin + Vector3.UP * shapes[size].height * 0.5
		_add_shape(chunk, body, shapes[size], Transform3D(Basis.IDENTITY, at), prop.to_pascal_case() + "Shape")


# --- Street name signs ---

func _add_signs(chunk: Node3D, body: StaticBody3D, signs: Array) -> void:
	if signs.is_empty():
		return
	var board_box := _get_prop_mesh("sign_board").get_aabb()
	var top := _get_prop_mesh("sign_post").get_aabb().end.y
	var posts: Array[Transform3D] = []
	var boards: Array[Transform3D] = []
	for sign_info: Dictionary in signs:
		var foot := Vector3(sign_info["x"], 0.0, sign_info["z"])
		posts.append(Transform3D(Basis.IDENTITY, foot))
		var board_list: Array = sign_info["boards"]
		for index in board_list.size():
			var text: String = board_list[index]["text"]
			var turn := Basis(Vector3.UP, board_list[index]["yaw"])
			var width := _get_text_width(text) + BOARD_PADDING
			# The board sticks out from the post along its street.
			var height := top - BOARD_HEIGHT * 0.5 - 0.04 - index * BOARD_SPACING
			var center := foot + Vector3.UP * height + turn * Vector3(width * 0.5 + 0.03, 0.0, 0.0)
			boards.append(Transform3D(turn * Basis.from_scale(Vector3(width / board_box.size.x, 1.0, 1.0)), center))
			for side: float in [0.0, PI]:
				var face := turn * Basis(Vector3.UP, side)
				var offset := face * Vector3(0.0, 0.0, board_box.size.z * 0.5 + 0.004)
				_add_label(chunk, text, Transform3D(face, center + offset))
	_add_props(chunk, "sign_post", posts, SIGN_VIEW_DISTANCE * 1.5)
	_add_props(chunk, "sign_board", boards, SIGN_VIEW_DISTANCE * 1.5)
	_add_prop_colliders(chunk, body, "sign_post", posts)


func _add_label(chunk: Node3D, text: String, at: Transform3D) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = SIGN_FONT_SIZE
	label.pixel_size = SIGN_PIXEL_SIZE
	label.outline_size = 0
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = SIGN_VIEW_DISTANCE
	label.transform = at
	_add(chunk, chunk, label, "StreetName")


func _get_text_width(text: String) -> float:
	return ThemeDB.fallback_font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIGN_FONT_SIZE).x * SIGN_PIXEL_SIZE


# --- Nodes ---

func _add_shape(chunk: Node3D, body: StaticBody3D, shape: Shape3D, at: Transform3D, node_name: String) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = at
	_add(chunk, body, node, node_name)


func _add(chunk: Node3D, parent: Node, child: Node, node_name: String) -> void:
	child.name = node_name
	parent.add_child(child, true)
	child.owner = chunk
