class_name CarType
extends Resource
## One model of car in the streets: its measures, colors and how it drives once the player takes it.
## After changing a measure, build the meshes again with traffic/build_cars.gd.

@export var id: StringName = &""
@export var vehicle: VehicleData
## Share of this type in the traffic.
@export var share: float = 1.0
@export var colors: PackedColorArray = [Color(0.6, 0.62, 0.65)]

@export_group("Wheels")
@export var wheel_radius: float = 0.31
@export var wheel_width: float = 0.2
## Distances along the car, the front is negative.
@export var front_axle: float = -1.25
@export var rear_axle: float = 1.22

@export_group("Shape")
## Height of the bottom, the front of the hood and the bottom of the windows.
@export var sill: float = 0.24
@export var nose: float = 0.72
@export var waist: float = 0.9
## Windscreen and rear window, from bottom to top.
@export var windscreen: Vector2 = Vector2(-0.75, -0.15)
@export var rear_window: Vector2 = Vector2(1.85, 1.45)
## The closed part of a van starts here. Without it the car has windows all around.
@export var has_cargo: bool = false
@export var cargo_from: float = 0.0
## How much the cabin gets narrower to the top, per side.
@export var lean: float = 0.14


func get_size() -> Vector3:
	return vehicle.body_size


func get_wheelbase() -> float:
	return rear_axle - front_axle


func get_mesh(part: String) -> ArrayMesh:
	return load("res://traffic/meshes/%s_%s.res" % [id, part])


## Solid hull from just above the road, with slanted lower edges to slide over a kerb.
func create_shape() -> ConvexPolygonShape3D:
	var half := get_size() * 0.5
	var points := PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			points.append(Vector3(x * (half.x - 0.12), 0.02, z * (half.z - 0.3)))
			points.append(Vector3(x * half.x, 0.28, z * half.z))
			points.append(Vector3(x * half.x, waist, z * half.z))
		points.append(Vector3(x * (half.x - lean), get_size().y, windscreen.y))
		points.append(Vector3(x * (half.x - lean), get_size().y, half.z if has_cargo else rear_window.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape
