class_name TinCan
extends AirgunTarget
## A tin can on a crate. Jumps off when it is hit, and can be put back.

const GRAVITY: float = 9.0
const SPIN: float = 14.0
const FLY_SECONDS: float = 1.6
## Height of a can that lies on the ground.
const LYING_HEIGHT: float = 0.04

var _velocity: Vector3 = Vector3.ZERO
var _seconds_flying: float = -1.0
var _can: MeshInstance3D = MeshInstance3D.new()


func _ready() -> void:
	var crate := MeshInstance3D.new()
	crate.mesh = load("res://airgun/meshes/crate.res")
	add_child(crate)
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * AirgunBuilder.CRATE_SIZE
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = AirgunBuilder.CRATE_SIZE * 0.5
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.PROPS
	body.collision_mask = 0
	body.add_child(shape)
	add_child(body)
	_can.mesh = load("res://airgun/meshes/can.res")
	add_child(_can)
	put_back()


func put_back() -> void:
	_seconds_flying = -1.0
	_can.transform = Transform3D(Basis.IDENTITY, Vector3(0, AirgunBuilder.CRATE_SIZE, 0))
	_can.show()
	_can.reset_physics_interpolation()


func get_kind() -> String:
	return "can"


func get_center() -> Vector3:
	return global_position + Vector3.UP * (AirgunBuilder.CRATE_SIZE + AirgunBuilder.CAN_HEIGHT * 0.5)


func get_radius() -> float:
	return settings.can_radius


func is_up() -> bool:
	return _seconds_flying < 0.0


func hit(direction: Vector3) -> void:
	_seconds_flying = 0.0
	_velocity = global_basis.inverse() * (Vector3(direction.x, 0, direction.z).normalized() * 2.4) + Vector3.UP * 2.6


func _physics_process(delta: float) -> void:
	if is_up() or not _can.visible:
		return
	_seconds_flying += delta
	if _seconds_flying > FLY_SECONDS:
		_can.hide()
		return
	_velocity.y -= GRAVITY * delta
	_can.position += _velocity * delta
	if _can.position.y < LYING_HEIGHT and _velocity.y < 0.0:
		_can.position.y = LYING_HEIGHT
		_velocity *= Vector3(0.5, -0.35, 0.5)
	_can.rotate_x(-SPIN * delta * clampf(_velocity.length() / 3.0, 0.0, 1.0))
