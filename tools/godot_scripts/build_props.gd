extends SceneTree
## Generates the low poly street props as ArrayMesh files.
##
## godot --headless --path game -s <this file> -- --out=res://world/props
## Every prop stands on y 0 and faces -Z.

const DEFAULT_FOLDER: String = "res://world/props"

const BARK := Color(0.36, 0.27, 0.2)
const STEEL := Color(0.42, 0.45, 0.46)
const DARK := Color(0.12, 0.13, 0.14)
const WOOD := Color(0.5, 0.35, 0.22)
const WHITE := Color(0.95, 0.95, 0.93)
const SIGN_BLUE := Color(0.03, 0.2, 0.55)
const POST_RED := Color(0.78, 0.12, 0.1)

## View distance in meters and an optional collider as radius and height.
const SETTINGS: Dictionary[String, Array] = {
	"tree_a": [500, 0.22, 3.0], "tree_b": [500, 0.18, 3.0], "tree_c": [500, 0.2, 3.0],
	"shrub": [160], "street_lamp": [300, 0.09, 5.0], "traffic_light": [250, 0.09, 3.2],
	"bench": [120, 0.5, 0.5], "bin": [120, 0.25, 1.0], "bollard": [100, 0.09, 0.9],
	"post_box": [120, 0.3, 1.4], "bus_stop": [220, 0.7, 2.4], "power_tower": [1200, 1.6, 12.0],
	"sign_post": [120, 0.05, 2.6], "sign_board": [120],
}

var _surfaces: Dictionary[String, SurfaceTool] = {}
var _materials: Dictionary[String, StandardMaterial3D] = {}


func _initialize() -> void:
	var folder := DEFAULT_FOLDER
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	var info := {}
	for prop in SETTINGS:
		_surfaces.clear()
		call("_build_" + prop)
		var mesh := _commit()
		var error := ResourceSaver.save(mesh, folder.path_join(prop + ".res"), ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			push_error("Could not save " + prop)
			quit(1)
			return
		var settings: Array = SETTINGS[prop]
		info[prop] = {"view_distance": settings[0]}
		if settings.size() == 3:
			info[prop]["collider"] = {"radius": settings[1], "height": settings[2]}
		var vertices := 0
		for surface in mesh.get_surface_count():
			vertices += mesh.surface_get_array_len(surface)
		print("%s: %d triangles, size %s" % [prop, roundi(vertices / 3.0), mesh.get_aabb().size])
	var file := FileAccess.open(folder.path_join("props.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t") + "\n")
	file.close()
	quit()


# --- Trees --------------------------------------------------------------------------------

func _build_tree_a() -> void:
	_cylinder("bark", BARK, Vector3.ZERO, Vector3(0.05, 3.2, 0), 0.22, 0.13, 6)
	_cylinder("bark", BARK, Vector3(0.03, 2.3, 0), Vector3(1.0, 3.9, 0.3), 0.09, 0.04, 5)
	_cylinder("bark", BARK, Vector3(0.03, 2.5, 0), Vector3(-0.8, 4.0, -0.6), 0.09, 0.04, 5)
	_blob("leaf_a", Color(0.27, 0.43, 0.17), Vector3(0, 5.0, 0), Vector3(2.1, 1.9, 2.1), 1)
	_blob("leaf_b", Color(0.33, 0.5, 0.2), Vector3(1.2, 4.2, 0.5), Vector3(1.4, 1.2, 1.4), 2)
	_blob("leaf_c", Color(0.23, 0.38, 0.15), Vector3(-1.1, 4.3, -0.7), Vector3(1.5, 1.25, 1.5), 3)


func _build_tree_b() -> void:
	# Slender street tree, such as a young lime or hornbeam.
	_cylinder("bark", BARK, Vector3.ZERO, Vector3(0, 2.8, 0), 0.16, 0.1, 6)
	_blob("leaf_a", Color(0.36, 0.5, 0.2), Vector3(0, 3.7, 0), Vector3(1.35, 1.5, 1.35), 4)
	_blob("leaf_b", Color(0.42, 0.56, 0.24), Vector3(0.1, 5.2, 0.1), Vector3(1.05, 1.6, 1.05), 5)


func _build_tree_c() -> void:
	_cylinder("bark", BARK, Vector3.ZERO, Vector3(0, 2.0, 0), 0.2, 0.14, 6)
	var tiers := [[1.2, 1.9, 2.9], [2.7, 1.55, 2.6], [4.1, 1.15, 2.4], [5.5, 0.75, 2.2]]
	for index in tiers.size():
		var tier: Array = tiers[index]
		var shade := Color(0.13, 0.28, 0.17).lightened(index * 0.04)
		var low: float = tier[0]
		var radius: float = tier[1]
		var height: float = tier[2]
		_cylinder("needles_%d" % index, shade, Vector3(0, low, 0), Vector3(0, low + height, 0), radius, 0.0, 9)


func _build_shrub() -> void:
	_blob("leaf_a", Color(0.26, 0.4, 0.17), Vector3(0.1, 0.55, 0), Vector3(0.8, 0.65, 0.75), 6)
	_blob("leaf_b", Color(0.33, 0.46, 0.2), Vector3(-0.45, 0.4, 0.3), Vector3(0.55, 0.45, 0.5), 7)


# --- Street furniture ---------------------------------------------------------------------

func _build_street_lamp() -> void:
	_cylinder("steel", STEEL, Vector3.ZERO, Vector3(0, 0.9, 0), 0.09, 0.08, 8)
	_cylinder("steel", STEEL, Vector3(0, 0.9, 0), Vector3(0, 5.2, 0), 0.06, 0.045, 8)
	# Curved arm towards the road.
	var previous := Vector3(0, 5.2, 0)
	for step in range(1, 6):
		var angle := step / 5.0 * PI * 0.5
		var next := Vector3(0, 5.2 + sin(angle) * 0.6, -(1.0 - cos(angle)) * 0.9)
		_cylinder("steel", STEEL, previous, next, 0.04, 0.04, 6)
		previous = next
	_box("steel", STEEL, Vector3(0, 5.8, -1.2), Vector3(0.24, 0.09, 0.66))
	_box("lamp", Color(1.0, 0.95, 0.82), Vector3(0, 5.745, -1.2), Vector3(0.18, 0.03, 0.52), 0.6)


func _build_traffic_light() -> void:
	_cylinder("steel", STEEL, Vector3.ZERO, Vector3(0, 3.35, 0), 0.06, 0.06, 8)
	_box("board", DARK, Vector3(0, 2.85, -0.1), Vector3(0.46, 1.06, 0.03))
	_box("board", DARK, Vector3(0, 2.85, -0.19), Vector3(0.28, 0.88, 0.18))
	# White edge of the back board.
	for side: float in [-1.0, 1.0]:
		_box("edge", WHITE, Vector3(side * 0.22, 2.85, -0.118), Vector3(0.025, 1.06, 0.006))
		_box("edge", WHITE, Vector3(0, 2.85 + side * 0.52, -0.118), Vector3(0.46, 0.025, 0.006))
	var lights := {"red": Color(0.9, 0.08, 0.05), "amber": Color(0.45, 0.27, 0.02), "green": Color(0.03, 0.3, 0.1)}
	var height := 3.13
	for light: String in lights:
		var color: Color = lights[light]
		_cylinder(light, color, Vector3(0, height, -0.27), Vector3(0, height, -0.295), 0.1, 0.1, 10,
				1.5 if light == "red" else 0.0)
		_box("board", DARK, Vector3(0, height + 0.12, -0.34), Vector3(0.24, 0.02, 0.14))
		height -= 0.28


func _build_bench() -> void:
	for side: float in [-0.7, 0.7]:
		_box("steel", DARK, Vector3(side, 0.21, 0), Vector3(0.06, 0.42, 0.42))
		_box("steel", DARK, Vector3(side, 0.62, 0.22), Vector3(0.06, 0.5, 0.05))
	for slat in 4:
		_box("wood", WOOD, Vector3(0, 0.44, -0.18 + slat * 0.12), Vector3(1.8, 0.04, 0.1))
	for slat in 3:
		_box("wood", WOOD, Vector3(0, 0.58 + slat * 0.13, 0.185), Vector3(1.8, 0.1, 0.035))


func _build_bin() -> void:
	_cylinder("body", Color(0.2, 0.29, 0.24), Vector3(0, 0.08, 0), Vector3(0, 0.9, 0), 0.22, 0.25, 10)
	_cylinder("foot", DARK, Vector3.ZERO, Vector3(0, 0.08, 0), 0.16, 0.16, 8)
	_cylinder("lid", DARK, Vector3(0, 0.9, 0), Vector3(0, 1.03, 0), 0.27, 0.12, 10)
	_box("lid", DARK, Vector3(0, 0.76, -0.235), Vector3(0.26, 0.12, 0.03))


func _build_bollard() -> void:
	_cylinder("pole", Color(0.45, 0.15, 0.1), Vector3.ZERO, Vector3(0, 0.85, 0), 0.075, 0.07, 8)
	_cylinder("pole", Color(0.45, 0.15, 0.1), Vector3(0, 0.85, 0), Vector3(0, 0.91, 0), 0.07, 0.02, 8)
	_cylinder("ring", WHITE, Vector3(0, 0.66, 0), Vector3(0, 0.76, 0), 0.077, 0.076, 8)


func _build_post_box() -> void:
	for side: float in [-0.2, 0.2]:
		_box("legs", STEEL, Vector3(side, 0.3, 0.03), Vector3(0.07, 0.6, 0.07))
	_box("red", POST_RED, Vector3(0, 0.98, 0), Vector3(0.64, 0.8, 0.42))
	_box("red", POST_RED, Vector3(0, 1.42, 0.02), Vector3(0.58, 0.08, 0.36))
	_box("white", WHITE, Vector3(0, 0.82, -0.215), Vector3(0.42, 0.22, 0.01))
	_box("slot", DARK, Vector3(-0.15, 1.2, -0.215), Vector3(0.24, 0.05, 0.012))
	_box("slot", DARK, Vector3(0.15, 1.2, -0.215), Vector3(0.24, 0.05, 0.012))


func _build_bus_stop() -> void:
	# Shelter that is open towards the road, with a stop sign beside it.
	var glass := Color(0.6, 0.75, 0.8, 0.35)
	for x: float in [-1.7, 1.7]:
		for z: float in [0.65, -0.55]:
			_box("frame", DARK, Vector3(x, 1.2, z), Vector3(0.07, 2.4, 0.07))
		_box("glass", glass, Vector3(x, 1.2, 0.05), Vector3(0.02, 1.8, 1.1))
	_box("glass", glass, Vector3(0, 1.2, 0.65), Vector3(3.3, 1.8, 0.02))
	_box("frame", DARK, Vector3(0, 2.45, 0.0), Vector3(3.8, 0.1, 1.7))
	_box("seat", WOOD, Vector3(0.2, 0.46, 0.42), Vector3(2.2, 0.05, 0.34))
	for x: float in [-0.7, 1.1]:
		_box("frame", DARK, Vector3(x, 0.23, 0.42), Vector3(0.05, 0.44, 0.28))
	_cylinder("pole", STEEL, Vector3(2.4, 0, -0.5), Vector3(2.4, 2.7, -0.5), 0.035, 0.035, 6)
	_box("sign", Color(0.95, 0.75, 0.1), Vector3(2.4, 2.45, -0.5), Vector3(0.5, 0.5, 0.04))
	_box("sign_dark", DARK, Vector3(2.4, 2.45, -0.5), Vector3(0.34, 0.2, 0.05))


func _build_power_tower() -> void:
	var levels := [[0.0, 2.6], [7.0, 1.9], [14.0, 1.25], [20.0, 0.8], [26.0, 0.55], [31.0, 0.1]]
	for index in levels.size() - 1:
		var low: float = levels[index][0]
		var high: float = levels[index + 1][0]
		var wide: float = levels[index][1]
		var narrow: float = levels[index + 1][1]
		var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for corner in 4:
			var a: Vector2 = corners[corner]
			var b: Vector2 = corners[(corner + 1) % 4]
			var a_low := Vector3(a.x * wide, low, a.y * wide)
			var b_low := Vector3(b.x * wide, low, b.y * wide)
			var a_high := Vector3(a.x * narrow, high, a.y * narrow)
			var b_high := Vector3(b.x * narrow, high, b.y * narrow)
			_cylinder("steel", STEEL, a_low, a_high, 0.1, 0.1, 4)
			_cylinder("steel", STEEL, a_low, b_high, 0.05, 0.05, 3)
			_cylinder("steel", STEEL, b_low, a_high, 0.05, 0.05, 3)
			_cylinder("steel", STEEL, a_high, b_high, 0.05, 0.05, 3)
	for arm: Array in [[20.0, 5.2], [25.0, 4.0]]:
		var height: float = arm[0]
		var reach: float = arm[1]
		for side: float in [-1.0, 1.0]:
			var tip := Vector3(side * reach, height, 0)
			_cylinder("steel", STEEL, Vector3(0, height, 0.6), tip, 0.08, 0.05, 4)
			_cylinder("steel", STEEL, Vector3(0, height, -0.6), tip, 0.08, 0.05, 4)
			_cylinder("steel", STEEL, Vector3(0, height + 1.6, 0), tip, 0.06, 0.05, 4)
			_cylinder("insulator", Color(0.35, 0.2, 0.15), tip, tip + Vector3.DOWN * 1.4, 0.1, 0.1, 5)


func _build_sign_post() -> void:
	_cylinder("steel", STEEL, Vector3.ZERO, Vector3(0, 2.58, 0), 0.035, 0.035, 8)
	_cylinder("steel", DARK, Vector3(0, 2.58, 0), Vector3(0, 2.62, 0), 0.037, 0.02, 8)


func _build_sign_board() -> void:
	# White plate with a slightly thicker blue center, so a white edge remains.
	_box("white", WHITE, Vector3.ZERO, Vector3(1.0, 0.2, 0.02))
	_box("blue", SIGN_BLUE, Vector3.ZERO, Vector3(0.975, 0.175, 0.026))


# --- Building blocks ----------------------------------------------------------------------

func _surface(key: String, color: Color, glow: float) -> SurfaceTool:
	if not _surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[key] = tool
		var material := StandardMaterial3D.new()
		material.resource_name = key
		material.albedo_color = color
		material.roughness = 0.8
		if key in ["steel", "frame", "pole"]:
			material.metallic = 0.3
			material.roughness = 0.5
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.roughness = 0.1
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = glow
		_materials[key] = material
	return _surfaces[key]


func _commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in _surfaces:
		_surfaces[key].set_material(_materials[key])
		_surfaces[key].commit(mesh)
	return mesh


## Adds a flat shaded triangle that faces away from the given inner point.
func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	var points: Array[Vector3] = [a, c, b]
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		normal = -normal
		points = [a, b, c]
	# Godot sees clockwise triangles as front faces.
	for point in points:
		tool.set_normal(normal)
		tool.add_vertex(point)


func _box(key: String, color: Color, center: Vector3, size: Vector3, glow: float = 0.0) -> void:
	var tool := _surface(key, color, glow)
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side * half[axis]
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := center + out
			_triangle(tool, middle - u - v, middle + u - v, middle + u + v, center)
			_triangle(tool, middle - u - v, middle + u + v, middle - u + v, center)


func _cylinder(key: String, color: Color, from: Vector3, to: Vector3, radius_from: float, radius_to: float,
		sides: int, glow: float = 0.0) -> void:
	var tool := _surface(key, color, glow)
	var axis := (to - from).normalized()
	var helper := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := axis.cross(helper).normalized()
	var v := axis.cross(u)
	var middle := (from + to) * 0.5
	for side in sides:
		var a := TAU * side / sides
		var b := TAU * (side + 1) / sides
		var out_a := u * cos(a) + v * sin(a)
		var out_b := u * cos(b) + v * sin(b)
		var low_a := from + out_a * radius_from
		var low_b := from + out_b * radius_from
		var high_a := to + out_a * radius_to
		var high_b := to + out_b * radius_to
		_triangle(tool, low_a, low_b, high_b, middle)
		_triangle(tool, low_a, high_b, high_a, middle)
		_triangle(tool, from, low_a, low_b, middle)
		_triangle(tool, to, high_a, high_b, middle)


## Adds a lumpy ball, used for leaves.
func _blob(key: String, color: Color, center: Vector3, radii: Vector3, variation: int) -> void:
	var tool := _surface(key, color, 0.0)
	var noise := RandomNumberGenerator.new()
	noise.seed = variation
	const RINGS: int = 5
	const SIDES: int = 9
	var points: Array[Array] = []
	for ring in RINGS + 1:
		var row: Array[Vector3] = []
		var tilt := PI * ring / RINGS
		for side in SIDES:
			var turn := TAU * (side + (0.5 if ring % 2 == 1 else 0.0)) / SIDES
			var lump := noise.randf_range(0.86, 1.12)
			if ring == 0 or ring == RINGS:
				lump = 1.0
			row.append(center + Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn)) * radii * lump)
		points.append(row)
	for ring in RINGS:
		for side in SIDES:
			var next := (side + 1) % SIDES
			_triangle(tool, points[ring][side], points[ring][next], points[ring + 1][next], center)
			_triangle(tool, points[ring][side], points[ring + 1][next], points[ring + 1][side], center)
