class_name RaycastVehicle
extends RigidBody3D
## Arcade vehicle. Each wheel is a ray with a spring and a simple friction model.
## A driver (player or AI) sets throttle, brake, steer and handbrake. Forward is -Z.

## Emitted for every tenth of a liter, and when the tank gets empty.
signal fuel_changed

const REVERSE_SWITCH_SPEED: float = 1.0
const SLIP_MIN_SPEED: float = 4.0
## Below this height the vehicle lies in a ditch or in water.
const DITCH_HEIGHT: float = -0.25
const SAFE_POSE_INTERVAL: float = 0.5
## A crash is a change of speed within this many physics steps, while the body touches something.
const CRASH_STEPS: int = 6
const CRASH_PAUSE: float = 1.0

@export var data: VehicleData

var throttle: float = 0.0
var brake: float = 0.0
## -1 is full left, 1 is full right.
var steer: float = 0.0
var handbrake: bool = false
## Set from the vehicle data, and by the pump or a saved game.
var fuel_liters: float = 0.0:
	set(value):
		var before := fuel_liters
		fuel_liters = clampf(value, 0.0, data.fuel_capacity)
		if floori(before * 10.0) != floori(fuel_liters * 10.0) or (fuel_liters <= 0.0) != (before <= 0.0):
			fuel_changed.emit()
var has_driver: bool = false:
	set(value):
		has_driver = value
		if _door != null:
			_door.enabled = not value
		if is_inside_tree():
			_update_lamp()

## Headlight of the vehicle that is driven, only made when it gets dark.
const LAMP_RANGE: float = 32.0
const LAMP_ANGLE: float = 44.0
const LAMP_ENERGY: float = 16.0
## Higher than the real lamps and tilted down, otherwise the light only grazes the road.
const LAMP_HEIGHT: float = 1.7
const LAMP_TILT: float = -13.0

var _lamp: SpotLight3D = null
var _lamp_place := Vector3.ZERO
var _lamp_turn: float = 0.0
var _wheels: Array[RaycastWheel] = []
var _wheelbase: float = 2.5
var _steer_position: float = 0.0
var _rear_grip_factor: float = 1.0
var _spring_rate: float = 0.0
var _damper_rate: float = 0.0
var _query: PhysicsRayQueryParameters3D
var _safe_pose: Transform3D
var _safe_pose_age: float = 0.0
## Speed over the ground in the last steps, the oldest first.
var _past_velocities: Array[Vector3] = []
var _steps_since_contact: int = CRASH_STEPS
var _crash_pause: float = 0.0

@onready var _door: Interactable = %Door


func _ready() -> void:
	mass = data.mass
	fuel_liters = data.start_fuel
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = data.center_of_mass
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.6
	contact_monitor = true
	max_contacts_reported = 4

	var front_z := 0.0
	var rear_z := 0.0
	for child in %Wheels.get_children():
		var wheel := child as RaycastWheel
		_wheels.append(wheel)
		if wheel.is_front:
			front_z = wheel.position.z
		else:
			rear_z = wheel.position.z
	_wheelbase = absf(rear_z - front_z)
	var ahead := signf(front_z - rear_z)
	_lamp_place = Vector3(0.0, LAMP_HEIGHT, front_z + ahead * 0.7)
	_lamp_turn = PI if ahead > 0.0 else 0.0
	EventBus.time_changed.connect(_update_lamp.unbind(1))

	var wheel_mass := data.mass / _wheels.size()
	var angular_frequency := TAU * data.suspension_frequency
	_spring_rate = wheel_mass * angular_frequency * angular_frequency
	_damper_rate = 2.0 * data.suspension_damping * wheel_mass * angular_frequency

	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	_query.exclude = [get_rid()]
	_door.interacted.connect(_on_door_interacted)
	EventBus.player_entered_vehicle.connect(_on_player_entered)
	_safe_pose = global_transform


## The headlight follows the darkness outside. Only the driven vehicle has a real light.
func _update_lamp() -> void:
	var power := DayNight.get_lamp_power() if has_driver else 0.0
	if _lamp == null:
		if power < 0.01:
			return
		_lamp = SpotLight3D.new()
		_lamp.position = _lamp_place
		_lamp.rotation = Vector3(deg_to_rad(LAMP_TILT), _lamp_turn, 0.0)
		_lamp.spot_range = LAMP_RANGE
		_lamp.spot_angle = LAMP_ANGLE
		_lamp.light_color = Color(1.0, 0.95, 0.82)
		_lamp.shadow_enabled = false
		add_child(_lamp)
	_lamp.visible = power >= 0.01
	_lamp.light_energy = LAMP_ENERGY * power


func get_forward_speed() -> float:
	return -linear_velocity.dot(global_basis.z)


func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## Angle between heading and travel direction in radians, positive when sliding to the right.
func get_slip_angle() -> float:
	if linear_velocity.length() < SLIP_MIN_SPEED:
		return 0.0
	return atan2(linear_velocity.dot(global_basis.x), absf(get_forward_speed()))


func get_grounded_wheel_count() -> int:
	var count := 0
	for wheel in _wheels:
		if wheel.is_grounded:
			count += 1
	return count


## Returns how many liters fitted.
func add_fuel(liters: float) -> float:
	var added := clampf(liters, 0.0, data.fuel_capacity - fuel_liters)
	fuel_liters += added
	return added


func get_fuel_ratio() -> float:
	return fuel_liters / data.fuel_capacity if data.fuel_capacity > 0.0 else 1.0


## An empty vehicle still drives at walking pace. Without a tank it never gets empty.
func is_out_of_fuel() -> bool:
	return data.fuel_capacity > 0.0 and fuel_liters <= 0.0


func _use_fuel(delta: float) -> void:
	if has_driver and data.fuel_capacity > 0.0:
		fuel_liters -= linear_velocity.length() * delta / 1000.0 * data.fuel_per_km


func release_controls() -> void:
	has_driver = false
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	handbrake = false


## Puts the vehicle back on its wheels. From a ditch it returns to the last place on solid ground.
func reset_upright() -> void:
	var pose := _safe_pose if global_position.y < DITCH_HEIGHT else global_transform
	var yaw := pose.basis.get_euler().y
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pose.origin + Vector3.UP * 0.8)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_past_velocities.clear()
	reset_physics_interpolation()


## Moves the vehicle to another place, standing still.
func teleport(pose: Transform3D) -> void:
	global_transform = pose
	_safe_pose = pose
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_past_velocities.clear()
	reset_physics_interpolation()


func _update_safe_pose(delta: float) -> void:
	_safe_pose_age += delta
	if _safe_pose_age < SAFE_POSE_INTERVAL or global_position.y < DITCH_HEIGHT * 0.2:
		return
	if get_grounded_wheel_count() == _wheels.size() and global_basis.y.dot(Vector3.UP) > 0.98:
		_safe_pose = global_transform
		_safe_pose_age = 0.0


func _physics_process(delta: float) -> void:
	var forward_speed := get_forward_speed()
	_update_steering(forward_speed, delta)
	_update_drift(delta)
	_use_fuel(delta)
	_check_crash(delta)

	var space := get_world_3d().direct_space_state
	for wheel in _wheels:
		wheel.cast(space, _query, data.suspension_length)

	var drive := _get_drive_force(forward_speed)
	var braking := _get_brake_force(forward_speed)
	var center := global_transform * center_of_mass
	for wheel in _wheels:
		if wheel.is_grounded:
			_apply_wheel_forces(wheel, center, drive, braking, delta)
		wheel.update_visual(data.suspension_length, forward_speed, _is_locked(wheel), delta)

	_update_safe_pose(delta)
	apply_central_force(-linear_velocity * linear_velocity.length() * data.air_drag)
	if has_driver and get_grounded_wheel_count() == 0:
		_apply_air_control()


## Hurts the player in a hard crash. Wheels are rays, so only the body itself counts as contact.
func _check_crash(delta: float) -> void:
	_crash_pause -= delta
	_steps_since_contact = 0 if get_contact_count() > 0 else _steps_since_contact + 1
	var velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	_past_velocities.append(velocity)
	if _past_velocities.size() > CRASH_STEPS:
		_past_velocities.pop_front()
	if not has_driver or _crash_pause > 0.0 or _steps_since_contact >= CRASH_STEPS:
		return
	var change := (velocity - _past_velocities[0]).length()
	if change > data.crash_speed:
		_crash_pause = CRASH_PAUSE
		EventBus.player_hurt.emit((change - data.crash_speed) * data.crash_damage, &"crash")


func _update_steering(forward_speed: float, delta: float) -> void:
	var returning := absf(steer) < absf(_steer_position) or steer * _steer_position < 0.0
	var speed := data.steer_return_speed if returning else data.steer_speed
	_steer_position = move_toward(_steer_position, steer, speed * delta)

	var limit := deg_to_rad(data.max_steer_degrees)
	if absf(forward_speed) > 1.0:
		var speed_limit := atan(_wheelbase * data.steer_acceleration / (forward_speed * forward_speed))
		var slip := get_slip_angle()
		# Leave extra room for counter steering in a slide, but not for steering into it.
		if slip * _steer_position > 0.0:
			speed_limit += absf(slip)
		limit = minf(limit, speed_limit)
	for wheel in _wheels:
		wheel.steer_angle = -_steer_position * limit if wheel.is_front else 0.0


func _update_drift(delta: float) -> void:
	if handbrake:
		_rear_grip_factor = data.handbrake_grip
	else:
		var step := (1.0 - data.handbrake_grip) / data.drift_recovery_time * delta
		_rear_grip_factor = minf(_rear_grip_factor + step, 1.0)


func _get_drive_force(forward_speed: float) -> float:
	if throttle > 0.0 and forward_speed > -REVERSE_SWITCH_SPEED:
		var top_speed := data.empty_speed_kmh if is_out_of_fuel() else data.top_speed_kmh
		var ratio := clampf(forward_speed * 3.6 / top_speed, 0.0, 1.0)
		return throttle * data.engine_force * (1.0 - ratio * ratio)
	if brake > 0.0 and throttle <= 0.0 and forward_speed < REVERSE_SWITCH_SPEED:
		var top_speed := data.empty_speed_kmh if is_out_of_fuel() else data.reverse_speed_kmh
		var ratio := clampf(-forward_speed * 3.6 / top_speed, 0.0, 1.0)
		return -brake * data.engine_force * 0.7 * (1.0 - ratio * ratio)
	return 0.0


func _get_brake_force(forward_speed: float) -> float:
	if not has_driver:
		return data.brake_force * 0.5
	if brake > 0.0 and forward_speed >= REVERSE_SWITCH_SPEED:
		return brake * data.brake_force
	if throttle > 0.0 and forward_speed <= -REVERSE_SWITCH_SPEED:
		return throttle * data.brake_force
	if throttle <= 0.0 and brake <= 0.0:
		return data.engine_brake_force
	if is_out_of_fuel() and absf(forward_speed) * 3.6 > data.empty_speed_kmh:
		return data.engine_brake_force
	return 0.0


func _is_locked(wheel: RaycastWheel) -> bool:
	return handbrake and not wheel.is_front


func _apply_wheel_forces(
		wheel: RaycastWheel, center: Vector3, drive: float, braking: float, delta: float) -> void:
	var normal := wheel.contact_normal
	var velocity := linear_velocity + angular_velocity.cross(wheel.contact_point - center)

	# Spring, damper and anti-roll bar.
	var wheel_load := _spring_rate * wheel.compression - _damper_rate * velocity.dot(normal)
	wheel_load += data.anti_roll * (wheel.compression - wheel.opposite.compression)
	wheel_load = maxf(wheel_load, 0.0)
	apply_force(normal * wheel_load, wheel.contact_point - global_position)

	# Tire directions on the ground plane.
	var heading := (-global_basis.z).rotated(global_basis.y, wheel.steer_angle)
	var forward := heading.slide(normal).normalized()
	var side := forward.cross(normal)
	var wheel_mass := mass / _wheels.size()

	var lateral := -velocity.dot(side) * wheel_mass * data.lateral_response / delta
	var axle_share := (1.0 - data.rear_drive_share) if wheel.is_front else data.rear_drive_share
	var longitudinal := drive * axle_share * 0.5
	var brake_limit := braking / _wheels.size()
	if _is_locked(wheel):
		longitudinal = 0.0
		brake_limit = maxf(brake_limit, data.handbrake_force * 0.5)
	var stopping := -velocity.dot(forward) * wheel_mass / delta
	longitudinal += clampf(stopping, -brake_limit, brake_limit)

	var grip := data.front_grip if wheel.is_front else data.rear_grip * _rear_grip_factor
	var tire := (forward * longitudinal + side * lateral).limit_length(grip * wheel_load)
	var lift := maxf((center - wheel.contact_point).dot(global_basis.y), 0.0) * data.roll_reduction
	apply_force(tire, wheel.contact_point + global_basis.y * lift - global_position)


func _apply_air_control() -> void:
	var turn := global_basis.x * (brake - throttle) - global_basis.y * steer
	apply_torque(turn * data.air_control * mass)


func _on_door_interacted(player: Player) -> void:
	player.enter_vehicle(self)


func _on_player_entered(entered: RaycastVehicle) -> void:
	if entered == self:
		EventBus.game_event.emit(&"vehicle_entered", {"vehicle": data.type_id})
