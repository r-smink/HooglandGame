class_name StreetCar
extends RaycastVehicle
## A car from the traffic that the player has taken. Call setup() before it enters the tree.

## Height of the springs above the wheels, so that the wheels just touch the road at rest.
const SPRING_HEIGHT: float = 0.231

var type: CarType


func setup(car_type: CarType, paint: Color) -> void:
	type = car_type
	data = type.vehicle
	var shape: CollisionShape3D = get_node("Shape")
	shape.shape = _create_shape()
	var body: MeshInstance3D = get_node("Body")
	body.mesh = type.get_mesh("body")
	body.set_instance_shader_parameter(&"paint", Color(paint, 1.0))
	for child in get_node("Wheels").get_children():
		var wheel := child as RaycastWheel
		wheel.radius = type.wheel_radius
		wheel.position = Vector3(
				signf(wheel.position.x) * (data.body_size.x * 0.5 - type.wheel_width * 0.5 - 0.01),
				type.wheel_radius + SPRING_HEIGHT, type.front_axle if wheel.is_front else type.rear_axle)
		(wheel.get_node("Visual") as MeshInstance3D).mesh = type.get_mesh("wheel")
	var door := BoxShape3D.new()
	door.size = Vector3(data.body_size.x + 0.7, 1.6, data.body_size.z * 0.67)
	(get_node("Door/Shape") as CollisionShape3D).shape = door


## The hull, with more room to the road than a car in traffic, for kerbs and ramps.
func _create_shape() -> ConvexPolygonShape3D:
	var shape := type.create_shape()
	var points := shape.points
	for i in points.size():
		points[i].y = maxf(points[i].y, 0.3)
	shape.points = points
	return shape
