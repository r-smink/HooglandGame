class_name RaycastWheel
extends Node3D
## One wheel of a RaycastVehicle. Placed at the top of the suspension travel.
## The first child is the visible wheel.

@export var radius: float = 0.31
@export var is_front: bool = false
## The wheel on the other side of the same axle.
@export var opposite: RaycastWheel

var is_grounded: bool = false
## How far the spring is pressed in, in meters.
var compression: float = 0.0
var contact_point: Vector3 = Vector3.ZERO
var contact_normal: Vector3 = Vector3.UP
var steer_angle: float = 0.0

var _spin: float = 0.0

@onready var _visual: Node3D = get_child(0)


func cast(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, length: float) -> void:
	query.from = global_position
	query.to = query.from - global_basis.y * (length + radius)
	var hit := space.intersect_ray(query)
	is_grounded = not hit.is_empty()
	if is_grounded:
		contact_point = hit["position"]
		contact_normal = hit["normal"]
		compression = length + radius - query.from.distance_to(contact_point)
	else:
		compression = 0.0


func update_visual(length: float, forward_speed: float, locked: bool, delta: float) -> void:
	if not locked:
		_spin = wrapf(_spin - forward_speed / radius * delta, -PI, PI)
	_visual.position.y = -(length - compression)
	_visual.basis = Basis(Vector3.UP, steer_angle) * Basis(Vector3.RIGHT, _spin)
