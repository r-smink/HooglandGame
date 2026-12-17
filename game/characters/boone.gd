class_name Boone
extends Node3D
## Animates the farmer from his movement. Faces -Z, stands on y 0.
## Call update_motion() once per step. Planted feet move exactly with the ground.

const THIGH_LENGTH: float = 0.4
const SHIN_LENGTH: float = 0.385
const ANKLE_HEIGHT: float = 0.115
## Pivots of the foot relative to the ankle, as (z, y): ball in front, heel behind.
const BALL := Vector2(-0.085, -ANKLE_HEIGHT)
const HEEL := Vector2(0.085, -ANKLE_HEIGHT)
const BLEND_SPEED: float = 10.0

@export var walk_speed: float = 2.0
@export var run_speed: float = 7.0

## Out of breath: bends forward and breathes fast.
var is_tired: bool = false
## 1 when the body lies on the ground, for the arms. The owner turns the body.
var lying: float = 0.0

var _phase: float = 0.0
var _time: float = 0.0
var _move_weight: float = 0.0
var _run_weight: float = 0.0
var _air_weight: float = 0.0
var _fall_weight: float = 0.0
var _land_squash: float = 0.0
var _was_on_floor: bool = true
var _last_vertical_speed: float = 0.0
var _tired_weight: float = 0.0
var _shake_time: float = 0.0
var _punch_arm: int = 0
var _punch_time: float = INF
var _punch_hit_seconds: float = 0.16
var _punch_seconds: float = 0.42

@onready var _hips: Node3D = $Hips
@onready var _spine: Node3D = $Hips/Spine
@onready var _head: Node3D = $Hips/Spine/Head
@onready var _arms: Array[Node3D] = [$Hips/Spine/ArmRight, $Hips/Spine/ArmLeft]
@onready var _forearms: Array[Node3D] = [
	$Hips/Spine/ArmRight/ForearmRight, $Hips/Spine/ArmLeft/ForearmLeft]
@onready var _thighs: Array[Node3D] = [$Hips/ThighRight, $Hips/ThighLeft]
@onready var _shins: Array[Node3D] = [$Hips/ThighRight/ShinRight, $Hips/ThighLeft/ShinLeft]
@onready var _feet: Array[Node3D] = [
	$Hips/ThighRight/ShinRight/FootRight, $Hips/ThighLeft/ShinLeft/FootLeft]
@onready var _hips_rest: Vector3 = _hips.position


## Speeds in m/s. horizontal_speed is the speed over the ground in the facing direction.
func update_motion(horizontal_speed: float, vertical_speed: float, on_floor: bool, delta: float) -> void:
	var blend := 1.0 - exp(-BLEND_SPEED * delta)
	var run := clampf(inverse_lerp(walk_speed, run_speed, horizontal_speed), 0.0, 1.0)
	_time += delta
	_tired_weight = move_toward(_tired_weight, 1.0 if is_tired else 0.0, delta * (4.0 if is_tired else 0.6))
	_run_weight = lerpf(_run_weight, run, blend)
	_move_weight = lerpf(_move_weight, smoothstep(0.1, 0.8, horizontal_speed), blend)
	_air_weight = lerpf(_air_weight, 0.0 if on_floor else 1.0, blend)
	_fall_weight = lerpf(_fall_weight, 1.0 if vertical_speed < -1.0 else 0.0, blend)
	if on_floor and not _was_on_floor:
		_land_squash = clampf(-_last_vertical_speed * 0.012, 0.0, 0.11)
	_land_squash = lerpf(_land_squash, 0.0, 1.0 - exp(-9.0 * delta))
	_was_on_floor = on_floor
	_last_vertical_speed = vertical_speed

	# While planted, a foot travels back exactly as far as the body moves forward.
	_phase = fposmod(_phase + horizontal_speed * delta * _stance_share() / _stance_travel(), 1.0)
	_pose_body()
	_pose_legs()
	_pose_arms()
	_pose_lying()
	_shake_time = maxf(_shake_time - delta, 0.0)
	_head.rotation.y += sin(_shake_time * 13.0) * 0.28 * minf(_shake_time * 3.0, 1.0)
	_pose_punch(delta)


## One punch straight ahead. The arm is stretched after hit_seconds.
func punch(is_left: bool, hit_seconds: float, seconds: float) -> void:
	_punch_arm = 1 if is_left else 0
	_punch_hit_seconds = hit_seconds
	_punch_seconds = seconds
	_punch_time = 0.0


## Shakes the head for "no".
func shake_head(seconds: float) -> void:
	_shake_time = seconds


## Share of the cycle in which a foot stands on the ground.
func _stance_share() -> float:
	return lerpf(0.60, 0.26, pow(_run_weight, 0.8))


## Distance a planted foot travels below the body, in meters.
func _stance_travel() -> float:
	return lerpf(0.66, 0.94, pow(_run_weight, 0.8))


func _ground_weight() -> float:
	return _move_weight * (1.0 - _air_weight)


func _pose_body() -> void:
	var moving := _ground_weight()
	# 1 when the right leg is in front, -1 when the left leg is.
	var lead := cos(TAU * _phase)
	var breath := sin(_time * 1.9)
	var bob := cos(2.0 * TAU * (_phase - _stance_share() * 0.5)) * lerpf(-0.016, 0.034, _run_weight)
	var drop := lerpf(0.0004, lerpf(0.055, 0.075, _run_weight), moving) + _land_squash
	_hips.position = _hips_rest + Vector3(0, -drop - bob * moving, 0)
	_hips.rotation = Vector3(
			-0.10 * _run_weight * moving,
			lead * lerpf(0.07, 0.13, _run_weight) * moving,
			sin(TAU * _phase) * 0.025 * moving)

	var lean := lerpf(0.02, 0.13, _run_weight) * moving + _land_squash * 1.6
	lean += lerpf(0.04, 0.12, _fall_weight) * _air_weight
	lean += _tired_weight * (0.20 - 0.10 * moving + sin(_time * 8.5) * 0.035)
	_spine.rotation = Vector3(-lean, -_hips.rotation.y * 1.9, -_hips.rotation.z * 1.4)
	_spine.scale = Vector3(1.0, 1.0, 1.0 + breath * 0.007 * (1.0 - moving))
	# The head stays level and looks ahead.
	_head.rotation = Vector3(
			-(_spine.rotation.x + _hips.rotation.x) * 0.8 + breath * 0.008,
			-(_spine.rotation.y + _hips.rotation.y) + sin(_time * 0.43) * 0.10 * (1.0 - moving),
			-(_spine.rotation.z + _hips.rotation.z))


func _pose_legs() -> void:
	for i in 2:
		var gait := _gait_pose(fposmod(_phase + 0.5 * i, 1.0))
		var rest := Vector3(0.0, ANKLE_HEIGHT, 0.0)
		# In the air the right knee comes up. In a fall both legs reach for the ground.
		var jump := Vector3(-0.17, 0.50, -0.45) if i == 0 else Vector3(0.16, 0.24, -0.75)
		var fall := Vector3(-0.15, 0.27, -0.10) if i == 0 else Vector3(0.10, 0.22, -0.50)
		var pose := rest.lerp(gait, _move_weight).lerp(jump.lerp(fall, _fall_weight), _air_weight)
		_solve_leg(i, pose)


## Returns the ankle as Vector3(z, y, foot pitch) for a moment in the cycle.
func _gait_pose(phase: float) -> Vector3:
	var share := _stance_share()
	var travel := _stance_travel()
	var strike := lerpf(0.30, 0.12, _run_weight)
	var push := lerpf(-0.75, -1.05, _run_weight)
	if phase < share:
		var t := phase / share
		var pitch := strike * (1.0 - smoothstep(0.0, 0.22, t)) + push * smoothstep(0.5, 1.0, t)
		return _planted_foot((t - 0.5) * travel, pitch)
	var swing := (phase - share) / (1.0 - share)
	var from := _planted_foot(travel * 0.5, push)
	var to := _planted_foot(-travel * 0.5, strike)
	var pose := from.lerp(to, lerpf(swing, smoothstep(0.0, 1.0, swing), 0.7))
	pose.y += sin(PI * pow(swing, 0.8)) * lerpf(0.07, 0.25, _run_weight)
	pose.z = lerpf(push, strike, smoothstep(0.1, 0.9, swing))
	return pose


## Ankle of a foot whose sole center is at z, rolled over its heel or ball.
## Positive pitch lifts the toes.
func _planted_foot(z: float, pitch: float) -> Vector3:
	var pivot := HEEL if pitch > 0.0 else BALL
	var turned := Vector2(
			pivot.x * cos(pitch) + pivot.y * sin(pitch),
			pivot.y * cos(pitch) - pivot.x * sin(pitch))
	return Vector3(z + pivot.x - turned.x, -turned.y, pitch)


## Bends hip and knee so the ankle reaches pose = (z, y, foot pitch) in body space.
func _solve_leg(index: int, pose: Vector3) -> void:
	var thigh := _thighs[index]
	var hip := _hips.transform * thigh.position
	var offset := Vector2(pose.x - hip.z, pose.y - hip.y)
	var reach := clampf(offset.length(), 0.25, THIGH_LENGTH + SHIN_LENGTH - 0.0003)
	var aim := atan2(-offset.x, -offset.y)
	var hip_angle := acos((THIGH_LENGTH * THIGH_LENGTH + reach * reach - SHIN_LENGTH * SHIN_LENGTH)
			/ (2.0 * THIGH_LENGTH * reach))
	var knee_angle := acos((THIGH_LENGTH * THIGH_LENGTH + SHIN_LENGTH * SHIN_LENGTH - reach * reach)
			/ (2.0 * THIGH_LENGTH * SHIN_LENGTH))
	var thigh_pitch := aim + hip_angle
	var shin_bend := knee_angle - PI
	# Undo the hip twist so the legs swing straight ahead.
	thigh.basis = _hips.basis.inverse() * Basis(Vector3.RIGHT, thigh_pitch)
	_shins[index].rotation = Vector3(shin_bend, 0, 0)
	_feet[index].rotation = Vector3(pose.z - thigh_pitch - shin_bend, 0, 0)


func _pose_arms() -> void:
	var moving := _ground_weight()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		# Each arm swings against the leg on its own side. Positive is forward.
		var swing := -cos(TAU * (_phase + 0.5 * i))
		var bend := lerpf(0.28, 1.50, smoothstep(0.1, 0.7, _run_weight)) + swing * lerpf(0.16, 0.30, _run_weight)
		var moving_arm := Vector3(swing * lerpf(0.42, 0.78, _run_weight) - 0.12 * _run_weight, 0, side * 0.05)
		var idle_arm := Vector3(0.03 + sin(_time * 1.9 + 0.6) * 0.012, 0, side * 0.035)
		var arm := idle_arm.lerp(moving_arm, moving)
		var elbow := lerpf(0.10, bend, moving)

		var jump_arm := Vector3(0.75 if i == 1 else -0.35, 0, side * 0.45)
		var fall_arm := Vector3(0.30 + sin(_time * 9.0 + i * PI) * 0.18, 0, side * 1.15)
		arm = arm.lerp(jump_arm.lerp(fall_arm, _fall_weight), _air_weight)
		elbow = lerpf(elbow, lerpf(1.0, 0.65, _fall_weight), _air_weight)
		_arms[i].rotation = arm
		_forearms[i].rotation = Vector3(elbow, 0, 0)


func _pose_lying() -> void:
	if lying <= 0.0:
		return
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_arms[i].rotation = _arms[i].rotation.lerp(Vector3(0.1, 0, side * 1.1), lying)
		_forearms[i].rotation = _forearms[i].rotation.lerp(Vector3(0.35, 0, 0), lying)


## On top of every other pose, so it also works while walking.
func _pose_punch(delta: float) -> void:
	if _punch_time >= _punch_seconds:
		return
	_punch_time += delta
	var stretch := smoothstep(_punch_hit_seconds * 0.4, _punch_hit_seconds, _punch_time)
	var weight := (smoothstep(0.0, _punch_hit_seconds * 0.4, _punch_time)
			* (1.0 - smoothstep(_punch_hit_seconds + 0.05, _punch_seconds, _punch_time)))
	var side := 1.0 if _punch_arm == 0 else -1.0
	# The shoulder goes along with the fist, the head keeps looking ahead.
	var twist := side * lerpf(-0.25, 0.45, stretch) * weight
	_spine.rotation.y += twist
	_head.rotation.y -= twist
	var other := 1 - _punch_arm
	var arm := Vector3(-0.60, 0, side * 0.30).lerp(Vector3(1.50, 0, side * -0.12), stretch)
	var elbow := Vector3(lerpf(2.1, 0.08, stretch), 0, 0)
	_arms[_punch_arm].rotation = _arms[_punch_arm].rotation.lerp(arm, weight)
	_forearms[_punch_arm].rotation = _forearms[_punch_arm].rotation.lerp(elbow, weight)
	_arms[other].rotation = _arms[other].rotation.lerp(Vector3(0.55, 0, side * -0.15), weight)
	_forearms[other].rotation = _forearms[other].rotation.lerp(Vector3(1.9, 0, 0), weight)
