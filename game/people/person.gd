class_name Person
extends AnimatableBody3D
## Somebody to talk to. Looks at the player, waves, strolls, comes closer and steps aside for vehicles.
## Vehicles pass through the capsule, so nobody can get hurt.

signal talked(person_id: StringName)

const LABEL_DISTANCE: float = 12.0
const NOTICE_DISTANCE: float = 7.0
const FACE_DISTANCE: float = 4.5
## Beyond this distance the body holds still, unless it walks.
const ANIMATE_DISTANCE: float = 55.0
const TURN_SPEED: float = 4.0
const WALK_SPEED: float = 1.1
const DODGE_SPEED: float = 5.0
const RETURN_SPEED: float = 1.2
## Seconds that a vehicle is seen ahead of time, and the free space next to it in meters.
const DODGE_SECONDS: float = 1.3
const DODGE_MARGIN: float = 0.75
const DODGE_REST: float = 0.8
const GROUND_INTERVAL: float = 0.4
const PROP_FILE: String = "res://props/%s.tscn"

const SHY_STEP: float = 0.7
const SHY_SECONDS: float = 1.6
const SHY_LINES: int = 4
# Coming to the player.
const COME_SPEED: float = 1.5
const COME_STOP: float = 2.0
## Seconds without getting closer before it is good enough.
const COME_PATIENCE: float = 6.0
const PROBE_RADIUS: float = 0.25
const PROBE_HEIGHT: float = 0.65
const PROBE_LENGTH: float = 0.7
const MAX_STEP_HEIGHT: float = 0.45
const TURN_STEP: float = 0.4
## Radius and height of the body per kind. Short adults get their own size.
const SIZES: Dictionary[String, Vector2] = {
	"adult": Vector2(0.30, 1.75), "child": Vector2(0.22, 1.05), "baby": Vector2(0.24, 0.52)}

var person_id: StringName = &""
var player: Player = null
## Height of the eyes of the player, to look at.
var player_eyes: float = 1.6
## Vehicles that this person makes way for.
var vehicles: Array[RaycastVehicle] = []

var _kind: String = "adult"
var _home: Transform3D = Transform3D.IDENTITY
## Second spot of a stroll, or INF.
var _walk_to: Vector3 = Vector3.INF
var _is_walking_back: bool = true
var _wait: float = 3.0
## Where the person stands when no vehicle comes by.
var _place: Vector3 = Vector3.ZERO
var _aside: Vector3 = Vector3.ZERO
var _aside_goal: Vector3 = Vector3.ZERO
var _aside_rest: float = 0.0
## Height of the pavement or floor compared to the home position.
var _ground: float = 0.0
var _since_ground: float = INF
var _has_greeted: bool = false
## Direction to look in when nothing happens.
var _rest_yaw: float = 0.0
var _is_travelling: bool = false
var _heading: float = 0.0
## Points that are still to be walked.
var _route: Array[Vector3] = []
## Comes to the player from this distance, zero when that is done.
var _come_distance: float = 0.0
var _nearest: float = INF
var _patience: float = COME_PATIENCE
var _player_seen_at: Vector3 = Vector3.INF
## Side on which an obstacle is passed, zero without an obstacle.
var _detour_side: float = 0.0
var _detour_rest: float = 0.0

@onready var _visual: PersonVisual = $Visual
@onready var _label: Label3D = %NameLabel
@onready var _talk: Interactable = %Talk


## Call this before the person enters the tree. With "model": "boone" in the data the farmer stands here.
func setup(data: Dictionary, at: Transform3D, display_name: String) -> void:
	person_id = StringName(str(data.get("id", "")))
	_kind = str(data.get("kind", "adult"))
	if _kind not in PersonVisual.KINDS:
		_kind = "adult"
	_home = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	_rest_yaw = _home.basis.get_euler().y
	_place = at.origin
	transform = _home
	if _kind == "adult" and data.has("walk"):
		_walk_to = WorldPoints.resolve(data["walk"]).origin
		_walk_to.y = _home.origin.y
	for point: Variant in data.get("path", []):
		var next := WorldPoints.resolve(point).origin
		if next.is_finite():
			_route.append(Vector3(next.x, _home.origin.y, next.z))
	_come_distance = float(data.get("comes_to_player", 0.0))

	var look: Dictionary = data.get("look", {})
	var visual: PersonVisual = get_node("Visual")
	if str(data.get("model", "")) == "boone":
		remove_child(visual)
		visual.free()
		visual = PersonVisual.create_farmer()
		visual.name = "Visual"
		add_child(visual)
	else:
		visual.setup(look, _kind)
	visual.hops = _kind == "adult" and str(data.get("gait", "walk")) == "hop"
	var prop := PROP_FILE % str(data.get("holds", ""))
	if data.has("holds") and ResourceLoader.exists(prop):
		visual.hold((load(prop) as PackedScene).instantiate() as Node3D)

	var size := SIZES[_kind]
	var label_height: float = {"adult": 2.12, "child": 1.32, "baby": 0.86}[_kind]
	if _kind == "adult":
		var height := PersonVisual.get_height(look, _kind)
		size = Vector2(minf(size.x, height * 0.19), minf(size.y, height))
		label_height = height + 0.31
	var capsule := CapsuleShape3D.new()
	capsule.radius = size.x
	capsule.height = size.y
	var shape: CollisionShape3D = get_node("Shape")
	shape.shape = capsule
	shape.position.y = size.y * 0.5
	var label: Label3D = get_node("NameLabel")
	label.text = display_name
	label.position.y = label_height


func _ready() -> void:
	_talk.interacted.connect(_on_talk)
	_label.hide()
	_visual.animate(0.0, 0.01)
	reset_physics_interpolation()


func ignore_vehicle(vehicle: RaycastVehicle) -> void:
	add_collision_exception_with(vehicle)
	if vehicle not in vehicles:
		vehicles.append(vehicle)


## Somebody punches the air in front of this person: a step back, a shake of the head and a friendly line.
func shy_away(from: Vector3) -> void:
	if _kind != "adult":
		return
	var away := global_position - from
	away.y = 0.0
	var step := (away.normalized() if away.length() > 0.05 else global_basis.z) * SHY_STEP
	if not _is_blocked(step):
		_aside_goal = step
		_aside_rest = SHY_SECONDS
	_visual.shake_head(SHY_SECONDS)
	var line := tr("PUNCH_FRIEND_%d" % randi_range(1, SHY_LINES))
	EventBus.message_requested.emit("%s: %s" % [_label.text, line])


func _on_talk(_player: Player) -> void:
	_visual.talk(4.0)
	talked.emit(person_id)
	EventBus.person_talked.emit(person_id)


func _physics_process(delta: float) -> void:
	var distance := global_position.distance_to(player.global_position) if player != null else INF
	_label.visible = distance < LABEL_DISTANCE
	var before := global_position
	_is_travelling = false
	if not _route.is_empty():
		_follow_route(delta)
	elif _come_distance > 0.0:
		_come_closer(delta)
	else:
		_stroll(distance, delta)
	_visual.is_travelling = _is_travelling
	_make_way(delta)
	_since_ground += delta
	if _since_ground > GROUND_INTERVAL and distance < ANIMATE_DISTANCE * 1.5:
		_since_ground = 0.0
		_find_ground()
	var target := _place + _aside + Vector3(0, _ground, 0)
	if not target.is_equal_approx(before):
		global_position = target
	var speed := Vector2(target.x - before.x, target.z - before.z).length() / delta
	if distance > ANIMATE_DISTANCE and speed < 0.01 and not _is_travelling:
		return
	_look_around(distance, delta)
	_visual.animate(minf(speed, 4.0), delta)


func _look_around(distance: float, delta: float) -> void:
	_visual.attention = player.global_position + Vector3.UP * player_eyes if distance < NOTICE_DISTANCE else Vector3.INF
	if distance < NOTICE_DISTANCE and not _has_greeted and _kind != "baby":
		# Nobody waves at a wall.
		if absf(angle_difference(rotation.y, _yaw_to(player.global_position))) < 1.0:
			_has_greeted = true
			if not _visual.hops:
				_visual.wave()
	elif distance > NOTICE_DISTANCE * 2.0:
		_has_greeted = false
	if _kind == "baby":
		return
	var yaw := _rest_yaw
	if _is_travelling:
		yaw = _heading
	elif distance < FACE_DISTANCE:
		yaw = _yaw_to(player.global_position)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-TURN_SPEED * delta))


func _yaw_to(at: Vector3) -> float:
	var offset := at - global_position
	if Vector2(offset.x, offset.z).length() < 0.05:
		return rotation.y
	return atan2(-offset.x, -offset.z)


# --- Moving ---------------------------------------------------------------------------------

func _get_walk_goal() -> Vector3:
	return _home.origin if _is_walking_back else _walk_to


## Turns to a spot first, and then goes there.
func _travel(goal: Vector3, speed: float, delta: float) -> void:
	_is_travelling = true
	_heading = _yaw_to(goal + _aside)
	if absf(angle_difference(rotation.y, _heading)) < 0.8:
		_place = _place.move_toward(goal, speed * _visual.get_pace() * delta)


## Walks the points of a path once, and stays at the last one. Waits for the player and for moving vehicles.
func _follow_route(delta: float) -> void:
	var ahead := _place.move_toward(_route[0], 0.6) + _aside
	if _is_vehicle_coming(ahead) or (player != null and player.global_position.distance_to(ahead) < 0.9):
		return
	_travel(_route[0], WALK_SPEED, delta)
	if _place.is_equal_approx(_route[0]):
		_place = _route.pop_front()
		_rest_yaw = _heading


## Goes to the player once. Passes obstacles, and stays where it is when there is no way.
func _come_closer(delta: float) -> void:
	if player == null or player.is_driving():
		return
	var offset := player.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	if distance > _come_distance or absf(offset.y) > 2.0:
		return
	if player.global_position.distance_to(_player_seen_at) > 1.0:
		_player_seen_at = player.global_position
		_nearest = INF
	_patience -= delta
	if distance < _nearest - 0.1:
		_nearest = distance
		_patience = COME_PATIENCE
	if distance <= COME_STOP or _patience < 0.0:
		_come_distance = 0.0
		_rest_yaw = _yaw_to(player.global_position)
		return
	var way := _find_way(Vector3(offset.x, 0, offset.z) / distance, delta)
	if way != Vector3.ZERO:
		_travel(_place + way, COME_SPEED, delta)


## The free direction closest to the wanted one. Keeps to one side of an obstacle, or it would turn back halfway.
func _find_way(wanted: Vector3, delta: float) -> Vector3:
	if _is_way_free(wanted):
		_detour_rest -= delta
		if _detour_rest < 0.0:
			_detour_side = 0.0
		return wanted
	_detour_rest = 1.0
	if _detour_side != 0.0:
		for i in range(1, 7):
			var way := wanted.rotated(Vector3.UP, i * TURN_STEP * _detour_side)
			if _is_way_free(way):
				return way
	for i in range(1, 7):
		for side: float in [1.0, -1.0]:
			var way := wanted.rotated(Vector3.UP, i * TURN_STEP * side)
			if _is_way_free(way):
				_detour_side = side
				return way
	return Vector3.ZERO


func _is_way_free(way: Vector3) -> bool:
	var at := _place + _aside + Vector3(0, _ground, 0)
	var next := at + way * PROBE_LENGTH
	if _is_vehicle_coming(next):
		return false
	var space := get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = PROBE_RADIUS
	probe.shape = ball
	probe.transform.origin = at + Vector3.UP * PROBE_HEIGHT
	probe.motion = way * PROBE_LENGTH
	probe.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PROPS | PhysicsLayers.VEHICLES | PhysicsLayers.CHARACTERS
	probe.exclude = [get_rid()]
	if space.cast_motion(probe)[0] < 1.0:
		return false
	# No ditches, and nothing that is too low for the probe.
	var query := PhysicsRayQueryParameters3D.create(next + Vector3.UP * 1.5, next + Vector3.DOWN * 3.0, PhysicsLayers.WORLD)
	var hit := space.intersect_ray(query)
	return hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) < MAX_STEP_HEIGHT


## Pavements are higher than the road, and the world may load later than the person.
func _find_ground() -> void:
	var at := _place + _aside
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.6, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_ground = (hit["position"] as Vector3).y - at.y


## Walks between two spots, and stands still when the player comes near.
func _stroll(distance: float, delta: float) -> void:
	if not _walk_to.is_finite() or distance < NOTICE_DISTANCE:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_travel(_get_walk_goal(), WALK_SPEED, delta)
	if _place.is_equal_approx(_get_walk_goal()):
		_is_walking_back = not _is_walking_back
		_wait = randf_range(5.0, 12.0)


## Steps out of the path of a vehicle and returns when it has gone.
func _make_way(delta: float) -> void:
	if _kind == "baby":
		return
	var goal := _find_aside()
	if goal != Vector3.ZERO:
		_aside_goal = goal
		_aside_rest = DODGE_REST
	else:
		_aside_rest -= delta
		if _aside_rest < 0.0:
			_aside_goal = Vector3.ZERO
	var speed := RETURN_SPEED if _aside_goal == Vector3.ZERO else DODGE_SPEED
	_aside = _aside.move_toward(_aside_goal, speed * delta)


## Returns how far to step sideways, or zero when the place is free.
func _find_aside() -> Vector3:
	for vehicle in vehicles:
		if not is_instance_valid(vehicle) or not _is_in_path(vehicle, _place):
			continue
		var x := (vehicle.global_transform.affine_inverse() * _place).x
		var half := vehicle.data.body_size.x * 0.5 + DODGE_MARGIN
		var side := signf(x) if absf(x) > 0.01 else 1.0
		var right := (vehicle.global_basis.x * Vector3(1, 0, 1)).normalized()
		var near := right * side * (half - absf(x) + 0.02)
		var far := right * -side * (half + absf(x) + 0.02)
		return far if _is_blocked(near) and not _is_blocked(far) else near
	return Vector3.ZERO


## True when a spot is below or just in front of a vehicle.
func _is_in_path(vehicle: RaycastVehicle, at: Vector3) -> bool:
	if vehicle.global_position.distance_squared_to(at) > 2500.0:
		return false
	var local := vehicle.global_transform.affine_inverse() * at
	var speed := vehicle.get_forward_speed()
	var half := vehicle.data.body_size * 0.5 + Vector3.ONE * DODGE_MARGIN
	return (absf(local.x) <= half.x and absf(local.y) <= 3.0
			and local.z > -half.z - maxf(speed, 0.0) * DODGE_SECONDS
			and local.z < half.z + maxf(-speed, 0.0) * DODGE_SECONDS)


func _is_vehicle_coming(at: Vector3) -> bool:
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and absf(vehicle.get_forward_speed()) > 0.5 and _is_in_path(vehicle, at):
			return true
	return false


func _is_blocked(step: Vector3) -> bool:
	var from := _place + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(
			from, from + step + step.normalized() * 0.35, PhysicsLayers.WORLD | PhysicsLayers.PROPS)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
