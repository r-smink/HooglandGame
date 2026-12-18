class_name Digging
extends Node3D
## Digging for worms: with the spade on grass, a meadow or a garden the player can press E and dig up bait.

const SETTINGS: DiggingSettings = preload("res://digging/data/digging.tres")
const SPADE: StringName = &"spade"
const WORMS: StringName = &"worms"
const PROMPT: String = "PROMPT_DIG_WORMS"
const GARDEN_LINES: int = 4
const CHECK_INTERVAL: float = 0.2
## Interiors are built high above the map.
const INDOOR_HEIGHT: float = 100.0
## The world is flat: higher than this is a roof or a bridge.
const GROUND_TOLERANCE: float = 0.5
const WOOD := Color("9a6b3c")
const STEEL := Color("9aa1a8")
const EARTH := Color("4a3424")

@export var player: Player

## What the chunks are made of, by the instance id of the chunk. Null while a thread is still sorting.
var _grounds: Dictionary[int, GroundKind] = {}
var _tasks: Dictionary[int, int] = {}
var _built: Dictionary[int, GroundKind] = {}
var _mutex: Mutex = Mutex.new()
var _since_check: float = INF
var _kind: String = ""
var _is_shown: bool = false
var _is_sending: bool = false
var _other_prompt: String = ""
## Seconds of the running dig, negative when nobody digs.
var _dig_time: float = -1.0
var _dig_at: Vector3 = Vector3.ZERO
var _dig_kind: String = ""
var _is_wet: bool = false
## Where was dug, and at which second: [Vector3, float].
var _holes: Array[Array] = []
var _clock: float = 0.0
var _spade: Node3D = null
var _heap: MeshInstance3D = null
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	_spade = _make_spade()
	_spade.hide()
	add_child(_spade)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)


func _exit_tree() -> void:
	for task: int in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


func is_digging() -> bool:
	return _dig_time >= 0.0


## Whether pressing E digs right now.
func can_dig() -> bool:
	return _is_shown and not is_digging()


## The kind of ground at a position, empty when it is not ground of the open world or not known yet.
func get_kind_at(at: Vector3) -> String:
	var ground := _find_ground(at)
	return ground[0].get_kind(ground[1]) if not ground.is_empty() else ""


## Starts a dig where the player stands. Returns false when there is nothing to dig in.
func start_dig() -> bool:
	if is_digging() or not _may_dig():
		return false
	var at := player.global_position
	var kind := get_kind_at(at)
	if kind not in SETTINGS.ground_kinds:
		return false
	if _is_empty_spot(at):
		EventBus.message_requested.emit(tr("DIG_EMPTY"))
		return false
	var ground := _find_ground(at)
	_is_wet = ground[0].is_near(ground[1], GroundKind.WATER, SETTINGS.wet_distance)
	_dig_time = 0.0
	_dig_at = at
	_dig_kind = kind
	_show_prompt(false)
	_heap = _make_heap()
	add_child(_heap)
	var visual := player.get_node("%Visual") as Node3D
	_heap.global_position = at + visual.global_basis * Vector3(0.38, 0.0, -0.8)
	_heap.scale = Vector3.ONE * 0.05
	_spade.show()
	_spade.reset_physics_interpolation()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and can_dig() and start_dig():
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta
	_collect_grounds()
	if is_digging():
		_dig(delta)
		return
	_since_check += delta
	if _since_check >= CHECK_INTERVAL:
		_since_check = 0.0
		_kind = get_kind_at(player.global_position) if _may_dig() else ""
	_show_prompt(_kind in SETTINGS.ground_kinds and _other_prompt.is_empty() and _may_dig())


func _may_dig() -> bool:
	if player == null or GameState.count_item(SPADE) < 1.0 or player.is_driving() or not player.can_act():
		return false
	if not player.is_on_floor() or player.global_position.y > INDOOR_HEIGHT:
		return false
	var missions := get_tree().get_first_node_in_group(Missions.GROUP) as Missions
	return missions == null or not missions.is_talking()


# The prompt of the HUD is shared with the zones of the player: those go first.

func _on_prompt_changed(prompt_key: String) -> void:
	if _is_sending:
		return
	_other_prompt = prompt_key
	_is_shown = false


func _show_prompt(shown: bool) -> void:
	if shown == _is_shown:
		return
	_is_shown = shown
	if shown or _other_prompt.is_empty():
		_is_sending = true
		EventBus.interaction_prompt_changed.emit(PROMPT if shown else "")
		_is_sending = false


# Digging

func _dig(delta: float) -> void:
	var offset := player.global_position - _dig_at
	if player.is_driving() or not player.can_act() or Vector2(offset.x, offset.z).length() > SETTINGS.leave_distance:
		_stop_dig()
		_heap.queue_free()
		return
	var pace := player.get_work_pace()
	_dig_time += delta * pace
	EventBus.effort_spent.emit(SETTINGS.effort * delta * pace / SETTINGS.dig_seconds)
	var share := clampf(_dig_time / SETTINGS.dig_seconds, 0.0, 1.0)
	_pose_spade(share)
	_heap.scale = Vector3.ONE * lerpf(0.05, 1.0, share)
	if _dig_time >= SETTINGS.dig_seconds:
		_finish_dig()


## Three plunges: the blade goes into the ground and levers the earth out.
func _pose_spade(share: float) -> void:
	var visual := player.get_node("%Visual") as Node3D
	var beat := fposmod(share * 3.0, 1.0)
	var plunge := sin(minf(beat / 0.45, 1.0) * PI * 0.5)
	var lever := smoothstep(0.45, 1.0, beat)
	# Both arms stay stretched to the grip.
	for child in visual.get_children():
		if child.has_method("push"):
			child.call("push", 0.3)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(lerpf(16.0, -30.0, lever)))
	var at := Vector3(0.0, lerpf(0.22, -0.14, plunge) + lever * 0.12, -0.62)
	_spade.global_transform = visual.global_transform * Transform3D(tilt, at)


func _finish_dig() -> void:
	_stop_dig()
	_holes.append([_dig_at, _clock])
	var worms := get_worm_count(_is_wet, _random)
	GameState.add_item(WORMS, worms)
	EventBus.game_event.emit(&"worms_dug", {"count": worms, "wet": _is_wet, "ground": _dig_kind})
	EventBus.message_requested.emit(tr("DIG_FOUND_ONE") if worms == 1 else tr("DIG_FOUND") % worms)
	_fade_heap(_heap)
	if _dig_kind == SETTINGS.garden_kind and _has_witness(_dig_at):
		EventBus.message_requested.emit(tr("DIG_GARDEN_%d" % _random.randi_range(1, GARDEN_LINES)))


static func get_worm_count(is_wet: bool, random: RandomNumberGenerator) -> int:
	return random.randi_range(SETTINGS.min_worms, SETTINGS.max_worms) + (SETTINGS.wet_bonus if is_wet else 0)


func _stop_dig() -> void:
	_dig_time = -1.0
	_spade.hide()
	_since_check = INF


func _fade_heap(heap: MeshInstance3D) -> void:
	var tween := create_tween()
	tween.tween_interval(SETTINGS.heap_seconds)
	tween.tween_property(heap, "scale", Vector3(1.0, 0.02, 1.0), SETTINGS.heap_fade_seconds)
	tween.tween_callback(heap.queue_free)


func _is_empty_spot(at: Vector3) -> bool:
	_holes = _holes.filter(func(hole: Array) -> bool: return _clock - float(hole[1]) < SETTINGS.empty_seconds)
	return _holes.any(func(hole: Array) -> bool: return (hole[0] as Vector3).distance_to(at) < SETTINGS.empty_radius)


func _has_witness(at: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group(Residents.WITNESS_GROUP):
		if node.has_method("has_witness") and node.call("has_witness", at, SETTINGS.witness_distance):
			return true
	return false


# What the ground is made of

## Returns [GroundKind, spot inside the chunk], or nothing when there is no known ground below the position.
func _find_ground(at: Vector3) -> Array:
	if not is_inside_tree():
		return []
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or absf((hit["position"] as Vector3).y) > GROUND_TOLERANCE:
		return []
	var chunk := (hit["collider"] as Node).get_parent() as Node3D
	if chunk == null or not chunk.has_node(GroundKind.GROUND_NODE):
		return []
	var id := chunk.get_instance_id()
	if not _grounds.has(id):
		_start_sorting(chunk)
	if _grounds[id] == null:
		return []
	var spot := (hit["position"] as Vector3) - chunk.global_position
	return [_grounds[id], Vector2(spot.x, spot.z)]


func _start_sorting(chunk: Node3D) -> void:
	for id: int in _grounds.keys():
		if not is_instance_id_valid(id) and not _tasks.has(id):
			_grounds.erase(id)
	var wanted := SETTINGS.ground_kinds.duplicate()
	wanted.append(GroundKind.WATER)
	var surfaces := GroundKind.read_surfaces(chunk, wanted)
	var id := chunk.get_instance_id()
	_grounds[id] = null
	_tasks[id] = WorkerThreadPool.add_task(_sort.bind(id, surfaces))


func _sort(id: int, surfaces: Array[Dictionary]) -> void:
	var ground := GroundKind.build(surfaces)
	_mutex.lock()
	_built[id] = ground
	_mutex.unlock()


func _collect_grounds() -> void:
	for id: int in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[id]):
			WorkerThreadPool.wait_for_task_completion(_tasks[id])
			_tasks.erase(id)
			_mutex.lock()
			_grounds[id] = _built[id]
			_built.erase(id)
			_mutex.unlock()
			_since_check = INF


# Models

func _make_spade() -> Node3D:
	var spade := Node3D.new()
	var handle := CylinderMesh.new()
	handle.top_radius = 0.018
	handle.bottom_radius = 0.018
	handle.height = 0.95
	handle.radial_segments = 8
	_add_part(spade, handle, WOOD, Vector3(0, 0.72, 0))
	var grip := BoxMesh.new()
	grip.size = Vector3(0.13, 0.03, 0.03)
	_add_part(spade, grip, WOOD, Vector3(0, 1.2, 0))
	var blade := BoxMesh.new()
	blade.size = Vector3(0.18, 0.28, 0.012)
	_add_part(spade, blade, STEEL, Vector3(0, 0.12, 0))
	return spade


func _add_part(parent: Node3D, mesh: PrimitiveMesh, color: Color, at: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)


func _make_heap() -> MeshInstance3D:
	var mound := SphereMesh.new()
	mound.radius = 0.28
	mound.height = 0.3
	mound.is_hemisphere = true
	mound.radial_segments = 10
	mound.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = EARTH
	material.roughness = 1.0
	mound.material = material
	var heap := MeshInstance3D.new()
	heap.mesh = mound
	heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return heap
