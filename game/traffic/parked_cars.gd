class_name ParkedCars
extends Node3D
## Parked cars around the player. Every spot always has the same car. They are drawn with one MultiMesh per
## type, and only the nearest have a solid shape.

const CELL: float = 32.0
const FLOATS_PER_CAR: int = 16
const REBUILD_DISTANCE: float = 14.0
const BODY_INTERVAL: float = 0.2
const MAX_NEW_BODIES: int = 8
const PAVEMENT_HEIGHT: float = 0.08
## A taken car comes back to its spot when the player is this far away.
const RETURN_DISTANCE: float = 320.0

var traffic: Traffic
## The solid cars per spot number.
var bodies: Dictionary[int, TrafficCar] = {}

var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
## Instance data per cell, one list per type.
var _buffers: Dictionary[Vector2i, Array] = {}
var _shown: Array[Vector2i] = []
var _taken: Dictionary[int, bool] = {}
var _near: Array[MultiMeshInstance3D] = []
var _far: Array[MultiMeshInstance3D] = []
var _queue: Array[int] = []
var _center: Vector2 = Vector2.INF
var _since_bodies: float = INF
var _total_share: float = 0.0


func setup(owner_traffic: Traffic) -> void:
	traffic = owner_traffic
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for type in traffic.settings.types:
		_total_share += type.share
		_near.append(_create_view(type.get_mesh("parked"), true))
		_far.append(_create_view(type.get_mesh("far"), false))
	var spots := traffic.graph.spots
	for index in range(0, spots.size(), 4):
		var cell := Vector2i(floori(float(spots[index]) * 0.01 / CELL), floori(float(spots[index + 1]) * 0.01 / CELL))
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(index >> 2)


func _create_view(mesh: Mesh, has_shadow: bool) -> MultiMeshInstance3D:
	var view := MultiMeshInstance3D.new()
	view.multimesh = MultiMesh.new()
	view.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	view.multimesh.use_custom_data = true
	view.multimesh.mesh = mesh
	if not has_shadow:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view


func get_car_count() -> int:
	var count := 0
	for view: MultiMeshInstance3D in _near + _far:
		count += view.multimesh.instance_count
	return count


# --- The car of a spot ----------------------------------------------------------------------

func get_spot(number: int) -> Transform3D:
	var spots := traffic.graph.spots
	var first := number * 4
	var height := PAVEMENT_HEIGHT if float(spots[first + 3]) > 0.0 else 0.0
	return Transform3D(Basis(Vector3.UP, float(spots[first + 2]) * 0.001),
			Vector3(float(spots[first]) * 0.01, height, float(spots[first + 1]) * 0.01))


## A number from 0 to 1 that is always the same for a spot.
func _get_chance(number: int, salt: int) -> float:
	var spots := traffic.graph.spots
	var key := Vector3i(int(spots[number * 4]), int(spots[number * 4 + 1]), salt)
	return float(hash(key) & 0xFFFF) / 65536.0


func is_occupied(number: int) -> bool:
	return not _taken.has(number) and _get_chance(number, 1) < traffic.settings.parked_share


func get_type_index(number: int) -> int:
	var choice := _get_chance(number, 2) * _total_share
	var types := traffic.settings.types
	for index in types.size():
		choice -= types[index].share
		if choice < 0.0:
			return index
	return types.size() - 1


func get_paint(number: int) -> Color:
	var colors := traffic.settings.types[get_type_index(number)].colors
	return colors[floori(_get_chance(number, 3) * colors.size())]


## Takes a car away from its spot, because it was stolen or pushed.
func take(number: int) -> void:
	_taken[number] = true
	bodies.erase(number)
	var at := get_spot(number).origin
	_buffers.erase(Vector2i(floori(at.x / CELL), floori(at.z / CELL)))
	_build_view(get_type_index(number))


# --- Updates --------------------------------------------------------------------------------

func update(center: Vector2, ahead: Vector2, delta: float) -> void:
	if not _queue.is_empty():
		_build_view(_queue.pop_back())
	elif center.distance_to(_center) > REBUILD_DISTANCE:
		_start_rebuild(center)
	_since_bodies += delta
	if _since_bodies > BODY_INTERVAL:
		_since_bodies = 0.0
		_update_bodies(center + ahead)


## Shows everything at once, for after a jump over the map.
func rebuild(center: Vector2) -> void:
	_start_rebuild(center)
	while not _queue.is_empty():
		_build_view(_queue.pop_back())
	_since_bodies = INF


func _start_rebuild(center: Vector2) -> void:
	_center = center
	var radius := traffic.settings.parked_radius
	var before := _shown
	_shown = []
	var low := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var high := Vector2i(((center + Vector2.ONE * radius) / CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var cell := Vector2i(x, y)
			if _cells.has(cell) and _get_distance(cell) < radius:
				_shown.append(cell)
				if cell not in before:
					_clear_for_vehicles(cell)
	for cell: Vector2i in _buffers.keys():
		if cell not in _shown:
			_buffers.erase(cell)
	for number: int in _taken.keys():
		var at := get_spot(number).origin
		if Vector2(at.x, at.z).distance_to(center) > RETURN_DISTANCE:
			_taken.erase(number)
	_queue.assign(range(traffic.settings.types.size()))


func _get_distance(cell: Vector2i) -> float:
	var low := Vector2(cell) * CELL
	return _center.distance_to(_center.clamp(low, low + Vector2.ONE * CELL))


## No parked car appears where the player has left a vehicle.
func _clear_for_vehicles(cell: Vector2i) -> void:
	var middle := (Vector2(cell) + Vector2.ONE * 0.5) * CELL
	for vehicle in traffic.vehicles:
		if Vector2(vehicle.global_position.x, vehicle.global_position.z).distance_to(middle) > CELL:
			continue
		for number in _cells[cell]:
			if get_spot(number).origin.distance_to(vehicle.global_position) < 4.5:
				_taken[number] = true
				_buffers.erase(cell)


func _build_view(type: int) -> void:
	var near := PackedFloat32Array()
	var far := PackedFloat32Array()
	for cell in _shown:
		if not _buffers.has(cell):
			_buffers[cell] = _create_buffers(cell)
		if _get_distance(cell) < traffic.settings.parked_near:
			near.append_array(_buffers[cell][type])
		else:
			far.append_array(_buffers[cell][type])
	_fill(_near[type], near)
	_fill(_far[type], far)


func _fill(view: MultiMeshInstance3D, buffer: PackedFloat32Array) -> void:
	var reach := traffic.settings.parked_radius + CELL * 1.5
	view.custom_aabb = AABB(Vector3(_center.x - reach, 0.0, _center.y - reach), Vector3(reach * 2.0, 2.5, reach * 2.0))
	view.multimesh.instance_count = floori(buffer.size() / float(FLOATS_PER_CAR))
	if not buffer.is_empty():
		view.multimesh.buffer = buffer


func _create_buffers(cell: Vector2i) -> Array:
	var lists: Array[PackedFloat32Array] = []
	lists.resize(traffic.settings.types.size())
	for number in _cells[cell]:
		if not is_occupied(number):
			continue
		var at := get_spot(number)
		var x := at.basis.x
		var z := at.basis.z
		var paint := get_paint(number)
		lists[get_type_index(number)].append_array(PackedFloat32Array([
			x.x, 0.0, z.x, at.origin.x, 0.0, 1.0, 0.0, at.origin.y, x.z, 0.0, z.z, at.origin.z, paint.r, paint.g, paint.b, 1.0]))
	return lists


## Gives the nearest cars a solid shape.
func _update_bodies(center: Vector2) -> void:
	var radius := traffic.settings.parked_solid
	var found: Array[Vector2] = []
	var low := Vector2i(((center - Vector2.ONE * radius) / CELL).floor())
	var high := Vector2i(((center + Vector2.ONE * radius) / CELL).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for number: int in _cells.get(Vector2i(x, y), PackedInt32Array()):
				var at := get_spot(number).origin
				var distance := center.distance_to(Vector2(at.x, at.z))
				if distance < radius and is_occupied(number):
					found.append(Vector2(distance, number))
	found.sort()
	var wanted: Dictionary[int, bool] = {}
	for i in mini(found.size(), traffic.settings.max_parked_bodies):
		wanted[int(found[i].y)] = true
	for number: int in bodies.keys():
		if not wanted.has(number):
			traffic.recycle(bodies[number])
			bodies.erase(number)
	var created := 0
	for number in wanted:
		if created >= MAX_NEW_BODIES:
			return
		if not bodies.has(number):
			var car := traffic.create_car(traffic.settings.types[get_type_index(number)], get_paint(number))
			car.start_parked(get_spot(number), number)
			bodies[number] = car
			created += 1


func clear_bodies() -> void:
	for car: TrafficCar in bodies.values():
		traffic.recycle(car)
	bodies.clear()
