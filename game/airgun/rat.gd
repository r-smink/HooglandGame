class_name Rat
extends AirgunTarget
## Runs between heaps of straw, stops to sniff and flees. Moves without physics, so it is never stuck.

enum State { HIDDEN, RUN, SNIFF, HIT }

const SIZE: float = 1.3
const TURN_SPEED: float = 10.0
const STEPS_PER_METER: float = 22.0
const LEG_PIVOTS: Array[Vector3] = [Vector3(0.034, 0.043, -0.05), Vector3(-0.034, 0.043, -0.05),
	Vector3(0.042, 0.043, 0.07), Vector3(-0.042, 0.043, 0.07)]
const FLIP_SECONDS: float = 0.55
const FLIP_SPEED: float = 2.6
const GRAVITY: float = 9.0
## A rat does not wait forever for the player to leave.
const MAX_WAIT_SECONDS: float = 5.0
const MAX_RUN_SECONDS: float = 15.0

static var _meshes: Dictionary[String, Mesh] = {}

## Places to hide, on the ground.
var hides: Array[Vector3] = []
var player: Player = null

var _state: State = State.HIDDEN
var _hide: int = 0
var _route: Array[Vector3] = []
var _is_fleeing: bool = false
var _seconds: float = 0.0
var _waited: float = 0.0
var _running: float = 0.0
var _phase: float = 0.0
var _time: float = 0.0
var _rise: float = 0.0
var _height: float = 0.0
var _model: Node3D = Node3D.new()
var _head: MeshInstance3D = null
var _tail: MeshInstance3D = null
var _legs: Array[MeshInstance3D] = []


static func _get_mesh(mesh_name: String) -> Mesh:
	if not _meshes.has(mesh_name):
		_meshes[mesh_name] = load("res://airgun/meshes/%s.res" % mesh_name)
	return _meshes[mesh_name]


## Call this before the rat enters the tree.
func setup(places: Array[Vector3], first: int, seconds: float) -> void:
	hides = places
	_hide = first
	_seconds = seconds
	position = places[first]


func _ready() -> void:
	_time = randf() * 10.0
	_model.scale = Vector3.ONE * SIZE
	add_child(_model)
	_add_part("rat_body", Vector3.ZERO)
	_head = _add_part("rat_head", AirgunBuilder.HEAD_PIVOT)
	_tail = _add_part("rat_tail", AirgunBuilder.TAIL_PIVOT)
	for pivot in LEG_PIVOTS:
		_legs.append(_add_part("rat_leg", pivot))
	_model.hide()


func _add_part(mesh_name: String, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _get_mesh(mesh_name)
	part.position = at
	_model.add_child(part)
	return part


func get_kind() -> String:
	return "rat"


func get_center() -> Vector3:
	return global_position + Vector3.UP * 0.1


func get_radius() -> float:
	return settings.rat_radius


func get_state() -> State:
	return _state


func is_up() -> bool:
	return _state == State.RUN or _state == State.SNIFF


## Turns over in a puff of dust and is gone.
func hit(_direction: Vector3) -> void:
	_state = State.HIT
	_seconds = FLIP_SECONDS
	_rise = FLIP_SPEED
	_height = 0.0
	add_puff(get_parent(), get_center(), 1.0, 14)


## Runs to a hiding place away from the danger.
func scare(from: Vector3) -> void:
	if not is_up() or _is_fleeing:
		return
	var best := _hide
	var best_score := -INF
	for index in hides.size():
		var score := hides[index].distance_to(from) - hides[index].distance_to(global_position) * 0.5
		if not _is_free(global_position, hides[index]):
			score -= 100.0
		if score > best_score:
			best = index
			best_score = score
	_hide = best
	_route = [hides[best]]
	_is_fleeing = true
	_state = State.RUN
	_running = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	_seconds -= delta
	match _state:
		State.HIDDEN:
			_wait(delta)
		State.RUN:
			_run(delta)
		State.SNIFF:
			if _seconds <= 0.0:
				_state = State.RUN
		State.HIT:
			_flip(delta)
			return
	if is_up():
		if _is_player_within(settings.rat_fear_distance):
			scare(player.global_position)
		_pose(delta)


func _is_player_within(distance: float) -> bool:
	return is_instance_valid(player) and global_position.distance_to(player.global_position) < distance


func _wait(delta: float) -> void:
	if _seconds > 0.0:
		return
	_waited += delta
	if not _is_player_within(settings.rat_fear_distance + 0.5) or _waited > MAX_WAIT_SECONDS:
		_leave()


## Goes to another hiding place, with one or two stops on the way.
func _leave() -> void:
	var choices: Array[int] = []
	for index in hides.size():
		if index != _hide and _is_free(hides[_hide], hides[index]):
			choices.append(index)
	if choices.is_empty():
		choices.assign(range(hides.size()))
	var from := hides[_hide]
	_hide = choices.pick_random()
	var to := hides[_hide]
	_route.clear()
	var stops := randi_range(1, 2)
	for i in stops:
		_route.append(from.lerp(to, (i + randf_range(0.35, 0.75)) / stops))
	_route.append(to)
	_is_fleeing = false
	_state = State.RUN
	_running = 0.0
	_waited = 0.0
	rotation.y = _yaw_to(to)
	_model.show()
	reset_physics_interpolation()


func _run(delta: float) -> void:
	_running += delta
	var speed := settings.rat_flee_speed if _is_fleeing else settings.rat_run_speed
	var goal := Vector3(_route[0].x, global_position.y, _route[0].z)
	var next := global_position.move_toward(goal, speed * delta)
	var is_there := next.is_equal_approx(goal)
	rotation.y = lerp_angle(rotation.y, _yaw_to(goal), 1.0 - exp(-TURN_SPEED * delta))
	_phase += speed * delta * STEPS_PER_METER
	global_position = Vector3(next.x, _find_ground(next), next.z)
	if not is_there and _running < MAX_RUN_SECONDS:
		return
	_route.pop_front()
	if _route.is_empty() or _running >= MAX_RUN_SECONDS:
		_state = State.HIDDEN
		_waited = 0.0
		_seconds = randf_range(settings.rat_hide_seconds.x, settings.rat_hide_seconds.y) + (1.0 if _is_fleeing else 0.0)
		global_position = hides[_hide]
		_model.hide()
	else:
		_state = State.SNIFF
		_seconds = randf_range(settings.rat_sniff_seconds.x, settings.rat_sniff_seconds.y)


func _yaw_to(at: Vector3) -> float:
	var offset := at - global_position
	return atan2(-offset.x, -offset.z) if Vector2(offset.x, offset.z).length() > 0.02 else rotation.y


func _find_ground(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN, PhysicsLayers.WORLD)
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return (found["position"] as Vector3).y if not found.is_empty() else at.y


func _is_free(from: Vector3, to: Vector3) -> bool:
	var lift := Vector3.UP * 0.15
	var query := PhysicsRayQueryParameters3D.create(from + lift, to + lift, PhysicsLayers.WORLD | PhysicsLayers.PROPS)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _pose(delta: float) -> void:
	var blend := 1.0 - exp(-9.0 * delta)
	var is_sniffing := _state == State.SNIFF
	# Sits up on the hind legs to sniff.
	_model.rotation.x = lerpf(_model.rotation.x, 0.6 if is_sniffing else 0.0, blend)
	_model.position.y = _model.rotation.x * 0.06 + (0.0 if is_sniffing else absf(sin(_phase * 0.5)) * 0.012)
	_model.rotation.z = 0.0 if is_sniffing else sin(_phase * 0.5) * 0.06
	_head.rotation.x = lerpf(_head.rotation.x, -0.35 + sin(_time * 21.0) * 0.09 if is_sniffing else 0.0, blend)
	_head.rotation.y = sin(_time * 2.3) * 0.45 if is_sniffing else lerpf(_head.rotation.y, 0.0, blend)
	_tail.rotation.y = sin(_time * (3.0 if is_sniffing else 11.0)) * 0.3
	for i in _legs.size():
		var swing := sin(_phase + (0.0 if i == 0 or i == 3 else PI)) * 0.8
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, 0.4 if is_sniffing else swing, 0.5)


func _flip(delta: float) -> void:
	_rise -= GRAVITY * delta
	_height = maxf(_height + _rise * delta, 0.0)
	_model.position.y = _height + 0.1
	_model.rotation.x += TAU / FLIP_SECONDS * delta
	if _seconds <= 0.0:
		add_puff(get_parent(), get_center(), 0.8, 10)
		queue_free()
