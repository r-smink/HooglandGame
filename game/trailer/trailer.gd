class_name Trailer
extends AnimatableBody3D
## The open flatbed trailer of Jorben: two wheels, a wooden bed with a folded ramp at the back, an A-shaped drawbar
## with a coupling head. Built from boxes and cylinders, numbers in TrailerData.
##
## It is a kinematic body that follows the tow ball of a car: every physics step the axle is pulled after the ball at
## a fixed distance (a pivot at the ball, like a real trailer), and the wheels stand on the ground found by two rays.
## Nothing pushes back on the car except a small drag, so the trailer can never flip, lift or shake the car.
## Things on the bed (scooters, the bike, the broken scooter) are taken out of the physics and put on their spot
## every step. Trailer space: the origin is on the ground below the middle of the axle, forward (-Z) is the drawbar.

## Something left the bed without unload(): it was moved by its owner, ridden away or deleted.
signal cargo_released(thing: Node3D)

const DATA: TrailerData = preload("res://trailer/data/trailer.tres")
const HITCH_PROMPT: String = "PROMPT_TRAILER_HITCH"
const UNHITCH_PROMPT: String = "PROMPT_TRAILER_UNHITCH"
const LOAD_PROMPT: String = "PROMPT_TRAILER_LOAD"
const UNLOAD_PROMPT: String = "PROMPT_TRAILER_UNLOAD"
## Room an unloaded thing needs beside the trailer: width, height and length.
const UNLOAD_SIZE := Vector3(0.8, 1.0, 2.0)
## Below this speed in m/s a reversing car counts as standing still.
const REVERSE_SPEED: float = 0.1
## Everything on the bed of any trailer is in this group, so its owner can leave it alone and keep it.
const CARGO_GROUP: StringName = &"trailer_cargo"

var data: TrailerData = DATA
## The car or tractor that pulls the trailer, or null.
var tow_vehicle: RaycastVehicle = null
## What stands on each slot of data.slots, or null.
var cargo: Array[Node3D] = []

var hitch_zone: Interactable = null
var load_zone: Interactable = null
## One per slot, on while something stands there.
var slot_zones: Array[Interactable] = []

## Where the last step put every thing on the bed, to see when somebody else moved it.
var _held: Array[Transform3D] = []
## The middle of the axle on the ground. Only x and z are used, the height comes from the rays.
var _axle := Vector3.ZERO
var _heading := Vector3.FORWARD
var _ground_left: float = 0.0
var _ground_right: float = 0.0
var _ground_coupling: float = 0.0
var _has_ground: bool = false
var _is_placed: bool = false
var _last_ball := Vector3.ZERO
var _wheels: Array[Node3D] = []
var _spin: float = 0.0
var _materials: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	sync_to_physics = false
	collision_layer = PhysicsLayers.VEHICLES
	collision_mask = 0
	process_physics_priority = 10
	cargo.resize(data.slots.size())
	_held.resize(data.slots.size())
	_build_look()
	_build_collision()
	_build_zones()
	place(Transform3D(Basis.looking_at(_heading), _axle) if _is_placed else global_transform)


# --- Standing and towing ---------------------------------------------------------------------

## Stands the trailer at a spot on the ground, unhitched. Waits in the air until the ground is there.
func place(where: Transform3D) -> void:
	_is_placed = true
	_axle = where.origin
	_heading = _flat(-where.basis.z, Vector3.FORWARD)
	_has_ground = false
	if is_inside_tree():
		global_transform = Transform3D(Basis.looking_at(_heading), where.origin)
		_stand()
		reset_physics_interpolation()
		_hold_cargo()
		for index in cargo.size():
			if cargo[index] != null:
				cargo[index].reset_physics_interpolation()


func is_hitched() -> bool:
	return tow_vehicle != null


func has_ground() -> bool:
	return _has_ground


## The coupling head, in the world.
func get_coupling() -> Vector3:
	return global_transform * Vector3(0, data.coupling_height, -data.hitch_length)


## The tow ball of a vehicle: just behind the middle of its rear, at the height of the coupling.
func get_tow_ball(vehicle: RaycastVehicle) -> Vector3:
	return vehicle.global_transform * Vector3(0, data.coupling_height, vehicle.data.body_size.z * 0.5 + data.hitch_gap)


## True when a vehicle can be hitched now: a car or the tractor, standing nearly still with its tow ball at the
## coupling head and pointing away from the trailer.
func can_hitch(vehicle: RaycastVehicle) -> bool:
	if vehicle == null or not is_instance_valid(vehicle) or is_hitched() or vehicle.freeze:
		return false
	if not data.tow_types.has(vehicle.data.type_id) or vehicle.linear_velocity.length() > data.hitch_max_speed:
		return false
	var ball := get_tow_ball(vehicle)
	if ball.distance_to(get_coupling()) > data.hitch_reach:
		return false
	var facing := _flat(-vehicle.global_basis.z, Vector3.ZERO)
	return facing != Vector3.ZERO and rad_to_deg(facing.angle_to(_heading)) < data.hitch_max_angle


func hitch(vehicle: RaycastVehicle) -> void:
	if is_hitched():
		unhitch()
	tow_vehicle = vehicle
	add_collision_exception_with(vehicle)
	vehicle.add_collision_exception_with(self)
	_last_ball = get_tow_ball(vehicle)
	_follow(_last_ball, 0.0, true)


func unhitch() -> void:
	if tow_vehicle != null and is_instance_valid(tow_vehicle):
		remove_collision_exception_with(tow_vehicle)
		tow_vehicle.remove_collision_exception_with(self)
	tow_vehicle = null
	_stand()


func _physics_process(delta: float) -> void:
	if tow_vehicle != null and not is_instance_valid(tow_vehicle):
		tow_vehicle = null
		_stand()
	if tow_vehicle != null:
		_tow(delta)
	elif not _has_ground:
		_stand()
	_hold_cargo()


func _tow(delta: float) -> void:
	var car := tow_vehicle
	var ball := get_tow_ball(car)
	# The car moves after this step: put the trailer where the ball will be, not where it was.
	var center := car.global_transform * car.center_of_mass
	ball += (car.linear_velocity + car.angular_velocity.cross(ball - center)) * delta
	_follow(ball, delta, false)
	var flat_velocity := Vector3(car.linear_velocity.x, 0, car.linear_velocity.z)
	car.apply_central_force(-flat_velocity * data.drag_per_speed)


## Pulls the axle after the tow ball at the length of the drawbar, and stands the wheels on the ground.
func _follow(ball: Vector3, delta: float, is_snap: bool) -> void:
	var car_forward := _flat(-tow_vehicle.global_basis.z, _heading)
	var pull := Vector3(ball.x - _axle.x, 0, ball.z - _axle.z)
	var direction := pull.normalized()
	if pull.length() < 0.1 or pull.length() > data.hitch_length + data.jump_distance:
		# The car was put somewhere else: the trailer jumps straight behind it.
		direction = car_forward
	elif not is_snap and tow_vehicle.get_forward_speed() < -REVERSE_SPEED:
		# Reversing is simplified: the trailer is pushed straight and turns slowly after the car.
		var moved := Vector2(ball.x - _last_ball.x, ball.z - _last_ball.z).length()
		direction = _heading.slerp(car_forward, clampf(moved / data.hitch_length, 0.0, 1.0)).normalized()
	var bend := direction.signed_angle_to(car_forward, Vector3.UP)
	var limit := deg_to_rad(data.max_bend_degrees)
	if absf(bend) > limit:
		direction = car_forward.rotated(Vector3.UP, -signf(bend) * limit)
	var travelled := Vector2(ball.x - _last_ball.x, ball.z - _last_ball.z).length()
	_spin = wrapf(_spin - travelled / data.wheel_radius * signf(tow_vehicle.get_forward_speed()), -PI, PI)
	_last_ball = ball
	_axle = Vector3(ball.x, 0, ball.z) - direction * data.hitch_length
	_heading = direction
	_sample_ground(ball.y, 0.0 if is_snap else delta)
	global_transform = _get_pose(ball)
	for wheel in _wheels:
		wheel.rotation.x = _spin


## Unhitched: the coupling head rests on its stand.
func _stand() -> void:
	if not is_inside_tree():
		return
	var coupling := _axle + _heading * data.hitch_length
	var found := _find_ground(Vector3(coupling.x, _axle.y, coupling.z))
	_sample_ground(_axle.y, 0.0)
	if not found.is_finite() or not _has_ground:
		_has_ground = false
		return
	_ground_coupling = found.y
	global_transform = _get_pose(Vector3(coupling.x, found.y + data.coupling_height, coupling.z))


## Height of the ground below both wheels. With a delta above zero it follows a change smoothly.
func _sample_ground(around: float, delta: float) -> void:
	var side := _heading.cross(Vector3.UP) * data.wheel_track * 0.5
	var left := _find_ground(Vector3(_axle.x, around, _axle.z) - side)
	var right := _find_ground(Vector3(_axle.x, around, _axle.z) + side)
	if not left.is_finite() and not right.is_finite():
		return
	if not left.is_finite():
		left = right
	if not right.is_finite():
		right = left
	var share := 1.0 if delta <= 0.0 or not _has_ground else 1.0 - exp(-data.ground_follow * delta)
	_ground_left = lerpf(_ground_left, left.y, share)
	_ground_right = lerpf(_ground_right, right.y, share)
	_axle.y = (_ground_left + _ground_right) * 0.5
	_has_ground = true


## The whole trailer from the middle of the axle on the ground and the coupling head.
func _get_pose(coupling: Vector3) -> Transform3D:
	var axle := Vector3(_axle.x, _axle.y + data.wheel_radius, _axle.z)
	var forward := coupling - axle
	if Vector2(forward.x, forward.z).length() < 0.01:
		forward = _heading
	var z := -forward.normalized()
	var right := _heading.cross(Vector3.UP) * data.wheel_track + Vector3.UP * (_ground_right - _ground_left)
	var y := z.cross(right.normalized()).normalized()
	var x := y.cross(z).normalized()
	# The line from the axle to the coupling head is not level in trailer space.
	var tilt := atan2(data.coupling_height - data.wheel_radius, data.hitch_length)
	var pose := Basis(x, y, z) * Basis(Vector3.RIGHT, -tilt)
	return Transform3D(pose, axle - pose.y * data.wheel_radius)


# --- Cargo -----------------------------------------------------------------------------------

func get_free_slot() -> int:
	for index in cargo.size():
		if cargo[index] == null:
			return index
	return -1


func has_cargo(thing: Node3D) -> bool:
	return cargo.has(thing)


func count_cargo() -> int:
	return cargo.size() - cargo.count(null)


## The middle of the bed, in the world.
func get_bed_center() -> Vector3:
	return global_transform * Vector3(0, data.bed_height, data.bed_center_z)


## The spot of a slot on top of the bed, in the world.
func get_slot_place(slot: int) -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, data.slots[slot] + Vector3.UP * data.bed_height)


## Puts a scooter, the bike or the broken scooter on the bed. It leaves the physics until it is unloaded.
func load_thing(thing: Node3D, slot: int = -1) -> bool:
	if thing == null or has_cargo(thing):
		return false
	if slot < 0 or slot >= cargo.size() or cargo[slot] != null:
		slot = get_free_slot()
	if slot < 0:
		return false
	var vehicle := thing as RaycastVehicle
	if vehicle != null:
		vehicle.release_controls()
		vehicle.freeze = false
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
	thing.process_mode = Node.PROCESS_MODE_DISABLED
	cargo[slot] = thing
	thing.add_to_group(CARGO_GROUP)
	_put_on_slot(slot)
	thing.reset_physics_interpolation()
	return true


## Takes a thing off the bed and puts it on the ground beside the trailer. False when there is no room.
func unload(slot: int) -> bool:
	var thing := cargo[slot]
	if thing == null:
		return false
	var spot := find_unload_place(slot)
	if not spot.origin.is_finite():
		return false
	cargo[slot] = null
	thing.process_mode = Node.PROCESS_MODE_INHERIT
	thing.remove_from_group(CARGO_GROUP)
	var vehicle := thing as RaycastVehicle
	if vehicle != null:
		vehicle.teleport(spot.translated(Vector3.UP * 0.25))
		vehicle.freeze = false
	else:
		thing.global_transform = spot
		thing.reset_physics_interpolation()
	return true


## A free spot on the ground beside the bed for the thing on a slot, or an origin of INF.
func find_unload_place(slot: int) -> Transform3D:
	var side := -1.0 if data.slots[slot].x < 0.0 else 1.0
	var out := data.bed_size.x * 0.5 + data.unload_gap
	var back := data.bed_center_z + data.bed_size.z * 0.5 + UNLOAD_SIZE.z * 0.5 + 0.4
	var turn := Basis.looking_at(_heading)
	for local: Vector3 in [Vector3(side * out, 0, data.slots[slot].z), Vector3(-side * out, 0, data.slots[slot].z),
			Vector3(0, 0, back)]:
		var at := global_transform * local
		var ground := _find_ground(at)
		if ground.is_finite() and _is_free(Transform3D(turn, ground)):
			return Transform3D(turn, ground)
	return Transform3D(Basis.IDENTITY, Vector3.INF)


## The slot of the thing on the bed nearest to a position, or -1.
func get_nearest_slot(at: Vector3) -> int:
	var best := -1
	var best_distance := INF
	for index in cargo.size():
		if cargo[index] == null:
			continue
		var distance := get_slot_place(index).origin.distance_to(at)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best


## Keeps everything on its slot. Something that another system moved away, or that is gone, is let go.
func _hold_cargo() -> void:
	for index in cargo.size():
		var value: Variant = cargo[index]
		if value == null:
			continue
		if not is_instance_valid(value):
			cargo[index] = null
			continue
		var thing: Node3D = value
		var vehicle := thing as RaycastVehicle
		var moved := Vector2(thing.global_position.x - _held[index].origin.x,
				thing.global_position.z - _held[index].origin.z).length()
		if not thing.is_inside_tree() or moved > data.release_distance or (vehicle != null and vehicle.has_driver):
			cargo[index] = null
			thing.process_mode = Node.PROCESS_MODE_INHERIT
			thing.remove_from_group(CARGO_GROUP)
			cargo_released.emit(thing)
			continue
		if thing.process_mode != Node.PROCESS_MODE_DISABLED:
			thing.process_mode = Node.PROCESS_MODE_DISABLED
		if vehicle != null and vehicle.freeze:
			vehicle.freeze = false
		_put_on_slot(index)


## True when the thing stands on the bed of a trailer.
static func is_cargo(thing: Node) -> bool:
	return is_instance_valid(thing) and thing.is_in_group(CARGO_GROUP)


func _put_on_slot(slot: int) -> void:
	var spot := get_slot_place(slot)
	cargo[slot].global_transform = spot
	_held[slot] = spot


# --- Shared ----------------------------------------------------------------------------------

## The ground below a position, or INF when the world is not loaded there.
func _find_ground(at: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _is_free(spot: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = UNLOAD_SIZE
	query.shape = box
	query.transform = spot.translated(Vector3.UP * (UNLOAD_SIZE.y * 0.5 + 0.2))
	# Not on the player either.
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.PLAYER | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _flat(direction: Vector3, fallback: Vector3) -> Vector3:
	var flat := Vector3(direction.x, 0, direction.z)
	return flat.normalized() if flat.length() > 0.001 else fallback


# --- Look --------------------------------------------------------------------------------------

func _build_look() -> void:
	var bed := data.bed_size
	var top := data.bed_height
	var front := data.bed_center_z - bed.z * 0.5
	var back := data.bed_center_z + bed.z * 0.5
	var steel := data.paint
	var dark := Color(0.08, 0.08, 0.09)
	_add_box("Bed", Vector3(0, top - bed.y * 0.5, data.bed_center_z), bed, data.wood)
	# Frame around the bed and low rails on both sides and the front.
	var rail := 0.06
	for side: float in [-1.0, 1.0]:
		_add_box("Rail", Vector3(side * (bed.x * 0.5 + rail * 0.5), top - 0.02, data.bed_center_z),
				Vector3(rail, 0.16, bed.z), steel)
	_add_box("FrontRail", Vector3(0, top + 0.12, front + rail * 0.5), Vector3(bed.x + rail * 2.0, 0.3, rail), steel)
	# The ramp at the back, folded up: two wooden strips on a hinge.
	for side: float in [-1.0, 1.0]:
		_add_box("Ramp", Vector3(side * bed.x * 0.27, top + 0.32, back - 0.03), Vector3(0.34, 0.64, 0.05), data.wood)
	_add_box("RampHinge", Vector3(0, top + 0.02, back - 0.03), Vector3(bed.x, 0.05, 0.06), steel)
	for side: float in [-1.0, 1.0]:
		_add_box("Lamp", Vector3(side * (bed.x * 0.5 - 0.1), top - 0.1, back + 0.02), Vector3(0.14, 0.07, 0.04),
				Color(0.75, 0.05, 0.04))
	# Axle, wheels and mudguards.
	var radius := data.wheel_radius
	_add_box("Axle", Vector3(0, radius, 0), Vector3(data.wheel_track, 0.07, 0.07), dark)
	for side: float in [-1.0, 1.0]:
		var hub := Node3D.new()
		hub.name = "Wheel"
		hub.position = Vector3(side * data.wheel_track * 0.5, radius, 0)
		add_child(hub)
		_wheels.append(hub)
		var tire := _add_cylinder(hub, Vector3.ZERO, radius, 0.18, dark)
		tire.rotation.z = PI / 2.0
		var rim := _add_box("Rim", Vector3.ZERO, Vector3(0.19, radius * 1.1, 0.08), Color(0.7, 0.7, 0.72))
		rim.reparent(hub, false)
		_add_box("Mudguard", Vector3(side * data.wheel_track * 0.5, radius * 2.0 + 0.06, 0),
				Vector3(0.26, 0.04, radius * 2.4), steel)
	# The drawbar from the corners of the bed to the coupling head, which rests on a small stand.
	var coupling := Vector3(0, data.coupling_height, -data.hitch_length)
	for side: float in [-1.0, 1.0]:
		_add_beam(Vector3(side * bed.x * 0.4, top - 0.12, front + 0.05), coupling + Vector3(0, 0, 0.12), 0.08, steel)
	_add_box("Coupling", coupling + Vector3(0, 0.03, 0), Vector3(0.13, 0.11, 0.3), dark)
	_add_cylinder(self, coupling + Vector3(0, -data.coupling_height * 0.5, 0.35), 0.035, data.coupling_height,
			steel)


func _build_collision() -> void:
	var bed := data.bed_size
	_add_shape(Vector3(0, data.bed_height - 0.1, data.bed_center_z), Vector3(bed.x + 0.12, 0.26, bed.z))
	var front := data.bed_center_z - bed.z * 0.5
	var length := data.hitch_length + front
	_add_shape(Vector3(0, data.coupling_height + 0.02, -data.hitch_length + length * 0.5),
			Vector3(0.3, 0.15, absf(length)))


## E at the coupling head, E behind the bed to load, and E beside a slot to unload what stands there.
func _build_zones() -> void:
	hitch_zone = _add_zone("HitchZone", Vector3(0, 0.8, -data.hitch_length), Vector3(2.2, 1.8, 2.2))
	hitch_zone.prompt_key = HITCH_PROMPT
	var bed := data.bed_size
	var back := data.bed_center_z + bed.z * 0.5
	load_zone = _add_zone("LoadZone", Vector3(0, 0.9, back), Vector3(bed.x + 3.4, 2.0, bed.z * 2.0))
	load_zone.prompt_key = LOAD_PROMPT
	for slot in data.slots.size():
		var zone := _add_zone("SlotZone%d" % slot, data.slots[slot] + Vector3.UP * 0.9, Vector3(1.4, 2.0, bed.z))
		zone.prompt_key = UNLOAD_PROMPT
		slot_zones.append(zone)


func _add_zone(zone_name: String, at: Vector3, size: Vector3) -> Interactable:
	var zone := Interactable.new()
	zone.name = zone_name
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	zone.enabled = false
	zone.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	add_child(zone)
	return zone


func _add_shape(at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	add_child(shape)


func _add_box(node_name: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = box
	instance.position = at
	add_child(instance)
	return instance


func _add_beam(from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var beam := _add_box("Drawbar", (from + to) * 0.5, Vector3(thickness, thickness, from.distance_to(to)), color)
	beam.basis = Basis.looking_at(to - from)


func _add_cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 14
	cylinder.rings = 1
	cylinder.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = cylinder
	instance.position = at
	parent.add_child(instance)
	return instance


func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.75
		_materials[color] = material
	return _materials[color]
