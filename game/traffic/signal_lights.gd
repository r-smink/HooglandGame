class_name SignalLights
extends Node3D
## Draws all traffic lights of the map in three MultiMeshes: the poles, the lamps and the glow of the lamp that is on.
## Also takes away the traffic lights of the baked world that stand at the same poles, those never change.

const LAMP_SHADER: Shader = preload("res://traffic/signal_lamp.gdshader")
const GLOW_SHADER: Shader = preload("res://traffic/signal_glow.gdshader")
const POLE_HEIGHT: float = 3.95
const LAMP_RADIUS: float = 0.15
## Height of the red, yellow and green lamp, and how far they are in front of the pole.
const LAMP_HEIGHTS: Array[float] = [3.55, 3.17, 2.79]
const LAMP_FRONT: float = 0.38
const GLOW_SIZE: float = 1.3
const COLORS: Array[Color] = [Color(0.1, 1.0, 0.42), Color(1.0, 0.6, 0.04), Color(1.0, 0.07, 0.04)]
## Share of the color that a lamp shows when it is off.
const OFF: float = 0.05
const STEEL := Color(0.42, 0.45, 0.47)
const DARK := Color(0.03, 0.03, 0.035)
const WHITE := Color(0.85, 0.85, 0.82)
const PROP_NAME: String = "TrafficLight"
const PROP_REACH: float = 0.4

var signals: Array[TrafficSignal] = []

var _poles := MultiMesh.new()
var _lamps := MultiMesh.new()
var _glows := MultiMesh.new()
## Number of the first head per signal.
var _first: PackedInt32Array = []
## The light that each head shows now, -1 before the first update.
var _shown: PackedInt32Array = []
var _heads: Array[Transform3D] = []


func setup(new_signals: Array[TrafficSignal]) -> void:
	signals = new_signals
	_heads.clear()
	_first.clear()
	for item in signals:
		_first.append(_heads.size())
		for pole in item.poles:
			_heads.append(Transform3D(Basis(Vector3.UP, pole.y), Vector3(pole.x, 0.0, pole.z)))
	_shown.resize(_heads.size())
	_shown.fill(-1)
	_fill(_poles, _create_pole_mesh(), _heads.size(), false, "Poles")
	_fill(_lamps, _create_lamp_mesh(), _heads.size() * 3, true, "Lamps")
	_fill(_glows, _create_glow_mesh(), _heads.size(), true, "Glows")
	for head in _heads.size():
		_poles.set_instance_transform(head, _heads[head])
		for lamp in 3:
			_lamps.set_instance_transform(head * 3 + lamp, _get_lamp_place(head, lamp, 0.0))


func _fill(multimesh: MultiMesh, mesh: Mesh, count: int, has_colors: bool, title: String) -> void:
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = has_colors
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Place of a lamp of a head: 0 red, 1 yellow, 2 green.
func _get_lamp_place(head: int, lamp: int, forward: float) -> Transform3D:
	return _heads[head].translated_local(Vector3(0.0, LAMP_HEIGHTS[lamp], -LAMP_FRONT - forward))


func get_head_count() -> int:
	return _heads.size()


## The light that a head shows, as drawn.
func get_shown(signal_index: int, head: int) -> TrafficSignal.Light:
	return _shown[_first[signal_index] + head] as TrafficSignal.Light


## Switches the lamps that changed.
func update(time: float) -> void:
	for index in signals.size():
		var item := signals[index]
		for i in item.phases.size():
			var head := _first[index] + i
			var light := item.get_light(item.phases[i], time)
			if _shown[head] == light:
				continue
			_shown[head] = light
			# Lamps from top to bottom are red, yellow, green.
			var lit := 2 - int(light)
			for lamp in 3:
				var color := COLORS[2 - lamp]
				_lamps.set_instance_color(head * 3 + lamp, Color(color, 1.0) if lamp == lit else Color(color * OFF, 0.0))
			_glows.set_instance_transform(head, _get_lamp_place(head, lit, 0.03))
			_glows.set_instance_color(head, COLORS[light])


# --- The traffic lights of the baked world ---------------------------------------------------

## Hides the props of loaded chunks that stand at a pole of these lights. Returns how many were hidden.
func hide_props(chunks: Node) -> int:
	var hidden := 0
	for chunk in chunks.get_children():
		if chunk.has_meta(&"lights_done") or not chunk is Node3D:
			continue
		chunk.set_meta(&"lights_done", true)
		for child in chunk.get_children():
			var cluster := child as PropCluster
			if cluster != null and cluster.multimesh != null and String(cluster.name).begins_with(PROP_NAME):
				hidden += _hide_cluster(cluster, (chunk as Node3D).global_transform)
	return hidden


func _hide_cluster(cluster: PropCluster, chunk: Transform3D) -> int:
	var hidden := 0
	for copy in cluster.get_copy_count():
		var local := Vector3(cluster.transforms[copy * 12 + 3], 0.0, cluster.transforms[copy * 12 + 11])
		var at := chunk * cluster.transform * local
		for head in _heads:
			if absf(head.origin.x - at.x) < PROP_REACH and absf(head.origin.z - at.z) < PROP_REACH:
				# Far under the ground and too small to see.
				cluster.multimesh.set_instance_transform(copy, Transform3D(Basis.from_scale(Vector3.ONE * 0.001),
						Vector3(0.0, -100.0, 0.0)))
				hidden += 1
				break
	return hidden


# --- Meshes ----------------------------------------------------------------------------------

func _create_pole_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(tool, Vector3(0.0, POLE_HEIGHT * 0.5, 0.0), Vector3(0.11, POLE_HEIGHT, 0.11), STEEL)
	var middle := LAMP_HEIGHTS[1]
	_add_box(tool, Vector3(0.0, middle, -0.12), Vector3(0.66, 1.4, 0.03), WHITE)
	_add_box(tool, Vector3(0.0, middle, -0.14), Vector3(0.6, 1.34, 0.03), DARK)
	_add_box(tool, Vector3(0.0, middle, -0.26), Vector3(0.38, 1.18, 0.22), DARK)
	# A hood over each lamp.
	for height in LAMP_HEIGHTS:
		_add_box(tool, Vector3(0.0, height + LAMP_RADIUS + 0.025, -0.46), Vector3(0.36, 0.02, 0.2), DARK)
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.75
	tool.set_material(material)
	return tool.commit()


static func _add_box(tool: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	tool.set_color(color)
	for index in indices:
		tool.add_vertex(vertices[index] + center)


func _create_lamp_mesh() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := 14
	for part in parts:
		var from := TAU * part / parts
		var to := TAU * (part + 1) / parts
		tool.add_vertex(Vector3.ZERO)
		tool.add_vertex(Vector3(cos(from), sin(from), 0.0) * LAMP_RADIUS)
		tool.add_vertex(Vector3(cos(to), sin(to), 0.0) * LAMP_RADIUS)
	var material := ShaderMaterial.new()
	material.shader = LAMP_SHADER
	tool.set_material(material)
	return tool.commit()


func _create_glow_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * GLOW_SIZE
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	quad.material = material
	return quad
