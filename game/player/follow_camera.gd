class_name FollowCamera
extends SpringArm3D
## Camera that orbits the player or chases a vehicle and avoids walls.

@export var mouse_sensitivity: float = 0.0025
@export var stick_speed: float = 2.8
@export var min_pitch_degrees: float = -65.0
@export var max_pitch_degrees: float = 35.0
@export var zoom_factors: PackedFloat32Array = [1.0, 1.5, 0.65]

@export_group("On foot")
@export var foot_distance: float = 3.8
@export var foot_height: float = 1.65
@export var foot_fov: float = 70.0

@export_group("Vehicle")
@export var vehicle_height: float = 1.5
@export var vehicle_pitch_degrees: float = -12.0
@export var vehicle_fov_slow: float = 70.0
@export var vehicle_fov_fast: float = 92.0
## Speed in km/h at which the widest field of view is reached.
@export var vehicle_fov_speed: float = 150.0
## Seconds without looking around before the camera moves behind the vehicle.
@export var recenter_delay: float = 1.2
@export var recenter_speed: float = 3.5

var yaw: float = 0.0
var pitch: float = -0.2

var _target: Node3D = null
var _vehicle: RaycastVehicle = null
var _zoom_index: int = 0
var _idle_time: float = INF

@onready var _camera: Camera3D = %Camera


func follow_player(player: Player) -> void:
	_vehicle = null
	_set_target(player)


func follow_vehicle(vehicle: RaycastVehicle) -> void:
	_vehicle = vehicle
	_idle_time = INF
	_set_target(vehicle)


func _set_target(target: Node3D) -> void:
	_target = target


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(-motion.screen_relative * mouse_sensitivity)
	elif event.is_action_pressed("camera_zoom"):
		_zoom_index = (_zoom_index + 1) % zoom_factors.size()


func _look(amount: Vector2) -> void:
	yaw = wrapf(yaw + amount.x, -PI, PI)
	pitch = clampf(pitch + amount.y, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_idle_time = 0.0


func _process(delta: float) -> void:
	if _target == null:
		return
	_idle_time += delta
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if not stick.is_zero_approx():
		_look(-stick * stick_speed * delta)

	var height := foot_height
	var distance := foot_distance
	var fov := foot_fov
	if _vehicle != null:
		height = vehicle_height
		distance = _vehicle.data.camera_distance
		fov = lerpf(vehicle_fov_slow, vehicle_fov_fast,
				clampf(_vehicle.get_speed_kmh() / vehicle_fov_speed, 0.0, 1.0))
		_recenter(delta)

	global_position = _target.get_global_transform_interpolated().origin + Vector3.UP * height
	rotation = Vector3(pitch, yaw, 0.0)
	spring_length = _smooth(spring_length, distance * zoom_factors[_zoom_index], 8.0, delta)
	_camera.fov = _smooth(_camera.fov, fov, 5.0, delta)


func _recenter(delta: float) -> void:
	if _idle_time < recenter_delay:
		return
	var flat_velocity := Vector3(_vehicle.linear_velocity.x, 0.0, _vehicle.linear_velocity.z)
	var direction := -_vehicle.global_basis.z
	# Follow the travel direction in a slide, but not when reversing slowly.
	if flat_velocity.length() > 4.0 and _vehicle.get_forward_speed() > -8.0:
		if _vehicle.get_forward_speed() > 0.0:
			direction = direction.lerp(flat_velocity.normalized(), 0.5)
	elif flat_velocity.length() > 4.0:
		direction = flat_velocity
	var weight := 1.0 - exp(-recenter_speed * delta)
	yaw = wrapf(lerp_angle(yaw, atan2(-direction.x, -direction.z), weight), -PI, PI)
	pitch = lerpf(pitch, deg_to_rad(vehicle_pitch_degrees), weight)


func _smooth(from: float, to: float, speed: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * delta))
