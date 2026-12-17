class_name Implement
extends Node3D
## The machine behind the tractor: a mower for grass, a chopper with trailer for the harvest.
## The origin is the hitch. This is only for the eye, the Farm does the work.

const TRAILER_AXLE: float = 3.4
const MAX_HITCH_ANGLE: float = 1.15
const LIFT_SPEED: float = 1.6
const COLORS: Dictionary[StringName, Color] = {
	&"grass": Color(0.36, 0.5, 0.17), &"maize": Color(0.42, 0.48, 0.18), &"grain": Color(0.85, 0.69, 0.35),
}
const DUST_SECONDS: float = 0.35

@export var vehicle: RaycastVehicle

var crop: StringName = &"grass"

var _lift: float = 1.0
var _hitch: float = 0.0
var _since_work: float = INF
var _load_material: StandardMaterial3D
var _wheel_radius: float = 0.5

@onready var _mower: Node3D = %Mower
@onready var _trailer: Node3D = %Trailer
@onready var _load: MeshInstance3D = %Load
@onready var _wheels: Node3D = %TrailerWheels
@onready var _dust: CPUParticles3D = %Dust


func _ready() -> void:
	_load_material = (load("res://farm/materials/paint.tres") as StandardMaterial3D).duplicate()
	_load.material_override = _load_material
	set_load(0.0)
	set_crop(crop)


## Changes the machine to the one for this crop.
func set_crop(value: StringName) -> void:
	crop = value
	_mower.visible = crop == &"grass"
	_trailer.visible = crop != &"grass"
	_load_material.albedo_color = COLORS[crop]
	_dust.color = COLORS[crop]
	_dust.position = Vector3(0, -0.3, 1.5) if crop == &"grass" else Vector3(0.3, 1.7, 1.8)


func is_trailer() -> bool:
	return _trailer.visible


## Call while the machine is cutting.
func show_work() -> void:
	_since_work = 0.0


func set_load(ratio: float) -> void:
	_load.visible = ratio > 0.01
	_load.scale.y = clampf(ratio, 0.05, 1.0)


func _process(delta: float) -> void:
	_since_work += delta
	_dust.emitting = _since_work < DUST_SECONDS
	_lift = move_toward(_lift, 0.0 if _since_work < 2.5 else 1.0, LIFT_SPEED * delta)
	_mower.rotation.x = _lift * 0.28
	if vehicle == null or not _trailer.visible:
		return
	# A trailer turns towards the hitch, faster with more speed.
	var speed := vehicle.get_forward_speed()
	_hitch -= vehicle.angular_velocity.y * delta
	_hitch -= speed / TRAILER_AXLE * sin(_hitch) * delta
	_hitch = clampf(_hitch, -MAX_HITCH_ANGLE, MAX_HITCH_ANGLE)
	_trailer.rotation.y = _hitch
	for wheel: Node3D in _wheels.get_children():
		wheel.rotate_x(-speed / _wheel_radius * delta)
