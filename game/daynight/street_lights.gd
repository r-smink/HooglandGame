class_name StreetLights
extends Node3D
## Light of the street lamps at night. Every lamp gets a cheap pool of glow on the ground,
## and only the lamps nearest to the camera get a real light, from a small fixed set.

const SELECT_INTERVAL: float = 0.25
## Place of the lamp head in the lamp prop, see tools/godot_scripts/build_props.gd.
const HEAD := Vector3(0.0, 5.6, -1.2)
const POOL_HEIGHT: float = 0.07
const POOL_SHADER: Shader = preload("res://daynight/lamp_pool.gdshader")

## 0.0 is off, 1.0 is fully on.
var power: float = 0.0

var _streamer: WorldStreamer = null
var _heads: Dictionary[Vector2i, PackedVector3Array] = {}
var _pools: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _lights: Array[OmniLight3D] = []
## Lamp head per light, infinite for a light that is free.
var _lamps: Array[Vector3] = []
var _reach: float = 0.0
var _since_select: float = INF
var _pool_material: ShaderMaterial = null
var _pool_mesh: QuadMesh = null


func _ready() -> void:
	var s := DayNight.SETTINGS
	_pool_material = ShaderMaterial.new()
	_pool_material.shader = POOL_SHADER
	_pool_material.set_shader_parameter(&"color", s.lamp_color)
	_pool_mesh = QuadMesh.new()
	_pool_mesh.orientation = PlaneMesh.FACE_Y
	_pool_mesh.size = Vector2.ONE * s.lamp_pool_size
	_pool_mesh.material = _pool_material
	for i in s.lamp_light_count:
		var light := OmniLight3D.new()
		light.light_color = s.lamp_color
		light.light_energy = 0.0
		light.light_specular = 0.3
		light.omni_range = s.lamp_light_range
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		_lights.append(light)
		_lamps.append(Vector3.INF)
	hide()


func follow(streamer: WorldStreamer) -> void:
	_streamer = streamer
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)


func get_lamp_count() -> int:
	var count := 0
	for chunk in _heads:
		count += _heads[chunk].size()
	return count


## Lamps that have a real light at the moment.
func get_lit_lamps() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for lamp in _lamps:
		if lamp.is_finite():
			result.append(lamp)
	return result


## Registers the lamps of a chunk. `clusters` are the children of the chunk node.
func add_chunk(chunk: Vector2i, origin: Vector3, clusters: Array[Node]) -> void:
	var heads := PackedVector3Array()
	var feet := PackedVector3Array()
	for node in clusters:
		var cluster := node as PropCluster
		if cluster == null or cluster.prop_mesh == null or cluster.prop_mesh.resource_path != DayNight.LAMP_MESH:
			continue
		var values := cluster.transforms
		for i in cluster.get_copy_count():
			var at := i * 12
			var lamp := Transform3D(
					Vector3(values[at], values[at + 4], values[at + 8]),
					Vector3(values[at + 1], values[at + 5], values[at + 9]),
					Vector3(values[at + 2], values[at + 6], values[at + 10]),
					Vector3(values[at + 3], values[at + 7], values[at + 11]))
			lamp = cluster.transform * lamp
			heads.append(origin + lamp * HEAD)
			feet.append(origin + lamp * Vector3(HEAD.x, POOL_HEIGHT, HEAD.z))
	if heads.is_empty():
		return
	_heads[chunk] = heads
	var pools := MultiMeshInstance3D.new()
	pools.multimesh = MultiMesh.new()
	pools.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pools.multimesh.mesh = _pool_mesh
	pools.multimesh.instance_count = feet.size()
	for i in feet.size():
		pools.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, feet[i]))
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pools)
	_pools[chunk] = pools


func remove_chunk(chunk: Vector2i) -> void:
	_heads.erase(chunk)
	if _pools.has(chunk):
		_pools[chunk].queue_free()
		_pools.erase(chunk)


func _process(delta: float) -> void:
	visible = power > 0.001
	if not visible:
		return
	var s := DayNight.SETTINGS
	_pool_material.set_shader_parameter(&"power", s.lamp_pool_power * power)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	_since_select += delta
	if _since_select >= SELECT_INTERVAL:
		_since_select = 0.0
		_select(eye)
	for i in _lights.size():
		var light := _lights[i]
		var wanted := 0.0
		if _lamps[i].is_finite():
			wanted = s.lamp_light_energy * power * (1.0 - smoothstep(_reach * 0.7, _reach, eye.distance_to(_lamps[i])))
		light.light_energy = move_toward(light.light_energy, wanted, s.lamp_light_energy * delta * 2.5)
		light.visible = light.light_energy > 0.005


## Gives the lights to the nearest lamps. A light keeps its lamp as long as that lamp is near enough,
## and the lamps at the edge are dark, so nothing pops.
func _select(eye: Vector3) -> void:
	var s := DayNight.SETTINGS
	var limit := s.lamp_light_distance * s.lamp_light_distance
	var near: Array[Vector3] = []
	var middle := WorldInfo.get_chunk_at(eye)
	for x in range(middle.x - 1, middle.x + 2):
		for y in range(middle.y - 1, middle.y + 2):
			var heads: PackedVector3Array = _heads.get(Vector2i(x, y), PackedVector3Array())
			for head in heads:
				if eye.distance_squared_to(head) < limit:
					near.append(head)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return eye.distance_squared_to(a) < eye.distance_squared_to(b))
	_reach = s.lamp_light_distance
	if near.size() > _lights.size():
		_reach = eye.distance_to(near[_lights.size()])
		near.resize(_lights.size())
	for i in _lamps.size():
		var kept := near.find(_lamps[i])
		if kept >= 0:
			near.remove_at(kept)
		else:
			_lamps[i] = Vector3.INF
	for i in _lamps.size():
		if near.is_empty():
			break
		if not _lamps[i].is_finite():
			_lamps[i] = near.pop_back()
			_lights[i].position = _lamps[i]
			_lights[i].light_energy = 0.0


func _on_chunk_loaded(chunk: Vector2i) -> void:
	# The streamer adds a chunk as its last child, at the corner of the chunk.
	var node := _streamer.get_child(-1) as Node3D
	if node != null and WorldInfo.get_chunk_at(node.position + Vector3(1.0, 0.0, 1.0)) == chunk:
		add_chunk(chunk, node.position, node.get_children())


func _on_chunk_unloaded(chunk: Vector2i) -> void:
	remove_chunk(chunk)
