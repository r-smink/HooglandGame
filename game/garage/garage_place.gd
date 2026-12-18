class_name GaragePlace
extends Resource
## One spray bay in the open air.

## Also the name of its point in WorldPoints and of its mark on the minimap.
@export var id: StringName = &""
## The name on the sign board. A name is not translated.
@export var title: String = ""
## Middle of the bay: x and z.
@export var position: Vector2 = Vector2.ZERO
## A vehicle that drives in looks this way, at the roller door.
@export var yaw_degrees: float = 0.0
## From the middle of the bay to the wall with the roller door.
@export var door_distance: float = 4.5


func get_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), Vector3(position.x, 0.0, position.y))
