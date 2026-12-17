extends SceneTree
## Generates the meshes and materials of the farm. Run after changing a model:
## godot --headless --path game -s res://farm/build_farm_assets.gd

const MESHES: String = "res://farm/meshes/"
const MATERIALS: String = "res://farm/materials/"
const CELL: float = 2.0
const SEED: int = 3828

const RED: Color = Color(0.66, 0.12, 0.09)
const CREAM: Color = Color(0.9, 0.86, 0.74)
const DARK: Color = Color(0.13, 0.13, 0.14)
const RUBBER: Color = Color(0.09, 0.09, 0.09)
const STEEL: Color = Color(0.62, 0.65, 0.67)
const GLASS: Color = Color(0.13, 0.19, 0.22)
const LAMP: Color = Color(1.0, 0.96, 0.82)
const ORANGE: Color = Color(1.0, 0.5, 0.05)
const WOOD: Color = Color(0.42, 0.31, 0.2)

var _random := RandomNumberGenerator.new()
var _paint: StandardMaterial3D
var _gloss: StandardMaterial3D


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(MESHES)
	DirAccess.make_dir_recursive_absolute(MATERIALS)
	_random.seed = SEED
	_paint = _make_paint("paint", 0.65, 0.0)
	_gloss = _make_paint("gloss", 0.22, 0.2)
	_save_crop_materials()
	_save_animal_materials()

	_save(_maize(true), "maize_near")
	_save(_maize(false), "maize_far")
	_save(_grain(true), "grain_near")
	_save(_grain(false), "grain_far")
	_save(_grass(true), "grass_near")
	_save(_grass(false), "grass_far")
	_save(_cow(), "cow")
	_save(_sheep(), "sheep")
	_save(_horse(), "horse")
	_save(_tractor(), "tractor")
	_save(_wheel(0.85, 0.5, 18), "wheel_rear")
	_save(_wheel(0.52, 0.32, 14), "wheel_front")
	_save(_mower(), "mower")
	_save(_trailer(), "trailer")
	_save(_load_heap(), "trailer_load")
	_save(_wheel(0.5, 0.36, 12), "wheel_trailer")
	_save(_milk_tank(), "milk_tank")
	_save(_coop(), "coop")
	quit()


func _save(mesh: ArrayMesh, mesh_name: String) -> void:
	var triangles := 0
	for surface in mesh.get_surface_count():
		triangles += int(mesh.surface_get_array_index_len(surface) / 3.0)
	print("%-14s %5d triangles" % [mesh_name, triangles])
	if ResourceSaver.save(mesh, MESHES + mesh_name + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Cannot save " + mesh_name)


func _make_paint(material_name: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic = metallic
	return _store(material, material_name)


func _store(material: Material, material_name: String) -> Material:
	var path := MATERIALS + material_name + ".tres"
	material.take_over_path(path)
	if ResourceSaver.save(material, path) != OK:
		push_error("Cannot save " + path)
	return material


func _save_crop_materials() -> void:
	var plants: Shader = load("res://farm/shaders/crop.gdshader")
	var block: Shader = load("res://farm/shaders/crop_block.gdshader")
	var looks := {
		"maize": {"height": 2.15, "stubble": 0.06, "cut": Color(0.55, 0.47, 0.28), "sway": 0.05,
				"top": Color(0.4, 0.5, 0.17), "side": Color(0.16, 0.25, 0.08)},
		"grain": {"height": 0.9, "stubble": 0.14, "cut": Color(0.8, 0.68, 0.38), "sway": 0.12,
				"top": Color(0.8, 0.65, 0.31), "side": Color(0.6, 0.45, 0.2)},
		"grass": {"height": 0.55, "stubble": 0.1, "cut": Color(0.5, 0.6, 0.28), "sway": 0.16,
				"top": Color(0.33, 0.45, 0.15), "side": Color(0.2, 0.32, 0.09)},
	}
	for crop: String in looks:
		var look: Dictionary = looks[crop]
		var material := ShaderMaterial.new()
		material.shader = plants
		material.set_shader_parameter("plant_height", look["height"])
		material.set_shader_parameter("stubble", look["stubble"])
		material.set_shader_parameter("stubble_color", look["cut"])
		material.set_shader_parameter("sway", look["sway"])
		_store(material, crop)
		var far := ShaderMaterial.new()
		far.shader = block
		far.set_shader_parameter("plant_height", look["height"])
		far.set_shader_parameter("top_color", look["top"])
		far.set_shader_parameter("side_color", look["side"])
		far.set_shader_parameter("macro_texture", load("res://world/textures/macro_noise.png"))
		_store(far, crop + "_block")


func _save_animal_materials() -> void:
	var coats := {
		"cow": [Color(0.16, 0.16, 0.17), Color(0.5, 0.24, 0.13), 0.43],
		"sheep": [Color(0.86, 0.83, 0.74), Color(0.78, 0.74, 0.64), 0.0],
		"horse": [Color(0.4, 0.23, 0.13), Color(0.26, 0.16, 0.11), 0.0],
	}
	for kind: String in coats:
		var look: Array = coats[kind]
		var material := ShaderMaterial.new()
		material.shader = load("res://farm/shaders/animal.gdshader")
		material.set_shader_parameter("coat_a", look[0])
		material.set_shader_parameter("coat_b", look[1])
		material.set_shader_parameter("patches", look[2])
		_store(material, kind)


# --- Crops: one cell of 2 x 2 m, centered, y up -----------------------------------------------

func _maize(near: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var rows := 3
	var columns := 6 if near else 4
	for row in rows:
		for column in columns:
			var foot := Vector3(
					((column + 0.5) / columns - 0.5) * CELL + _random.randf_range(-0.08, 0.08), 0.0,
					((row + 0.5) / rows - 0.5) * CELL + _random.randf_range(-0.07, 0.07))
			kit.uv = Vector2(foot.x, foot.z)
			var height := _random.randf_range(1.85, 2.2)
			var shade := _random.randf_range(0.88, 1.12)
			if near:
				_maize_plant(kit, foot, height, shade)
			else:
				_maize_far_plant(kit, foot, height, shade)
	if not near:
		_cushion(kit, 1.15, Color(0.13, 0.2, 0.06))
	return _finish(kit, "maize")


func _maize_plant(kit: MeshKit, foot: Vector3, height: float, shade: float) -> void:
	var stalk := Color(0.4, 0.5, 0.2) * shade
	var low := Color(0.14, 0.24, 0.07) * shade
	var high := Color(0.36, 0.52, 0.16) * shade
	var top := foot + Vector3(_random.randf_range(-0.06, 0.06), height, _random.randf_range(-0.06, 0.06))
	for side: Vector3 in [Vector3(0.018, 0, 0), Vector3(0, 0, 0.018)]:
		kit.blade(foot - side, foot + side, top, low, stalk)
	var turn := _random.randf() * PI
	for leaf in 8:
		var up := 0.22 + leaf * 0.095
		var angle := turn + leaf * PI + _random.randf_range(-0.5, 0.5)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var wide := Vector3(-out.z, 0.0, out.x) * 0.055
		var size := 0.72 * (1.0 - absf(up - 0.55) * 0.7)
		var start := foot + Vector3(0.0, up * height, 0.0)
		var middle := start + out * size * 0.5 + Vector3.UP * 0.24
		var end := start + out * size + Vector3.UP * _random.randf_range(-0.12, 0.1)
		var base := low.lerp(high, up)
		kit.blade(start, middle - wide, middle + wide, base, high.lerp(base, 0.4))
		kit.blade(middle - wide, middle + wide, end, high, high * 1.12)
	var plume := Color(0.72, 0.6, 0.32) * shade
	for i in 3:
		var angle := turn + i * TAU / 3.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		kit.blade(top + out.cross(Vector3.UP) * 0.014, top - out.cross(Vector3.UP) * 0.014,
				top + out * 0.12 + Vector3.UP * 0.26, plume, plume)
	var cob := foot + Vector3(cos(turn), 0.0, sin(turn)) * 0.05 + Vector3.UP * height * 0.5
	kit.blade(cob - Vector3(0.04, 0, 0), cob + Vector3(0.04, 0, 0), cob + Vector3(0, 0.26, 0),
			Color(0.55, 0.62, 0.25), Color(0.75, 0.62, 0.3))


func _maize_far_plant(kit: MeshKit, foot: Vector3, height: float, shade: float) -> void:
	var low := Color(0.15, 0.24, 0.07) * shade
	var high := Color(0.37, 0.5, 0.17) * shade
	var turn := _random.randf() * PI
	for i in 3:
		var angle := turn + i * PI / 3.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var wide := _random.randf_range(0.26, 0.36)
		kit.blade(foot + out * wide + Vector3.UP * height * _random.randf_range(0.7, 0.85),
				foot - out * wide + Vector3.UP * height * _random.randf_range(0.6, 0.8), foot, high, low)
	var top := foot + Vector3.UP * height
	kit.blade(foot + Vector3(0.12, height * 0.6, 0), foot + Vector3(-0.12, height * 0.6, 0), top, high,
			Color(0.6, 0.55, 0.28))
	kit.blade(foot + Vector3(0, height * 0.6, 0.12), foot + Vector3(0, height * 0.6, -0.12), top, high,
			Color(0.6, 0.55, 0.28))


func _grain(near: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var count := 230 if near else 48
	var wide := 0.008 if near else 0.05
	for i in count:
		var foot := Vector3(_random.randf_range(-1, 1), 0.0, _random.randf_range(-1, 1))
		kit.uv = Vector2(foot.x, foot.z)
		var angle := _random.randf() * TAU
		var side := Vector3(cos(angle), 0.0, sin(angle)) * wide
		var lean := Vector3(_random.randf_range(0.0, 0.14), 0.0, _random.randf_range(-0.07, 0.07))
		var height := _random.randf_range(0.68, 0.86)
		var shade := _random.randf_range(0.85, 1.12)
		var neck := foot + lean * 0.6 + Vector3.UP * height
		var gold := Color(0.86, 0.7, 0.36) * shade
		kit.blade(foot - side, foot + side, neck, Color(0.5, 0.42, 0.2) * shade, gold)
		var ear := side * (2.6 if near else 1.3)
		var tip := neck + lean * 0.8 + Vector3.UP * 0.1
		kit.blade(neck - ear - Vector3.UP * 0.05, neck + ear - Vector3.UP * 0.05, tip, gold, gold * 1.08)
	_cushion(kit, 0.2 if near else 0.5, Color(0.42, 0.32, 0.15) if near else Color(0.6, 0.46, 0.22))
	return _finish(kit, "grain")


func _grass(near: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var count := 260 if near else 55
	var wide := 0.014 if near else 0.06
	for i in count:
		var foot := Vector3(_random.randf_range(-1, 1), 0.0, _random.randf_range(-1, 1))
		kit.uv = Vector2(foot.x, foot.z)
		var angle := _random.randf() * TAU
		var side := Vector3(cos(angle), 0.0, sin(angle)) * wide
		var lean := Vector3(_random.randf_range(-0.16, 0.16), 0.0, _random.randf_range(-0.16, 0.16))
		var height := _random.randf_range(0.3, 0.58)
		var shade := _random.randf_range(0.82, 1.12)
		var seeds := i % 7 == 0
		kit.blade(foot - side, foot + side, foot + lean + Vector3.UP * height,
				Color(0.17, 0.29, 0.07) * shade,
				(Color(0.62, 0.58, 0.34) if seeds else Color(0.42, 0.56, 0.2)) * shade)
	_cushion(kit, 0.14 if near else 0.22, Color(0.2, 0.31, 0.08) if near else Color(0.25, 0.37, 0.11))
	return _finish(kit, "grass")


## A sheet between the plants that hides the soil when seen from above.
func _cushion(kit: MeshKit, height: float, color: Color) -> void:
	kit.uv = Vector2.ZERO
	var parts := 2
	for x in parts:
		for z in parts:
			var corner := Vector3(x * CELL / parts - 1.0, height, z * CELL / parts - 1.0)
			var size := CELL / parts
			kit.quad(corner, corner + Vector3(size, 0, 0), corner + Vector3(size, 0, size),
					corner + Vector3(0, 0, size), color)


func _finish(kit: MeshKit, material_name: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	kit.commit(mesh, load(MATERIALS + material_name + ".tres"))
	return mesh


# --- Animals: standing on y 0, looking at -Z, origin in the middle ------------------------------

func _leg(kit: MeshKit, part: int, at: Vector3, width: float, color: Color, hoof: Color) -> void:
	kit.uv2 = Vector2(part, 0)
	kit.uv = Vector2(at.z, at.y)
	var foot := Vector3(at.x, 0.0, at.z)
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[0.07, 0.62], [0.45, 0.6], [1.0, 1.15], [1.18, 1.3]]:
		rings.append(_flat_ring(foot + Vector3.UP * at.y * float(step[0]), width * float(step[1])))
	kit.tube(rings, color, true)
	kit.tube([_flat_ring(foot, width * 0.8), _flat_ring(foot + Vector3.UP * at.y * 0.09, width * 0.68)], hoof)


func _flat_ring(center: Vector3, radius: float) -> PackedVector3Array:
	var result: PackedVector3Array = []
	for i in 6:
		var angle := TAU * i / 6.0
		result.append(center + Vector3(cos(angle) * radius * 0.8, 0.0, sin(angle) * radius))
	return result


func _rings(steps: Array) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for step: Array in steps:
		result.append(MeshKit.oval(Vector3(0.0, step[1], step[0]), step[2], step[3]))
	return result


func _cow() -> ArrayMesh:
	var kit := MeshKit.new()
	var coat := Color(0.93, 0.91, 0.87, 1.0)
	var white := Color(0.93, 0.91, 0.87, 0.0)
	var pink := Color(0.85, 0.6, 0.55, 0.0)
	var horn := Color(0.2, 0.18, 0.17, 0.0)
	kit.tube(_rings([[-0.95, 1.2, 0.16, 0.24], [-0.82, 1.13, 0.27, 0.36], [-0.45, 1.08, 0.34, 0.41],
			[0.15, 1.04, 0.4, 0.45], [0.6, 1.08, 0.37, 0.4], [0.92, 1.16, 0.3, 0.3], [1.06, 1.22, 0.18, 0.18]]), coat, true)
	kit.tube(_rings([[0.32, 0.62, 0.1, 0.08], [0.5, 0.6, 0.18, 0.14], [0.72, 0.66, 0.14, 0.12]]), pink, true)
	for x: float in [-0.09, 0.09]:
		for z: float in [0.43, 0.58]:
			kit.cylinder(Vector3(x, 0.45, z), 1, 0.09, 0.018, pink, -1.0, 4)
	_leg(kit, 2, Vector3(-0.22, 0.82, -0.68), 0.11, white, horn)
	_leg(kit, 3, Vector3(0.22, 0.82, -0.68), 0.11, white, horn)
	_leg(kit, 4, Vector3(-0.23, 0.86, 0.8), 0.13, white, horn)
	_leg(kit, 5, Vector3(0.23, 0.86, 0.8), 0.13, white, horn)

	kit.uv2 = Vector2(1, 0)
	kit.uv = Vector2(-0.82, 1.22)
	kit.tube(_rings([[-0.72, 1.16, 0.2, 0.3], [-1.05, 1.3, 0.14, 0.22], [-1.3, 1.42, 0.11, 0.15]]), coat, true)
	kit.tube(_rings([[-1.2, 1.48, 0.08, 0.1], [-1.3, 1.47, 0.14, 0.16], [-1.48, 1.42, 0.12, 0.14],
			[-1.68, 1.36, 0.085, 0.1]]), Color(0.93, 0.91, 0.87, 0.75), true)
	kit.tube(_rings([[-1.66, 1.355, 0.088, 0.102], [-1.76, 1.335, 0.095, 0.085], [-1.8, 1.33, 0.06, 0.055]]), pink, true)
	for side: float in [-1.0, 1.0]:
		kit.tri(Vector3(side * 0.12, 1.53, -1.27), Vector3(side * 0.34, 1.52, -1.24), Vector3(side * 0.2, 1.41, -1.27), coat)
		kit.tri(Vector3(side * 0.12, 1.53, -1.265), Vector3(side * 0.2, 1.41, -1.265), Vector3(side * 0.34, 1.52, -1.235), coat)
		kit.box(Vector3(side * 0.115, 1.5, -1.43), Vector3(0.03, 0.035, 0.04), horn)
		# Yellow ear tags, every Dutch cow has them.
		kit.box(Vector3(side * 0.25, 1.46, -1.265), Vector3(0.055, 0.06, 0.02), Color(0.95, 0.75, 0.1, 0.0))
	_tail(kit, Vector3(0.0, 1.3, 1.05), 0.75, white)
	return _finish(kit, "cow")


func _tail(kit: MeshKit, at: Vector3, length: float, color: Color) -> void:
	kit.uv2 = Vector2(6, 0)
	kit.uv = Vector2(at.z, at.y)
	kit.tube([_flat_ring(at, 0.035), _flat_ring(at + Vector3(0, -0.2, 0.09), 0.025),
			_flat_ring(at + Vector3(0, -length * 0.75, 0.08), 0.018), _flat_ring(at + Vector3(0, -length * 0.85, 0.08), 0.05),
			_flat_ring(at + Vector3(0, -length, 0.08), 0.01)], color, true)


func _sheep() -> ArrayMesh:
	var kit := MeshKit.new()
	var wool := Color(1.0, 1.0, 1.0, 1.0)
	var face := Color(0.2, 0.18, 0.17, 0.0)
	kit.tube(_rings([[-0.56, 0.72, 0.12, 0.14], [-0.46, 0.69, 0.25, 0.26], [-0.15, 0.67, 0.31, 0.32],
			[0.25, 0.67, 0.32, 0.32], [0.48, 0.7, 0.25, 0.26], [0.58, 0.72, 0.12, 0.13]]), wool, true)
	_leg(kit, 2, Vector3(-0.15, 0.48, -0.36), 0.055, face, face)
	_leg(kit, 3, Vector3(0.15, 0.48, -0.36), 0.055, face, face)
	_leg(kit, 4, Vector3(-0.15, 0.48, 0.38), 0.06, face, face)
	_leg(kit, 5, Vector3(0.15, 0.48, 0.38), 0.06, face, face)
	kit.uv2 = Vector2(1, 0)
	kit.uv = Vector2(-0.46, 0.76)
	kit.tube(_rings([[-0.42, 0.74, 0.16, 0.18], [-0.62, 0.87, 0.1, 0.12], [-0.7, 0.92, 0.08, 0.1]]), wool, true)
	kit.tube(_rings([[-0.64, 0.96, 0.06, 0.07], [-0.72, 0.94, 0.085, 0.1], [-0.86, 0.88, 0.065, 0.075],
			[-0.94, 0.85, 0.035, 0.04]]), face, true)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.12, 0.97, -0.69), Vector3(0.12, 0.02, 0.06), face, Vector3(0, 0, side * -0.3))
	_tail(kit, Vector3(0.0, 0.8, 0.54), 0.22, Color(0.82, 0.79, 0.7, 0.0))
	return _finish(kit, "sheep")


func _horse() -> ArrayMesh:
	var kit := MeshKit.new()
	var coat := Color(1.0, 1.0, 1.0, 1.0)
	var mane := Color(0.1, 0.08, 0.07, 0.0)
	kit.tube(_rings([[-0.82, 1.26, 0.15, 0.2], [-0.7, 1.2, 0.24, 0.33], [-0.35, 1.18, 0.28, 0.34],
			[0.2, 1.18, 0.29, 0.33], [0.58, 1.24, 0.29, 0.34], [0.82, 1.26, 0.2, 0.26], [0.92, 1.26, 0.1, 0.14]]), coat, true)
	_leg(kit, 2, Vector3(-0.16, 1.0, -0.58), 0.095, coat, mane)
	_leg(kit, 3, Vector3(0.16, 1.0, -0.58), 0.095, coat, mane)
	_leg(kit, 4, Vector3(-0.17, 1.04, 0.66), 0.11, coat, mane)
	_leg(kit, 5, Vector3(0.17, 1.04, 0.66), 0.11, coat, mane)
	kit.uv2 = Vector2(1, 0)
	kit.uv = Vector2(-0.66, 1.34)
	kit.tube(_rings([[-0.58, 1.26, 0.18, 0.28], [-0.88, 1.56, 0.11, 0.2], [-1.08, 1.82, 0.085, 0.13]]), coat, true)
	kit.tube(_rings([[-1.02, 1.9, 0.06, 0.09], [-1.12, 1.87, 0.1, 0.13], [-1.38, 1.72, 0.07, 0.09],
			[-1.55, 1.63, 0.06, 0.065], [-1.6, 1.6, 0.03, 0.035]]), coat, true)
	kit.box(Vector3(0, 1.72, -0.82), Vector3(0.04, 0.62, 0.13), mane, Vector3(-0.72, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.05, 2.02, -1.05), Vector3(0.04, 0.12, 0.05), coat)
	_tail(kit, Vector3(0.0, 1.42, 0.9), 0.95, mane)
	return _finish(kit, "horse")


# --- Machines: standing on y 0, driving towards -Z ----------------------------------------------

func _tractor() -> ArrayMesh:
	var kit := MeshKit.new()
	# Chassis, gearbox and axles.
	kit.box(Vector3(0, 0.78, -0.75), Vector3(0.46, 0.34, 2.3), DARK)
	kit.box(Vector3(0, 0.88, 0.75), Vector3(0.62, 0.52, 1.1), DARK)
	kit.cylinder(Vector3(0, 0.85, 0.95), 0, 1.5, 0.13, DARK)
	kit.box(Vector3(0, 0.55, -1.45), Vector3(1.25, 0.14, 0.18), DARK)
	# Weights at the front, step, hitch at the back.
	kit.box(Vector3(0, 0.82, -2.22), Vector3(0.72, 0.34, 0.26), DARK)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.62, 0.62, -0.18), Vector3(0.34, 0.05, 0.42), DARK)
		kit.box(Vector3(side * 0.62, 0.9, -0.14), Vector3(0.3, 0.05, 0.34), DARK)
		kit.box(Vector3(side * 0.3, 0.62, 1.55), Vector3(0.07, 0.09, 0.75), DARK)
		kit.box(Vector3(side * 0.46, 1.0, -0.22), Vector3(0.22, 0.34, 0.5), DARK)
	# Grille and the dark sides of the engine.
	kit.box(Vector3(0, 1.22, -2.075), Vector3(0.56, 0.46, 0.04), DARK)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.355, 1.2, -1.35), Vector3(0.03, 0.26, 1.0), DARK)
	for i in 4:
		kit.box(Vector3(0, 1.07 + i * 0.1, -2.1), Vector3(0.5, 0.025, 0.03), STEEL)
	# Exhaust and air intake.
	kit.cylinder(Vector3(0.43, 1.95, -0.62), 1, 1.15, 0.05, STEEL)
	kit.cylinder(Vector3(0.43, 1.75, -0.62), 1, 0.5, 0.085, DARK)
	kit.cylinder(Vector3(-0.43, 1.72, -0.62), 1, 0.6, 0.06, DARK)
	kit.cylinder(Vector3(-0.43, 2.05, -0.62), 1, 0.12, 0.1, DARK)
	# Mirrors and the steering column side of the cab.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.86, 2.3, -0.42), Vector3(0.34, 0.03, 0.03), DARK)
		kit.box(Vector3(side * 1.0, 2.15, -0.42), Vector3(0.16, 0.3, 0.04), DARK)

	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)

	# Hood, slightly sloped and narrower at the nose.
	kit.tube([_hood_ring(-2.08, 0.3, 1.0, 1.44), _hood_ring(-1.9, 0.345, 0.98, 1.52),
			_hood_ring(-0.5, 0.36, 0.98, 1.66)], RED)
	kit.box(Vector3(0, 1.36, -1.2), Vector3(0.735, 0.05, 1.4), CREAM, Vector3(0.1, 0, 0))
	# Cab: lower body, glass, pillars and roof.
	kit.box(Vector3(0, 1.28, 0.32), Vector3(1.16, 0.36, 1.35), RED)
	kit.box(Vector3(0, 1.98, 0.32), Vector3(1.14, 1.06, 1.3), GLASS)
	for x: float in [-0.57, 0.57]:
		for z: float in [-0.33, 0.45, 0.97]:
			kit.box(Vector3(x, 1.98, z), Vector3(0.07, 1.08, 0.07), RED)
	kit.box(Vector3(0, 2.56, 0.32), Vector3(1.32, 0.12, 1.56), CREAM)
	kit.box(Vector3(0, 2.65, 0.32), Vector3(1.12, 0.07, 1.3), CREAM)
	# Fenders over the rear wheels.
	for side: float in [-1.0, 1.0]:
		var outer: Array[PackedVector3Array] = []
		for i in 7:
			var angle := lerpf(-0.15, PI * 0.86, i / 6.0)
			var out := Vector3(0.0, sin(angle), -cos(angle))
			var center := Vector3(side * 0.86, 0.86, 0.95)
			var ring: PackedVector3Array = []
			for corner: Vector2 in [Vector2(-0.3, 0.93), Vector2(0.3, 0.93), Vector2(0.3, 0.98), Vector2(-0.3, 0.98)]:
				ring.append(center + out * corner.y + Vector3(corner.x, 0, 0))
			outer.append(ring)
		kit.tube(outer, RED)
		kit.box(Vector3(side * 0.44, 1.1, 0.4), Vector3(0.3, 0.1, 0.9), RED)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.2, 1.36, -2.085), Vector3(0.17, 0.11, 0.06), LAMP)
		kit.box(Vector3(side * 0.5, 2.55, -0.48), Vector3(0.16, 0.08, 0.05), LAMP)
		kit.box(Vector3(side * 1.05, 1.5, 1.72), Vector3(0.14, 0.12, 0.05), Color(0.8, 0.06, 0.04))
		kit.box(Vector3(side * 1.13, 1.82, 0.72), Vector3(0.06, 0.09, 0.12), ORANGE)
	kit.cylinder(Vector3(-0.45, 2.76, 0.85), 1, 0.16, 0.065, ORANGE)
	kit.commit(mesh, _gloss)
	return mesh


func _hood_ring(z: float, half: float, low: float, high: float) -> PackedVector3Array:
	return [Vector3(-half, low, z), Vector3(half, low, z), Vector3(half, high - 0.12, z),
			Vector3(half - 0.12, high, z), Vector3(-half + 0.12, high, z), Vector3(-half, high - 0.12, z)]


## A tractor tire with a rim, around the x axis.
func _wheel(radius: float, width: float, lugs: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[-0.5, 0.62], [-0.5, 0.86], [-0.36, 0.94], [0.36, 0.94], [0.5, 0.86], [0.5, 0.62]]:
		rings.append(MeshKit.new().circle(Vector3.ZERO, 0, float(step[0]) * width, float(step[1]) * radius, 20))
	kit.tube(rings, RUBBER)
	for i in lugs * 2:
		var side := 1.0 if i % 2 == 0 else -1.0
		kit.pose = Transform3D(Basis(Vector3.RIGHT, TAU * i / (lugs * 2.0)), Vector3.ZERO)
		kit.box(Vector3(side * width * 0.24, radius * 0.96, 0.0), Vector3(width * 0.5, radius * 0.09, radius * 0.085),
				RUBBER * 1.5, Vector3(0, side * 0.6, 0))
	kit.pose = Transform3D.IDENTITY
	kit.cylinder(Vector3.ZERO, 0, width * 1.02, radius * 0.6, CREAM, -1.0, 16)
	kit.cylinder(Vector3.ZERO, 0, width * 1.06, radius * 0.36, CREAM * 0.78, -1.0, 12)
	kit.cylinder(Vector3.ZERO, 0, width * 1.16, radius * 0.16, RED, -1.0, 8)
	for i in 6:
		kit.pose = Transform3D(Basis(Vector3.RIGHT, TAU * i / 6.0), Vector3.ZERO)
		kit.box(Vector3(0, radius * 0.48, 0), Vector3(width * 1.05, radius * 0.1, radius * 0.16), DARK)
	kit.pose = Transform3D.IDENTITY
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	return mesh


## Disc mower. The origin is the hitch of the tractor, 0.6 m above the ground.
func _mower() -> ArrayMesh:
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.22, 0.12, 0.35), Vector3(0.06, 0.07, 0.8), DARK, Vector3(0.15, 0, side * 0.1))
	kit.box(Vector3(0, 0.35, 0.3), Vector3(0.07, 0.07, 0.75), DARK, Vector3(0.45, 0, 0))
	kit.box(Vector3(0, 0.12, 0.72), Vector3(0.7, 0.45, 0.14), RED)
	kit.box(Vector3(0, -0.1, 1.15), Vector3(3.1, 0.12, 0.85), RED)
	kit.box(Vector3(0, -0.02, 1.15), Vector3(3.14, 0.05, 0.3), CREAM)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 1.56, -0.2, 1.15), Vector3(0.04, 0.34, 0.85), RED)
	# Curtain around the discs.
	kit.box(Vector3(0, -0.26, 0.73), Vector3(3.1, 0.24, 0.02), DARK)
	kit.box(Vector3(0, -0.26, 1.57), Vector3(3.1, 0.24, 0.02), DARK)
	for i in 5:
		kit.cylinder(Vector3(-1.2 + i * 0.6, -0.42, 1.15), 1, 0.05, 0.27, STEEL)
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	return mesh


## Chopper and tipping trailer. The origin is the hitch, the axle is 3.4 m behind it.
func _trailer() -> ArrayMesh:
	var kit := MeshKit.new()
	var green := Color(0.16, 0.33, 0.24)
	kit.box(Vector3(0, 0.0, 0.7), Vector3(0.12, 0.12, 1.5), DARK)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.36, 0.05, 3.1), Vector3(0.14, 0.18, 3.9), DARK)
	kit.cylinder(Vector3(0, -0.1, 3.4), 0, 1.7, 0.06, DARK)
	kit.box(Vector3(0, 0.3, 3.15), Vector3(2.1, 0.08, 3.9), DARK)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 1.05, 0.95, 3.15), Vector3(0.07, 1.25, 3.9), green)
		kit.box(Vector3(side * 1.08, 1.56, 3.15), Vector3(0.09, 0.09, 3.94), CREAM)
		for i in 5:
			kit.box(Vector3(side * 1.1, 0.93, 1.35 + i * 0.9), Vector3(0.06, 1.2, 0.09), green * 0.8)
	for z: float in [1.2, 5.1]:
		kit.box(Vector3(0, 0.95, z), Vector3(2.1, 1.25, 0.07), green)
		kit.box(Vector3(0, 1.56, z), Vector3(2.16, 0.09, 0.09), CREAM)
	kit.box(Vector3(0.85, 0.5, 5.15), Vector3(0.16, 0.12, 0.04), Color(0.8, 0.06, 0.04))
	kit.box(Vector3(-0.85, 0.5, 5.15), Vector3(0.16, 0.12, 0.04), Color(0.8, 0.06, 0.04))
	# The chopper with its curved spout.
	kit.box(Vector3(0.55, 0.15, 0.62), Vector3(0.9, 0.6, 0.5), RED)
	kit.cylinder(Vector3(0.55, 0.95, 0.62), 1, 1.1, 0.11, RED)
	kit.box(Vector3(0.45, 1.75, 0.9), Vector3(0.2, 0.16, 0.95), RED, Vector3(-0.5, 0.25, 0))
	kit.box(Vector3(0.33, 1.95, 1.5), Vector3(0.2, 0.14, 0.5), RED, Vector3(0.25, 0.25, 0))
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	return mesh


## The load, scaled in height while harvesting. Its top is white, the color comes from the material.
func _load_heap() -> ArrayMesh:
	var kit := MeshKit.new()
	var ring_low: PackedVector3Array = []
	var ring_high: PackedVector3Array = []
	for i in 12:
		var angle := TAU * i / 12.0
		var corner := Vector3(clampf(cos(angle) * 1.5, -1.0, 1.0), 0.0, clampf(sin(angle) * 2.6, -1.88, 1.88))
		ring_low.append(corner)
		ring_high.append(Vector3(corner.x, 0.85, corner.z))
	var peak: PackedVector3Array = []
	for corner in ring_high:
		peak.append(Vector3(corner.x * 0.35, 1.3, corner.z * 0.55))
	kit.tube([ring_low, ring_high, peak], Color.WHITE)
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	return mesh


# --- Places to sell ----------------------------------------------------------------------------

func _milk_tank() -> ArrayMesh:
	var kit := MeshKit.new()
	var concrete := Color(0.62, 0.61, 0.58)
	kit.box(Vector3(0, 0.06, 0), Vector3(2.9, 0.12, 2.1), concrete)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.45, 0.45]:
			kit.cylinder(Vector3(x, 0.35, z), 1, 0.5, 0.05, STEEL * 0.8)
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	var shine := Color(0.8, 0.83, 0.85)
	var rings: Array[PackedVector3Array] = []
	for step: Array in [[-1.2, 0.35], [-1.12, 0.6], [-0.95, 0.74], [0.95, 0.74], [1.12, 0.6], [1.2, 0.35]]:
		rings.append(kit.circle(Vector3(0, 1.22, 0), 0, step[0], step[1], 18))
	kit.tube(rings, shine, true)
	for x: float in [-0.6, 0.6]:
		kit.cylinder(Vector3(x, 1.22, 0), 0, 0.06, 0.755, STEEL * 0.8, -1.0, 18)
	kit.cylinder(Vector3(0, 2.0, 0), 1, 0.16, 0.24, STEEL)
	kit.cylinder(Vector3(0, 0.75, -0.72), 2, 0.3, 0.06, STEEL * 0.7)
	kit.box(Vector3(0.95, 1.1, -0.72), Vector3(0.42, 0.55, 0.16), Color(0.2, 0.36, 0.5))
	kit.box(Vector3(0.95, 1.2, -0.81), Vector3(0.3, 0.16, 0.02), Color(0.5, 0.9, 0.6))
	kit.commit(mesh, _gloss)
	return mesh


## Weighing shed with a counter at the front (-Z) and sacks beside it.
func _coop() -> ArrayMesh:
	var kit := MeshKit.new()
	var planks := Color(0.2, 0.35, 0.27)
	kit.box(Vector3(0, 0.05, -0.2), Vector3(4.6, 0.1, 4.0), Color(0.6, 0.59, 0.56))
	kit.box(Vector3(0, 1.3, 0.45), Vector3(3.6, 2.4, 2.4), planks)
	for i in 13:
		kit.box(Vector3(-1.74 + i * 0.29, 1.3, -0.765), Vector3(0.03, 2.4, 0.02), planks * 0.7)
	for x: float in [-1.8, 1.8]:
		for z: float in [-0.75, 1.65]:
			kit.box(Vector3(x, 1.3, z), Vector3(0.12, 2.4, 0.12), CREAM)
	# Pitched roof along x.
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0, 2.83, 0.45 + side * 0.78), Vector3(4.1, 0.1, 1.8), Color(0.5, 0.22, 0.16), Vector3(side * 0.5, 0, 0))
	for x: float in [-1.76, 1.76]:
		kit.tri(Vector3(x, 2.45, -0.75), Vector3(x, 2.45, 1.65), Vector3(x, 3.15, 0.45), CREAM, Vector3(0, 2.6, 0.45))
	# Window with a counter.
	kit.box(Vector3(-0.55, 1.5, -0.78), Vector3(1.5, 0.95, 0.06), CREAM)
	kit.box(Vector3(-0.55, 1.5, -0.8), Vector3(1.34, 0.8, 0.06), GLASS)
	kit.box(Vector3(-0.55, 1.0, -0.95), Vector3(1.7, 0.06, 0.4), WOOD)
	kit.box(Vector3(1.1, 1.1, -0.78), Vector3(0.9, 2.0, 0.06), CREAM)
	kit.box(Vector3(1.1, 1.08, -0.8), Vector3(0.78, 1.9, 0.06), RED)
	kit.box(Vector3(0.82, 1.1, -0.85), Vector3(0.04, 0.14, 0.05), STEEL)
	# Scale with a dial, sacks of grain.
	kit.box(Vector3(-1.7, 0.16, -1.5), Vector3(0.9, 0.12, 0.9), STEEL * 0.7)
	kit.box(Vector3(-1.7, 0.75, -1.1), Vector3(0.08, 1.1, 0.08), STEEL * 0.7)
	kit.cylinder(Vector3(-1.7, 1.35, -1.14), 2, 0.08, 0.2, CREAM)
	kit.box(Vector3(-1.7, 1.41, -1.19), Vector3(0.02, 0.15, 0.01), RED)
	var jute := Color(0.72, 0.6, 0.4)
	for sack: Array in [[-1.75, 0.38, -1.5, 0.2], [1.75, 0.26, -1.2, 0.5], [1.75, 0.26, -1.75, 0.1], [1.72, 0.55, -1.45, 0.9]]:
		kit.box(Vector3(sack[0], sack[1], sack[2]), Vector3(0.62, 0.32, 0.42), jute, Vector3(0, sack[3], 0))
	# Frame of the sign, the text is a Label3D in the scene.
	kit.box(Vector3(0, 2.2, -0.98), Vector3(2.7, 0.4, 0.07), CREAM)
	var mesh := ArrayMesh.new()
	kit.commit(mesh, _paint)
	return mesh
