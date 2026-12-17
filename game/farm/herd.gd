class_name Herd
extends Node3D
## A group of cows, sheep or horses in a meadow, drawn as one MultiMesh. Every animal stays in
## its own free circle, so nothing has to be checked while walking. Vehicles cannot hurt them.

enum State { GRAZE, LOOK, WALK, HURRY }

const FLOATS_PER_ANIMAL: int = 16
const GRAZE_ANGLES: Dictionary[StringName, float] = {&"cow": -1.12, &"sheep": -1.0, &"horse": -1.3}
const WALK_ANGLE: float = -0.35
const RADII: Dictionary[StringName, float] = {&"cow": 0.5, &"sheep": 0.38, &"horse": 0.45}
const HEIGHTS: Dictionary[StringName, float] = {&"cow": 1.5, &"sheep": 1.0, &"horse": 1.7}
## Radians of the leg swing per meter.
const STRIDE: float = 4.6
const BODY_DISTANCE: float = 35.0
const PERSONAL_SPACE: float = 2.6
const NOTICE_DISTANCE: float = 3.2


class Animal:
	var home: Vector2
	## Radius of the free circle around home.
	var roam: float
	var at: Vector2
	var yaw: float
	var target: Vector2
	var state: State = State.GRAZE
	var seconds: float = 0.0
	var head: float = 0.0
	var phase: float = 0.0
	var step: float = 0.0
	var coat: float = 0.0
	var size: float = 1.0
	var body: AnimatableBody3D = null


var kind: StringName = &"cow"
var is_own: bool = false
var settings: FarmData
var animals: Array[Animal] = []
## Set by the dairy, this animal stands still.
var held_animal: int = -1

var _center: Vector3 = Vector3.ZERO
var _reach: float = 0.0
var _random := RandomNumberGenerator.new()
var _buffer: PackedFloat32Array = []
var _view: MultiMeshInstance3D = null


static func create(data: Dictionary, farm_settings: FarmData) -> Herd:
	var herd := Herd.new()
	herd.name = data["name"]
	herd.kind = StringName(str(data["kind"]))
	herd.is_own = data["own"]
	herd.settings = farm_settings
	herd.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	herd._random.seed = hash(str(data["name"]))
	var breed := int(data["breed"])
	for spot: Array in data["animals"]:
		var animal := Animal.new()
		animal.home = Vector2(float(spot[0]), float(spot[1]))
		animal.roam = float(spot[2])
		animal.at = animal.home
		animal.target = animal.home
		animal.yaw = herd._random.randf_range(-PI, PI)
		animal.head = GRAZE_ANGLES[herd.kind]
		animal.seconds = herd._random.randf_range(1.0, 12.0)
		animal.size = herd._random.randf_range(0.94, 1.06)
		var red := breed == 1 or (breed == 2 and herd._random.randf() < 0.4)
		animal.coat = herd._random.randf() * 0.99 + (1.0 if red else 0.0)
		herd.animals.append(animal)
		herd._center += Vector3(animal.home.x, 0.0, animal.home.y) / (data["animals"] as Array).size()
	for animal in herd.animals:
		herd._reach = maxf(herd._reach, animal.home.distance_to(Vector2(herd._center.x, herd._center.z)) + animal.roam)
	return herd


func get_distance(at: Vector3) -> float:
	return maxf(Vector2(at.x - _center.x, at.z - _center.z).length() - _reach, 0.0)


func get_animal_position(index: int) -> Vector3:
	return Vector3(animals[index].at.x, 0.0, animals[index].at.y)


## Moves the animals and shows them when the player is close enough.
func update(player_at: Vector3, vehicle: RaycastVehicle, delta: float) -> void:
	var distance := get_distance(player_at)
	if distance > settings.view_distance + 40.0:
		_clear_view()
		return
	if _view == null:
		if distance > settings.view_distance:
			return
		_build_view()
	if distance > settings.herd_active_distance:
		return
	var moving := vehicle if vehicle != null and vehicle.linear_velocity.length() > 0.3 else null
	for index in animals.size():
		_update_animal(index, player_at, vehicle, moving, delta)
	_view.multimesh.buffer = _buffer


func _update_animal(index: int, player_at: Vector3, vehicle: RaycastVehicle, moving: RaycastVehicle, delta: float) -> void:
	var animal := animals[index]
	var player_spot := Vector2(player_at.x, player_at.z)
	var player_distance := animal.at.distance_to(player_spot)
	if vehicle != null and player_distance < 45.0:
		if player_distance < 13.0 and (moving != null or vehicle.throttle > 0.0):
			_step_aside(animal, vehicle)
		if moving != null:
			_hold_back(animal, moving)

	animal.seconds -= delta
	if index == held_animal:
		animal.state = State.LOOK
		animal.seconds = 2.0
	elif animal.state != State.HURRY and vehicle == null and player_distance < NOTICE_DISTANCE:
		animal.state = State.LOOK
		animal.seconds = maxf(animal.seconds, 1.0)
	elif animal.seconds <= 0.0:
		_choose(animal, player_spot)

	var speed := 0.0
	if animal.state == State.WALK or animal.state == State.HURRY:
		speed = _walk(animal, player_spot, delta)
	var wanted: float = GRAZE_ANGLES[kind]
	if animal.state == State.LOOK or animal.state == State.HURRY:
		wanted = 0.12
	elif animal.state == State.WALK:
		wanted = WALK_ANGLE
	animal.head = lerpf(animal.head, wanted, 1.0 - exp(-2.2 * delta))
	animal.step = move_toward(animal.step, minf(speed / 0.5, 1.4), delta * 4.0)
	animal.phase = fmod(animal.phase + speed * STRIDE * delta, TAU)
	_write(index)
	_update_body(animal, player_distance)


func _choose(animal: Animal, player_spot: Vector2) -> void:
	var choice := _random.randf()
	if choice < 0.5:
		animal.state = State.GRAZE
		animal.seconds = _random.randf_range(8.0, 25.0)
	elif choice < 0.65:
		animal.state = State.LOOK
		animal.seconds = _random.randf_range(2.0, 6.0)
	else:
		var spot := animal.home + Vector2.from_angle(_random.randf() * TAU) * animal.roam * sqrt(_random.randf())
		if spot.distance_to(player_spot) < PERSONAL_SPACE or not _is_free(animal, spot):
			animal.seconds = 1.0
			return
		animal.target = spot
		animal.state = State.WALK
		animal.seconds = 30.0


func _is_free(animal: Animal, spot: Vector2) -> bool:
	for other in animals:
		if other != animal and (other.at.distance_to(spot) < PERSONAL_SPACE or other.target.distance_to(spot) < PERSONAL_SPACE):
			return false
	return true


## Returns the speed in m/s.
func _walk(animal: Animal, player_spot: Vector2, delta: float) -> float:
	var way := animal.target - animal.at
	if way.length() < 0.25:
		animal.state = State.GRAZE
		animal.seconds = _random.randf_range(5.0, 20.0)
		return 0.0
	var hurry := animal.state == State.HURRY
	var wanted := atan2(-way.x, -way.y)
	animal.yaw = rotate_toward(animal.yaw, wanted, (3.5 if hurry else 0.9) * delta)
	if absf(angle_difference(animal.yaw, wanted)) > 0.8 and not hurry:
		return 0.15
	var speed := settings.hurry_speed if hurry else settings.walk_speed
	var next := animal.at + way.normalized() * minf(speed * delta, way.length())
	if not hurry and (next.distance_to(player_spot) < 1.4 or _is_blocked(animal, next)):
		animal.seconds = minf(animal.seconds, 0.5)
		return 0.0
	animal.at = next
	return speed


func _is_blocked(animal: Animal, next: Vector2) -> bool:
	for other in animals:
		var distance := other.at.distance_to(next)
		if other != animal and distance < 1.6 and distance < other.at.distance_to(animal.at):
			return true
	return false


## Sends an animal that stands in the way of a vehicle to the side.
func _step_aside(animal: Animal, vehicle: RaycastVehicle) -> void:
	if animal.state == State.HURRY and animal.seconds > 29.0:
		return
	var heading := _get_heading(vehicle)
	var from := Vector2(vehicle.global_position.x, vehicle.global_position.z)
	var offset := animal.at - from
	var side := heading.orthogonal()
	var across := offset.dot(side)
	var lane := vehicle.data.body_size.x * 0.5 + 1.8
	if offset.dot(heading) < -2.0 or absf(across) > lane:
		return
	var best := animal.at
	var best_gain := 0.4
	for direction: float in [signf(across) if across != 0.0 else 1.0, -signf(across) if across != 0.0 else -1.0]:
		var spot := animal.at + side * direction * (lane + 1.5 - across * direction)
		spot = animal.home + (spot - animal.home).limit_length(animal.roam)
		var gain := absf((spot - from).dot(side)) - absf(across)
		if gain > best_gain:
			best = spot
			best_gain = gain + 1.0
	if best != animal.at:
		animal.target = best
		animal.state = State.HURRY
		animal.seconds = 30.0


## Slows the vehicle down, so it always stops in front of the animal.
func _hold_back(animal: Animal, vehicle: RaycastVehicle) -> void:
	var velocity := Vector2(vehicle.linear_velocity.x, vehicle.linear_velocity.z)
	var speed := velocity.length()
	if speed < 0.1:
		return
	var heading := velocity / speed
	var offset := animal.at - Vector2(vehicle.global_position.x, vehicle.global_position.z)
	var ahead := offset.dot(heading)
	if ahead <= 0.0 or absf(offset.cross(heading)) > vehicle.data.body_size.x * 0.5 + 1.0:
		return
	var room := ahead - vehicle.data.body_size.z * 0.5 - 1.6
	var allowed := sqrt(2.0 * settings.vehicle_stop * maxf(room, 0.0))
	if speed > allowed:
		var less := heading * (speed - allowed)
		vehicle.linear_velocity -= Vector3(less.x, 0.0, less.y)


func _get_heading(vehicle: RaycastVehicle) -> Vector2:
	var velocity := Vector2(vehicle.linear_velocity.x, vehicle.linear_velocity.z)
	if velocity.length() > 0.5:
		return velocity.normalized()
	return Vector2(-vehicle.global_basis.z.x, -vehicle.global_basis.z.z).normalized()


## Nearby animals are solid for the player and for vehicles.
func _update_body(animal: Animal, player_distance: float) -> void:
	if player_distance > BODY_DISTANCE:
		if animal.body != null:
			animal.body.queue_free()
			animal.body = null
		return
	if animal.body == null:
		var capsule := CapsuleShape3D.new()
		capsule.radius = RADII[kind]
		capsule.height = 2.1 if kind != &"sheep" else 1.2
		var shape := CollisionShape3D.new()
		shape.shape = capsule
		shape.rotation.x = PI * 0.5
		shape.position.y = HEIGHTS[kind] - RADII[kind]
		animal.body = AnimatableBody3D.new()
		animal.body.sync_to_physics = false
		animal.body.collision_layer = PhysicsLayers.PROPS
		animal.body.collision_mask = 0
		animal.body.add_child(shape)
		animal.body.transform = _get_pose(animal)
		add_child(animal.body)
	else:
		animal.body.transform = _get_pose(animal)


func _get_pose(animal: Animal) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, animal.yaw), Vector3(animal.at.x, 0.0, animal.at.y))


func _write(index: int) -> void:
	var animal := animals[index]
	var c := cos(animal.yaw) * animal.size
	var s := sin(animal.yaw) * animal.size
	var first := index * FLOATS_PER_ANIMAL
	_buffer[first] = c
	_buffer[first + 2] = s
	_buffer[first + 3] = animal.at.x
	_buffer[first + 5] = animal.size
	_buffer[first + 8] = -s
	_buffer[first + 10] = c
	_buffer[first + 11] = animal.at.y
	_buffer[first + 12] = animal.head
	_buffer[first + 13] = animal.phase
	_buffer[first + 14] = animal.step
	_buffer[first + 15] = animal.coat


func _build_view() -> void:
	_buffer.resize(animals.size() * FLOATS_PER_ANIMAL)
	for index in animals.size():
		_write(index)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = load("res://farm/meshes/%s.res" % kind)
	mesh.instance_count = animals.size()
	mesh.buffer = _buffer
	_view = MultiMeshInstance3D.new()
	_view.multimesh = mesh
	# The animals move, so use the area that they can reach.
	_view.custom_aabb = AABB(_center - Vector3(_reach + 2.0, 0.0, _reach + 2.0),
			Vector3(_reach * 2.0 + 4.0, 2.5, _reach * 2.0 + 4.0))
	add_child(_view)


func _clear_view() -> void:
	if _view == null:
		return
	_view.queue_free()
	_view = null
	for animal in animals:
		if animal.body != null:
			animal.body.queue_free()
			animal.body = null
