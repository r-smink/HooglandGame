class_name StreetVehicle
extends RefCounted
## What residents need to know of a vehicle: where it is and where it goes. Works for every body on the layer VEHICLES.

const DEFAULT_SIZE := Vector3(1.8, 1.5, 4.2)
const MAX_HEIGHT: float = 3.0
## Braking in m/s2 that is expected of a driver who pays attention.
const BRAKING: float = 6.0

var body: PhysicsBody3D
var half: Vector3 = DEFAULT_SIZE * 0.5
var velocity: Vector3 = Vector3.ZERO
## Along the nose of the vehicle, negative in reverse.
var speed: float = 0.0

var _last_position: Vector3
var _last_yaw: float
var _inverse: Transform3D
## Turn to the left in radians per meter.
var _curve: float = 0.0


func _init(vehicle: PhysicsBody3D) -> void:
	body = vehicle
	_last_position = vehicle.global_position
	_last_yaw = vehicle.global_rotation.y
	_inverse = vehicle.global_transform.affine_inverse()
	var data := vehicle.get("data") as VehicleData
	if data != null:
		half = data.body_size * 0.5
		return
	for child in vehicle.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			half = (shape.shape as BoxShape3D).size * 0.5
			return


func update(delta: float) -> void:
	var at := body.global_position
	var rigid := body as RigidBody3D
	if rigid != null and not rigid.freeze:
		velocity = rigid.linear_velocity
	elif at.distance_squared_to(_last_position) < 25.0:
		velocity = (at - _last_position) / delta
	else:
		velocity = Vector3.ZERO
	speed = -velocity.dot(body.global_basis.z)
	var yaw := body.global_rotation.y
	_curve = clampf(angle_difference(_last_yaw, yaw) / (speed * delta), -0.2, 0.2) if absf(speed) > 2.0 else 0.0
	_last_position = at
	_last_yaw = yaw
	_inverse = body.global_transform.affine_inverse()


func get_local(at: Vector3) -> Vector3:
	return _inverse * at


func is_touching(at: Vector3, margin: float) -> bool:
	var local := _inverse * at
	return absf(local.x) < half.x + margin and absf(local.z) < half.z + margin and absf(local.y) < MAX_HEIGHT


## True when somebody has to leave this spot now. Vehicles that can still brake are no danger yet.
func is_threatening(at: Vector3, margin: float, seconds: float) -> bool:
	var pace := absf(speed)
	return _is_on_course(at, margin, minf(pace * seconds, pace * 0.35 + pace * pace / (2.0 * BRAKING)))


## True when the vehicle passes this spot within a few seconds, if it just goes on.
func is_coming(at: Vector3, margin: float, seconds: float) -> bool:
	return absf(speed) > 1.0 and _is_on_course(at, margin, absf(speed) * seconds)


func _is_on_course(at: Vector3, margin: float, reach: float) -> bool:
	var local := _inverse * at
	if absf(local.y) > MAX_HEIGHT:
		return false
	var ahead := -local.z if speed >= 0.0 else local.z
	if ahead < -half.z or ahead > half.z + reach:
		return false
	# The nose does not sweep over the pavement in a bend.
	var bend := -0.5 * _curve * ahead * ahead
	return absf(local.x - bend) < half.x + margin
