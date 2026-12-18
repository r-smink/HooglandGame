class_name Officer
extends CharacterBody3D
## Robert on foot. He stands beside his car, runs after somebody and steps aside for vehicles.
## Nothing can hurt him: a punch only gets a dry answer.

signal was_punched
signal greeted

const TURN_SPEED: float = 9.0
const ACCELERATION: float = 22.0
const GRAVITY: float = 22.0
const SPEECH_SECONDS: float = 4.0
const NAME_DISTANCE: float = 14.0
const DODGE_SPEED: float = 5.5
const DODGE_REACH: float = 8.0
const DODGE_WIDTH: float = 1.7
## Seconds without getting anywhere before he tries another way around.
const STUCK_SECONDS: float = 0.5
const AROUND_SECONDS: float = 0.9

var player: Player = null
var is_out: bool = false
## Where he goes, INF to stand still.
var goal: Vector3 = Vector3.INF
var pace: float = 0.0
## How close to the goal he stops.
var stop_distance: float = 0.6
## False while the world around him is not loaded. He does not move then.
var has_ground: bool = true

var _yaw: float = 0.0
var _speech_left: float = 0.0
var _stuck: float = 0.0
var _around: float = 0.0
var _around_side: float = 1.0
var _ignored: Dictionary[int, bool] = {}

@onready var _visual: PersonVisual = %Visual
@onready var _shape: CollisionShape3D = %Shape
@onready var _speech: Label3D = %Speech
@onready var _name: Label3D = %NameLabel
@onready var _greeting: Interactable = %Greeting


func _ready() -> void:
	_greeting.interacted.connect(func(_who: Player) -> void: greeted.emit())
	retire()


func setup(look: Dictionary, display_name: String) -> void:
	_visual.setup(look)
	_name.text = display_name


func appear(at: Vector3, yaw: float) -> void:
	var ground := Resident.get_ground(get_world_3d(), at)
	global_position = Vector3(at.x, ground if is_finite(ground) else at.y, at.z)
	velocity = Vector3.ZERO
	goal = Vector3.INF
	_yaw = yaw
	_visual.rotation.y = yaw
	_stuck = 0.0
	_around = 0.0
	is_out = true
	_shape.disabled = false
	show()
	reset_physics_interpolation()


## Back in the car.
func retire() -> void:
	is_out = false
	goal = Vector3.INF
	_shape.disabled = true
	_greeting.enabled = false
	_speech.hide()
	hide()


func set_greeting(is_enabled: bool) -> void:
	_greeting.enabled = is_enabled and is_out


func say(line: String) -> void:
	_speech.text = line
	_speech_left = SPEECH_SECONDS
	_speech.show()
	_visual.talk(2.6)


func wave() -> void:
	_visual.wave(1.6)


func face(at: Vector3) -> void:
	_yaw = atan2(global_position.x - at.x, global_position.z - at.z)


## A punch. He does not even stumble.
func take_hit(_from: Vector3, _strength: float) -> void:
	was_punched.emit()


func step(delta: float, vehicles: Array[RaycastVehicle]) -> void:
	if not is_out:
		return
	_speech_left -= delta
	if _speech_left <= 0.0:
		_speech.hide()
	var near := player != null and player.global_position.distance_to(global_position) < NAME_DISTANCE
	_name.visible = near
	if not has_ground:
		return
	var wanted := _get_dodge(vehicles)
	var is_dodging := wanted != Vector3.ZERO
	if not is_dodging and goal.is_finite():
		var way := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
		if way.length() > stop_distance:
			wanted = way.normalized() * pace
			_around -= delta
			if _around > 0.0:
				wanted = wanted.rotated(Vector3.UP, _around_side * 1.25)
	if wanted == Vector3.ZERO and velocity == Vector3.ZERO and is_on_floor():
		_visual.update_motion(0.0, 0.0, true, delta)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _yaw, 1.0 - exp(-TURN_SPEED * delta))
		return
	var before := global_position
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(wanted, ACCELERATION * delta)
	velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
	var moved := (global_position - before) * Vector3(1, 0, 1)
	if not is_dodging and wanted.length() > 1.0 and moved.length() < wanted.length() * delta * 0.35:
		_stuck += delta
		if _stuck > STUCK_SECONDS:
			_stuck = 0.0
			_around = AROUND_SECONDS
			_around_side = -_around_side
	else:
		_stuck = 0.0
	if flat.length() > 0.3:
		_yaw = atan2(-flat.x, -flat.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, _yaw, 1.0 - exp(-TURN_SPEED * delta))
	_visual.update_motion(moved.length() / delta, velocity.y, is_on_floor(), delta)


## Sideways out of the path of a vehicle that comes at him. Vehicles also pass through him, so nothing can go wrong.
func _get_dodge(vehicles: Array[RaycastVehicle]) -> Vector3:
	for vehicle in vehicles:
		if not is_instance_valid(vehicle) or not vehicle.is_inside_tree():
			continue
		if not _ignored.has(vehicle.get_instance_id()):
			_ignored[vehicle.get_instance_id()] = true
			add_collision_exception_with(vehicle)
		var speed := vehicle.linear_velocity.length()
		if speed < 1.5:
			continue
		var along := vehicle.linear_velocity / speed
		var offset := global_position - vehicle.global_position
		var ahead := offset.dot(along)
		if ahead < -2.5 or ahead > DODGE_REACH + speed * 0.6:
			continue
		var side := offset - along * ahead
		side.y = 0.0
		if side.length() > DODGE_WIDTH + vehicle.data.body_size.x * 0.5:
			continue
		var out := side.normalized() if side.length() > 0.05 else along.cross(Vector3.UP).normalized()
		return out * DODGE_SPEED
	return Vector3.ZERO
