class_name Person
extends AnimatableBody3D
## Somebody to talk to. Looks at the player, waves, strolls and steps aside for vehicles.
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
const SIZES: Dictionary[String, Vector2] = {
	"adult": Vector2(0.30, 1.75), "child": Vector2(0.22, 1.05), "baby": Vector2(0.24, 0.52)}

var person_id: StringName = &""
var player: Player = null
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

@onready var _visual: PersonVisual = %Visual
@onready var _label: Label3D = %NameLabel
@onready var _talk: Interactable = %Talk


## Call this before the person enters the tree.
func setup(data: Dictionary, at: Transform3D, display_name: String) -> void:
	person_id = StringName(str(data.get("id", "")))
	_kind = str(data.get("kind", "adult"))
	if _kind not in PersonVisual.KINDS:
		_kind = "adult"
	_home = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	_place = at.origin
	transform = _home
	if _kind == "adult" and data.has("walk"):
		_walk_to = WorldPoints.resolve(data["walk"]).origin
		_walk_to.y = _home.origin.y
	var visual: PersonVisual = get_node("Visual")
	var look: Dictionary = data.get("look", {})
	visual.setup(look, _kind)

	var size := SIZES[_kind]
	var capsule := CapsuleShape3D.new()
	capsule.radius = size.x
	capsule.height = size.y
	var shape: CollisionShape3D = get_node("Shape")
	shape.shape = capsule
	shape.position.y = size.y * 0.5
	var label: Label3D = get_node("NameLabel")
	label.text = display_name
	label.position.y = {"adult": 2.12, "child": 1.32, "baby": 0.86}[_kind]


func _ready() -> void:
	_talk.interacted.connect(_on_talk)
	_label.hide()
	_visual.animate(0.0, 0.01)
	reset_physics_interpolation()


func ignore_vehicle(vehicle: RaycastVehicle) -> void:
	add_collision_exception_with(vehicle)
	if vehicle not in vehicles:
		vehicles.append(vehicle)


func _on_talk(_player: Player) -> void:
	_visual.talk(4.0)
	talked.emit(person_id)
	EventBus.person_talked.emit(person_id)


func _physics_process(delta: float) -> void:
	var distance := global_position.distance_to(player.global_position) if player != null else INF
	_label.visible = distance < LABEL_DISTANCE
	var before := global_position
	_stroll(distance, delta)
	_make_way(delta)
	_since_ground += delta
	if _since_ground > GROUND_INTERVAL and distance < ANIMATE_DISTANCE * 1.5:
		_since_ground = 0.0
		_find_ground()
	var target := _place + _aside + Vector3(0, _ground, 0)
	if not target.is_equal_approx(before):
		global_position = target
	var speed := Vector2(target.x - before.x, target.z - before.z).length() / delta
	if distance > ANIMATE_DISTANCE and speed < 0.01:
		return
	_look_around(distance, delta)
	_visual.animate(minf(speed, 4.0), delta)


func _look_around(distance: float, delta: float) -> void:
	_visual.attention = player.global_position + Vector3.UP * 1.6 if distance < NOTICE_DISTANCE else Vector3.INF
	if distance < NOTICE_DISTANCE and not _has_greeted and _kind != "baby":
		# Nobody waves at a wall.
		if absf(angle_difference(rotation.y, _yaw_to(player.global_position))) < 1.0:
			_has_greeted = true
			_visual.wave()
	elif distance > NOTICE_DISTANCE * 2.0:
		_has_greeted = false
	if _kind == "baby":
		return
	var yaw := _home.basis.get_euler().y
	if distance < FACE_DISTANCE:
		yaw = _yaw_to(player.global_position)
	elif _walk_to.is_finite() and _wait <= 0.0:
		yaw = _yaw_to(_get_walk_goal())
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-TURN_SPEED * delta))


func _yaw_to(at: Vector3) -> float:
	var offset := at - global_position
	if Vector2(offset.x, offset.z).length() < 0.05:
		return rotation.y
	return atan2(-offset.x, -offset.z)


# --- Moving ---------------------------------------------------------------------------------

func _get_walk_goal() -> Vector3:
	return _home.origin if _is_walking_back else _walk_to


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
	_place = _place.move_toward(_get_walk_goal(), WALK_SPEED * delta)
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
		if not is_instance_valid(vehicle) or vehicle.global_position.distance_squared_to(_place) > 2500.0:
			continue
		var local := vehicle.global_transform.affine_inverse() * _place
		var speed := vehicle.get_forward_speed()
		var half := vehicle.data.body_size * 0.5 + Vector3.ONE * DODGE_MARGIN
		var is_in_path := (local.z > -half.z - maxf(speed, 0.0) * DODGE_SECONDS
				and local.z < half.z + maxf(-speed, 0.0) * DODGE_SECONDS)
		if absf(local.x) > half.x or absf(local.y) > 3.0 or not is_in_path:
			continue
		var side := signf(local.x) if absf(local.x) > 0.01 else 1.0
		var right := (vehicle.global_basis.x * Vector3(1, 0, 1)).normalized()
		var near := right * side * (half.x - absf(local.x) + 0.02)
		var far := right * -side * (half.x + absf(local.x) + 0.02)
		return far if _is_blocked(near) and not _is_blocked(far) else near
	return Vector3.ZERO


func _is_blocked(step: Vector3) -> bool:
	var from := _place + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(
			from, from + step + step.normalized() * 0.35, PhysicsLayers.WORLD | PhysicsLayers.PROPS)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
