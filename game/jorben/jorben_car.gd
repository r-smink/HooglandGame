class_name JorbenCar
extends Node3D
## The car of Jorben. It stands parked near the bar, and after the evening it drives off along a route with a
## cheerful wobble until it is out of sight. Played for laughs: the car touches nobody while it drives.

## The drive is over: the end of the route is reached or the time is up.
signal gone

## Numbers of the drive, see "drive" in jorben_visits.json.
var numbers: Dictionary = {}

var _type: CarType = null
var _mesh: MeshInstance3D = null
var _body: StaticBody3D = null
var _shape: CollisionShape3D = null
var _route: PackedVector3Array = PackedVector3Array()
var _distances: PackedFloat32Array = PackedFloat32Array()
var _is_driving: bool = false
var _is_gone: bool = false
var _waited: float = 0.0
var _elapsed: float = 0.0
var _travelled: float = 0.0
var _speed: float = 0.0
var _spin: float = 0.0


func setup(car_type: CarType, paint: Color) -> void:
	_type = car_type
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mesh"
	_mesh.mesh = car_type.get_mesh("drive")
	_mesh.set_instance_shader_parameter(&"paint", Color(paint, 1.0))
	add_child(_mesh)
	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = PhysicsLayers.VEHICLES
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	_shape.shape = car_type.create_shape()
	_body.add_child(_shape)
	add_child(_body)
	_show_motion(false)


## Stands still at a place, without a driver.
func park(at: Transform3D) -> void:
	_is_driving = false
	_is_gone = false
	_shape.disabled = false
	global_transform = Transform3D(at.basis.orthonormalized(), Vector3(at.origin.x, 0.0, at.origin.z))
	show()
	_show_motion(false)


func is_driving() -> bool:
	return _is_driving


func is_gone() -> bool:
	return _is_gone


## Drives along the points, from the first to the last. With fewer than two points it is gone at once.
func drive(route: PackedVector3Array, drive_numbers: Dictionary) -> void:
	numbers = drive_numbers
	_route = route
	_distances = PackedFloat32Array([0.0])
	for index in range(1, route.size()):
		_distances.append(_distances[-1] + route[index - 1].distance_to(route[index]))
	_is_driving = true
	_is_gone = false
	_waited = 0.0
	_elapsed = 0.0
	_travelled = 0.0
	_speed = 0.0
	# Nobody can be hit: the car passes through.
	_shape.disabled = true
	_show_motion(true)
	if route.size() < 2:
		_finish()


func get_travelled() -> float:
	return _travelled


func get_length() -> float:
	return _distances[-1] if not _distances.is_empty() else 0.0


func _physics_process(delta: float) -> void:
	if _is_driving:
		advance(delta)


## Moves the drive on by a time step. Public so tests can drive without waiting.
func advance(delta: float) -> void:
	if not _is_driving:
		return
	_elapsed += delta
	if _elapsed >= float(numbers.get("max_seconds", 30.0)):
		_finish()
		return
	_waited += delta
	if _waited < float(numbers.get("delay", 0.0)):
		return
	_speed = move_toward(_speed, float(numbers.get("speed", 7.0)), float(numbers.get("acceleration", 2.0)) * delta)
	_travelled += _speed * delta
	_spin = wrapf(_spin - _speed * delta / _type.wheel_radius, -PI, PI)
	if _travelled >= get_length():
		_finish()
		return
	var here := _get_point(_travelled)
	var ahead := _get_point(_travelled + 2.0)
	var along := ahead - here
	if along.length_squared() > 0.0001:
		global_transform = Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.z)), here)
	_show_motion(true)


## A point on the route with the wobble to the side. The wobble grows over the first meters.
func _get_point(distance: float) -> Vector3:
	var at := clampf(distance, 0.0, get_length())
	var index := clampi(_distances.bsearch(at), 1, _route.size() - 1)
	var from := _route[index - 1]
	var to := _route[index]
	var piece := _distances[index] - _distances[index - 1]
	var share := (at - _distances[index - 1]) / piece if piece > 0.0 else 1.0
	var spot := from.lerp(to, share)
	var direction := (to - from).normalized()
	var right := Vector3(-direction.z, 0.0, direction.x)
	var period := maxf(float(numbers.get("wobble_seconds", 2.4)) * float(numbers.get("speed", 7.0)), 1.0)
	var swing := sin(distance / period * TAU) * float(numbers.get("wobble", 0.0)) * clampf(distance / 10.0, 0.0, 1.0)
	return Vector3(spot.x, 0.0, spot.z) + right * swing


func _finish() -> void:
	_is_driving = false
	_is_gone = true
	hide()
	gone.emit()


func _show_motion(has_driver: bool) -> void:
	if _mesh != null:
		_mesh.set_instance_shader_parameter(&"motion", Vector4(_spin, 0.0, 1.0 if has_driver else 0.0, 0.0))
