class_name CropField
extends Node3D
## One field with a crop, divided in cells of 2 m. Plants exist only near the camera,
## further away the field is a simple block. Cut cells grow back in a few stages.

const CELL: float = 2.0
## Cells per side of a group of plants that appears at once.
const PATCH: int = 16
const CUT: int = 0
const RIPE: int = 255
## Part of the regrow time and the height that a cell has from then on.
const STAGES: Array[Vector2] = [Vector2(0.55, 0.35), Vector2(0.8, 0.7), Vector2(1.0, 1.0)]
const BLOCK_HEIGHTS: Dictionary[StringName, float] = {&"maize": 1.95, &"grain": 0.82, &"grass": 0.42}
const SIDES: PackedVector3Array = [Vector3.UP, Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
## Fixed random numbers for the look of the cells.
const HASHES: PackedInt32Array = [0, 2, 3, 1, 2, 0, 1, 3, 1, 3, 0, 2]

var crop: StringName = &"maize"
## Whether the tractor can work here. Other fields are scenery.
var is_own: bool = false
var columns: int = 0
var rows: int = 0
var settings: FarmData

var _runs: Array = []
## Growth per cell, row by row. Cells outside the field are 0.
var _growth: PackedByteArray = []
var _image: Image = null
var _texture: ImageTexture = null
var _is_changed: bool = false
var _block: MeshInstance3D = null
var _patches: Dictionary[Vector2i, Node3D] = {}
var _detail_distance: float = 30.0
var _near_material: ShaderMaterial
var _shadow_material: ShaderMaterial = null
var _far_material: ShaderMaterial
var _block_material: ShaderMaterial

## Cut cells in order of time, and per stage how many of them have passed it.
var _cut_cells: PackedInt32Array = []
var _cut_times: PackedFloat64Array = []
var _passed: PackedInt32Array = [0, 0, 0]
var _clock: float = 0.0


static func create(data: Dictionary, farm_settings: FarmData) -> CropField:
	var field := CropField.new()
	field.name = data["name"]
	field.crop = StringName(str(data["crop"]))
	field.is_own = data["own"]
	field.columns = int(data["columns"])
	field.rows = int(data["rows"])
	field.settings = farm_settings
	field._detail_distance = farm_settings.detail_distance if field.crop == &"maize" else farm_settings.low_detail_distance
	field._runs = data["runs"]
	field.position = Vector3(float(data["x"]), 0.0, float(data["z"]))
	field.rotation.y = float(data["yaw"])
	field.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if field.is_own:
		field._fill_growth()
	return field


func get_size() -> Vector2:
	return Vector2(columns, rows) * CELL


## Distance on the ground from a position to the rectangle around the field.
func get_distance(at: Vector3) -> float:
	var local := transform.affine_inverse() * Vector3(at.x, 0.0, at.z)
	return _distance_to(Rect2(Vector2.ZERO, get_size()), Vector2(local.x, local.z))


func get_cell(at: Vector3) -> Vector2i:
	var local := transform.affine_inverse() * at
	return Vector2i(floori(local.x / CELL), floori(local.z / CELL))


func get_cell_center(cell: Vector2i) -> Vector3:
	return transform * Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)


func get_growth(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= columns or cell.y >= rows or _growth.is_empty():
		return CUT
	return _growth[cell.y * columns + cell.x]


func is_ripe(at: Vector3) -> bool:
	return get_growth(get_cell(at)) == RIPE


func count_ripe() -> int:
	return _growth.count(RIPE)


## Cuts the cell at a position. Returns the area in m2 that was cut.
func cut(at: Vector3) -> float:
	var cell := get_cell(at)
	if not is_own or get_growth(cell) != RIPE:
		return 0.0
	var index := cell.y * columns + cell.x
	_set_growth(index, CUT)
	_cut_cells.append(index)
	_cut_times.append(_clock)
	return CELL * CELL


## Lets cut cells grow. Call this for every own field, also when it is out of sight.
func grow(delta: float) -> void:
	_clock += delta
	if _cut_cells.is_empty():
		return
	for stage in STAGES.size():
		var due := _clock - STAGES[stage].x * settings.regrow_seconds
		while _passed[stage] < _cut_cells.size() and _cut_times[_passed[stage]] <= due:
			_set_growth(_cut_cells[_passed[stage]], roundi(STAGES[stage].y * RIPE))
			_passed[stage] += 1
	var done := _passed[STAGES.size() - 1]
	if done == _cut_cells.size() or done > 2000:
		_cut_cells = _cut_cells.slice(done)
		_cut_times = _cut_times.slice(done)
		for stage in STAGES.size():
			_passed[stage] -= done


## Shows what is visible from a position. Creates at most one group of plants per call,
## and returns whether it did, so several fields can share the work.
func update_view(eye: Vector3, may_build: bool) -> bool:
	if _is_changed and _texture != null:
		_image.set_data(columns, rows, false, Image.FORMAT_R8, _growth)
		_texture.update(_image)
		_is_changed = false
	var local := transform.affine_inverse() * eye
	var at := Vector2(local.x, local.z)
	var distance := _distance_to(Rect2(Vector2.ZERO, get_size()), at)
	if distance > settings.view_distance + 60.0:
		_clear_view()
		return false
	if distance > settings.view_distance:
		return false
	if _block == null:
		if not may_build:
			return false
		_build_block()
		return true
	return _update_patches(at, may_build)


func _update_patches(at: Vector2, may_build: bool) -> bool:
	for key: Vector2i in _patches.keys():
		var distance := _distance_to(_get_patch_rect(key), at)
		var patch := _patches[key]
		if distance > settings.plant_distance + 40.0:
			patch.queue_free()
			_patches.erase(key)
		elif patch.get_child_count() > 0:
			for i in range(1, patch.get_child_count()):
				(patch.get_child(i) as Node3D).visible = distance < _detail_distance
	if not may_build:
		return false
	var reach := settings.plant_distance + 8.0
	var side := PATCH * CELL
	var low := Vector2i(((at - Vector2.ONE * reach) / side).floor()).max(Vector2i.ZERO)
	var high := Vector2i(((at + Vector2.ONE * reach) / side).floor()).min(
			Vector2i(ceili(float(columns) / PATCH) - 1, ceili(float(rows) / PATCH) - 1))
	var nearest := Vector2i(-1, -1)
	var nearest_distance := reach
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var key := Vector2i(x, y)
			if _patches.has(key):
				continue
			var distance := _distance_to(_get_patch_rect(key), at)
			if distance < nearest_distance:
				nearest = key
				nearest_distance = distance
	if nearest.x < 0:
		return false
	_build_patch(nearest)
	return true


func get_patch_count() -> int:
	return _patches.size()


func _get_patch_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * PATCH * CELL, Vector2.ONE * PATCH * CELL)


func _build_patch(key: Vector2i) -> void:
	var patch := Node3D.new()
	_patches[key] = patch
	add_child(patch)
	var buffer: PackedFloat32Array = []
	var count := 0
	for row in range(key.y * PATCH, mini((key.y + 1) * PATCH, rows)):
		var runs: Array = _runs[row]
		for i in range(0, runs.size(), 2):
			var first := maxi(int(runs[i]), key.x * PATCH)
			var last := mini(int(runs[i]) + int(runs[i + 1]), (key.x + 1) * PATCH)
			for column in range(first, last):
				# Quarter turns would break the rows of maize, so turn half or mirror the height a little.
				var pick := HASHES[(column * 5 + row * 7) % HASHES.size()]
				var turn := 1.0 if pick % 2 == 0 else -1.0
				var tall := 0.94 + pick * 0.04
				buffer.append_array([
					turn, 0.0, 0.0, (column + 0.5) * CELL,
					0.0, tall, 0.0, 0.0,
					0.0, 0.0, turn, (row + 0.5) * CELL,
				])
				count += 1
	if count == 0:
		return
	var cast_off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.add_child(_make_plants("far", _far_material, buffer, count, cast_off))
	patch.add_child(_make_plants("near", _near_material, buffer, count, cast_off))
	if _shadow_material != null:
		# The simple plants cast the shadows of the detailed ones.
		patch.add_child(_make_plants("far", _shadow_material, buffer, count,
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	for i in range(1, patch.get_child_count()):
		(patch.get_child(i) as Node3D).hide()


func _make_plants(kind: String, material: Material, buffer: PackedFloat32Array, count: int,
		shadows: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var plants := MultiMesh.new()
	plants.transform_format = MultiMesh.TRANSFORM_3D
	plants.mesh = load("res://farm/meshes/%s_%s.res" % [crop, kind])
	plants.instance_count = count
	plants.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.multimesh = plants
	node.material_override = material
	node.cast_shadow = shadows
	return node


## One quad on top of every run of cells, and its four sides.
func _build_block() -> void:
	_fill_growth()
	_image = Image.create_from_data(columns, rows, false, Image.FORMAT_R8, _growth)
	_texture = ImageTexture.create_from_image(_image)
	_near_material = _make_material("", 0.0, _detail_distance)
	_far_material = _make_material("", _detail_distance, settings.plant_distance)
	if crop == &"maize":
		_shadow_material = _make_material("", 0.0, _detail_distance)
		_shadow_material.set_shader_parameter("has_sheet", false)
	_block_material = _make_material("_block", settings.plant_distance - 6.0, 0.0)

	var top := BLOCK_HEIGHTS[crop]
	var points: PackedVector3Array = []
	for row in rows:
		var runs: Array = _runs[row]
		var z0 := row * CELL
		var z1 := z0 + CELL
		for i in range(0, runs.size(), 2):
			var x0 := float(runs[i]) * CELL
			var x1 := x0 + float(runs[i + 1]) * CELL
			# Top, north, south, west and east. Corners go around, seen from outside.
			points.append_array([
				Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x1, top, z1), Vector3(x0, top, z1),
				Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(x0, top, z0), Vector3(x1, top, z0),
				Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, top, z1), Vector3(x0, top, z1),
				Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, top, z1), Vector3(x0, top, z0),
				Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, top, z0), Vector3(x1, top, z1),
			])
	var normals: PackedVector3Array = []
	var indices: PackedInt32Array = []
	for first in range(0, points.size(), 4):
		var normal := SIDES[int(first * 0.25) % SIDES.size()]
		normals.append_array([normal, normal, normal, normal])
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _block_material)
	_block = MeshInstance3D.new()
	_block.mesh = mesh
	_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_block)


func _make_material(suffix: String, begin: float, end: float) -> ShaderMaterial:
	var material: ShaderMaterial = load("res://farm/materials/%s%s.tres" % [crop, suffix]).duplicate()
	var size := get_size()
	material.set_shader_parameter("draw_begin", begin)
	material.set_shader_parameter("draw_end", end)
	material.set_shader_parameter("growth", _texture)
	material.set_shader_parameter("grid", Vector4(position.x, position.z, size.x, size.y))
	material.set_shader_parameter("grid_axis", Vector2(cos(rotation.y), sin(rotation.y)))
	return material


func _clear_view() -> void:
	if _block == null:
		return
	for key in _patches:
		_patches[key].queue_free()
	_patches.clear()
	_block.queue_free()
	_block = null
	_texture = null
	_image = null
	if not is_own:
		_growth = PackedByteArray()


func _fill_growth() -> void:
	if not _growth.is_empty():
		return
	var ripe: PackedByteArray = []
	ripe.resize(columns)
	ripe.fill(RIPE)
	var empty: PackedByteArray = []
	empty.resize(columns)
	for row in rows:
		var runs: Array = _runs[row]
		var done := 0
		for i in range(0, runs.size(), 2):
			var first := int(runs[i])
			_growth.append_array(empty.slice(0, first - done))
			_growth.append_array(ripe.slice(0, int(runs[i + 1])))
			done = first + int(runs[i + 1])
		_growth.append_array(empty.slice(0, columns - done))


func _set_growth(index: int, value: int) -> void:
	_growth[index] = value
	_is_changed = true


static func _distance_to(rect: Rect2, at: Vector2) -> float:
	return at.distance_to(at.clamp(rect.position, rect.end))
