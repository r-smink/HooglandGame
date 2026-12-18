class_name TrafficCar
extends RigidBody3D
## A cheap car without real wheels. It follows the lanes, stands parked, or slides away after a crash.
## Traffic calls update(), the car does nothing by itself.

enum State {
	## Follows the lanes as a moving obstacle.
	DRIVING,
	## Only a solid shape, ParkedCars draws it.
	PARKED,
	## Pushed by a crash, moved by the physics engine.
	LOOSE,
	## Stands still after a crash, off its lane.
	STOPPED,
}

## Physics steps between two looks at the road.
const LOOK_STEPS: int = 8
const LOOK_STEP: float = 1.2
const LOOK_MAX: float = 45.0
const PLAN_DISTANCE: float = 70.0
const PASSING_SLOPE: float = 0.65
## Distance to what is in the way. With less room a car cannot steer around it.
const PEOPLE_GAP: float = 3.0
const VEHICLE_GAP: float = 3.5
## Low enough to push a parked car away.
const FRICTION: float = 0.45
const PEOPLE_MARGIN: float = 0.5
const CAR_MARGIN: float = 0.25
## Share of the margin that is left when a car drives around something.
const PASSING_MARGIN: float = 0.2
const REST_SECONDS: float = 1.2
const REST_SPEED: float = 0.25
## Further from its lane a car does not drive on after a crash.
const BACK_DISTANCE: float = 4.5
const GHOST_SECONDS: float = 4.0
const JAM_SECONDS: float = 18.0
## A car stops with its nose this far before the stop line, and has passed the line this far over it.
const STOP_GAP: float = 0.7
const PASSED: float = 1.0

static var _shapes: Dictionary[StringName, ConvexPolygonShape3D] = {}
static var _look_box := BoxShape3D.new()

var type: CarType
## The same name as in RaycastVehicle, for systems that only need the size.
var data: VehicleData:
	get:
		return type.vehicle if type != null else null
var paint: Color
var state: State = State.DRIVING
var has_driver: bool = true
## In m/s along the lane.
var speed: float = 0.0
var half: Vector3 = Vector3.ONE
## Number of the parking spot, or -1.
var spot: int = -1
var traffic: Traffic
var steps: int = 0

## The current lane or link and those that follow. The car is `place` meters along the first.
var route: Array[LaneGraph.Way] = []
var place: float = 0.0

var _before: LaneGraph.Way = null
var _granted: Array[LaneGraph.Way] = []
var _announced: Array[LaneGraph.Way] = []
## Distance to the right of the lane, to pass an obstacle.
var _side: float = 0.0
var _rear_side: float = 0.0
var _side_goal: float = 0.0
var _side_left: float = 0.0
## Place beside the lane after a crash, gets smaller while driving on.
var _slip: Vector2 = Vector2.ZERO
var _slip_yaw: float = 0.0

var _block: Node3D = null
var _block_distance: float = INF
var _block_speed: float = 0.0
var _leader: TrafficCar = null
var _waited: float = 0.0
## Whether the car stops or stands for a traffic light.
var _held: bool = false
var _stuck: float = 0.0
var _idle: float = 0.0
var _since_honk: float = INF
var _since_try: float = 0.0
var _ghost: float = 0.0
var _pause: float = 0.0
var _rest: float = 0.0
var _temper: float = 1.0
var _spin: float = 0.0
var _yaw: float = 0.0

var _mesh: MeshInstance3D
var _collider: CollisionShape3D


func _init() -> void:
	collision_layer = PhysicsLayers.VEHICLES
	collision_mask = (PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.CHARACTERS | PhysicsLayers.PROPS)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.4, 0.0)
	var friction := PhysicsMaterial.new()
	friction.friction = FRICTION
	physics_material_override = friction
	_collider = CollisionShape3D.new()
	add_child(_collider)
	_mesh = MeshInstance3D.new()
	add_child(_mesh)


func setup(new_type: CarType, new_paint: Color) -> void:
	type = new_type
	paint = new_paint
	half = type.get_size() * 0.5
	mass = type.vehicle.mass
	if not _shapes.has(type.id):
		_shapes[type.id] = type.create_shape()
	_collider.shape = _shapes[type.id]
	_mesh.mesh = type.get_mesh("drive")
	_mesh.set_instance_shader_parameter(&"paint", Color(paint, 1.0))


## Puts the car on a lane.
func start_driving(way: LaneGraph.Way, distance: float) -> void:
	_reset()
	state = State.DRIVING
	has_driver = true
	_mesh.show()
	_enter_road(way, distance)
	speed = way.get_limit(distance) * 0.9
	_temper = traffic.random.randf_range(0.86, 1.06)
	steps = traffic.random.randi_range(0, LOOK_STEPS - 1)
	_place_on_road(0.0)
	reset_physics_interpolation()


## Only the shape, the car itself is part of a MultiMesh.
func start_parked(at: Transform3D, number: int) -> void:
	_reset()
	state = State.PARKED
	has_driver = false
	spot = number
	_mesh.hide()
	global_transform = at
	_show_motion(0.0, false)
	reset_physics_interpolation()


func _reset() -> void:
	leave_road()
	freeze = true
	speed = 0.0
	spot = -1
	_side = 0.0
	_rear_side = 0.0
	_side_goal = 0.0
	_slip = Vector2.ZERO
	_slip_yaw = 0.0
	_block = null
	_block_distance = INF
	_stuck = 0.0
	_idle = 0.0
	_waited = 0.0
	_held = false
	_ghost = 0.0
	_pause = 0.0
	_rest = 0.0


func get_velocity() -> Vector3:
	return linear_velocity if state == State.LOOSE else -global_basis.z * speed


func get_flat_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## Free distance on the ground between a position and the outside of a body.
static func get_gap(body: Node3D, half_size: Vector2, at: Vector2) -> float:
	var local := body.global_transform.affine_inverse() * Vector3(at.x, body.global_position.y, at.y)
	return (Vector2(absf(local.x), absf(local.z)) - half_size).max(Vector2.ZERO).length()


## Width and length of a body, halved. People and animals count as round.
static func get_half_size(body: Node3D) -> Vector2:
	if body is TrafficCar:
		var car: TrafficCar = body
		return Vector2(car.half.x, car.half.z)
	if body is RaycastVehicle:
		var vehicle: RaycastVehicle = body
		return Vector2(vehicle.data.body_size.x, vehicle.data.body_size.z) * 0.5
	return Vector2(0.3, 0.3)


func update(delta: float) -> void:
	match state:
		State.DRIVING:
			steps += 1
			_drive(delta)
		State.LOOSE:
			_slide(delta)


# --- Driving --------------------------------------------------------------------------------

func _drive(delta: float) -> void:
	var is_looking := steps % LOOK_STEPS == 0
	if is_looking:
		_plan_route()
		_look()
		_announce()
	elif _block != null:
		_block_distance -= (speed - maxf(_block_speed, 0.0)) * delta

	var wanted := minf(_get_road_speed(), _get_leader_speed())
	wanted = minf(wanted, _get_block_speed())
	wanted = minf(wanted, _get_junction_speed(delta))
	if _side_goal != 0.0 or absf(_side) > 0.3 or _slip.length() > 0.5:
		wanted = minf(wanted, traffic.settings.around_speed)
	_pause -= delta
	if _pause > 0.0:
		wanted = 0.0

	var is_braking := wanted < speed - 0.05 or speed < 0.1
	var rate := traffic.settings.acceleration
	if wanted < speed:
		rate = traffic.settings.braking * 1.4 if speed - wanted < 1.5 else traffic.settings.emergency_braking
	speed = move_toward(speed, wanted, rate * delta)
	_update_patience(delta)
	if speed > 0.0:
		_advance(speed * delta)
		if state != State.DRIVING or route.is_empty():
			return
	_place_on_road(speed * delta)
	_show_motion(speed * delta, is_braking)


func _enter_road(way: LaneGraph.Way, distance: float) -> void:
	route = [way]
	place = distance
	_before = null
	way.cars.append(self)
	_plan_route()


## Takes the car out of all lists of the lanes.
func leave_road() -> void:
	if not route.is_empty():
		route[0].cars.erase(self)
	for way in _granted:
		way.users.erase(self)
	for way in _announced:
		way.coming.erase(self)
	_granted.clear()
	_announced.clear()
	route.clear()
	_leader = null


func _plan_route() -> void:
	var ahead := -place
	for way in route:
		ahead += way.length
	while ahead < PLAN_DISTANCE or route.size() < 3:
		var last := route[-1]
		if last.next.is_empty():
			return
		var next := traffic.graph.get_way(last.next[0] if last.next.size() == 1 else _choose(last))
		route.append(next)
		ahead += next.length


## Larger roads get more traffic.
func _choose(lane: LaneGraph.Way) -> int:
	var total := 0.0
	var chances := PackedFloat32Array()
	for id in lane.next:
		var target := traffic.graph.get_way(traffic.graph.get_way(id).next[0])
		var chance := 1.0 if target.kind > lane.kind else 2.5
		total += chance
		chances.append(total)
	return lane.next[mini(chances.bsearch(traffic.random.randf() * total), lane.next.size() - 1)]


## Moves the car along its route.
func _advance(distance: float) -> void:
	place += distance
	while place > route[0].length:
		if route.size() < 2:
			_plan_route()
			if route.size() < 2:
				traffic.remove_later(self)
				place = route[0].length
				return
		place -= route[0].length
		_before = route.pop_front()
		_before.cars.erase(self)
		route[0].cars.append(self)
	for i in range(_granted.size() - 1, -1, -1):
		var way := _granted[i]
		if way not in route and (place > half.z or way != _before):
			way.users.erase(self)
			_granted.remove_at(i)

	_side = move_toward(_side, _side_goal, distance * PASSING_SLOPE)
	_rear_side = lerpf(_rear_side, _side, 1.0 - exp(-distance / type.get_wheelbase()))
	if _side_goal != 0.0:
		_side_left -= distance
		if _side_left <= 0.0:
			_side_goal = 0.0
	_slip = _slip.move_toward(Vector2.ZERO, distance * 0.35)
	_slip_yaw = move_toward(_slip_yaw, 0.0, distance * 0.15)


## Position on the route, `distance` meters ahead of the car and `side` meters to the right.
func _get_point(distance: float, side: float) -> Vector2:
	var pose := _get_pose(distance)
	return Vector2(pose.x - pose.w * side, pose.y + pose.z * side)


func _get_pose(distance: float) -> Vector4:
	var at := place + distance
	if at < 0.0 and _before != null:
		return _before.sample(_before.length + at)
	for way in route:
		if at <= way.length or way == route[-1]:
			return way.sample(at)
		at -= way.length
	return route[0].sample(at)


func _place_on_road(distance: float) -> void:
	var reach := type.get_wheelbase() * 0.5
	var front_pose := _get_pose(reach)
	var front := Vector2(front_pose.x - front_pose.w * _side, front_pose.y + front_pose.z * _side)
	var rear := _get_point(-reach, _rear_side)
	var along := front - rear
	var yaw := atan2(-along.x, -along.y)
	if distance > 0.0:
		var steer := clampf(angle_difference(yaw, atan2(-front_pose.z, -front_pose.w)) * 1.6, -0.6, 0.6)
		_yaw = lerpf(_yaw, steer, 0.2)
	var middle := (front + rear) * 0.5 + _slip
	global_transform = Transform3D(Basis(Vector3.UP, yaw + _slip_yaw), Vector3(middle.x, 0.0, middle.y))


func _show_motion(distance: float, is_braking: bool) -> void:
	_spin = wrapf(_spin - distance / type.wheel_radius, -PI, PI)
	_mesh.set_instance_shader_parameter(&"motion", Vector4(_spin, _yaw, 1.0 if has_driver else 0.0, 1.0 if is_braking else 0.0))


# --- Speed ----------------------------------------------------------------------------------

## Highest speed that still allows to reach another speed over a distance.
func _get_speed_before(distance: float, next_speed: float) -> float:
	return sqrt(maxf(next_speed * next_speed + 2.0 * traffic.settings.braking * distance, 0.0))


func _get_road_speed() -> float:
	var wanted := route[0].get_limit(place)
	var ahead := route[0].length - place
	for i in range(1, mini(route.size(), 4)):
		wanted = minf(wanted, _get_speed_before(ahead, route[i].limits[0]))
		ahead += route[i].length
	return wanted * _temper


## Keeps distance to the next car on the route.
func _get_leader_speed() -> float:
	_leader = null
	if _ghost > 0.0:
		return INF
	var ahead := -place
	var nearest := INF
	for way in route:
		for car in way.cars:
			var distance := ahead + car.place
			if car != self and distance > 0.0 and distance < nearest:
				nearest = distance
				_leader = car
		if _leader != null:
			break
		ahead += way.length
		if ahead > LOOK_MAX:
			return INF
	if _leader == null:
		return INF
	var room := nearest - half.z - _leader.half.z - traffic.settings.gap - speed * traffic.settings.headway * 0.5
	return _get_speed_before(room, _leader.speed) if room > 0.0 else minf(_leader.speed, maxf(speed + room, 0.0))


func _get_block_speed() -> float:
	if _block == null or not is_instance_valid(_block):
		return INF
	var room := _block_distance - (VEHICLE_GAP if _block is RigidBody3D else PEOPLE_GAP)
	return _get_speed_before(room, maxf(_block_speed, 0.0)) if room > 0.0 else 0.0


# --- Looking ahead --------------------------------------------------------------------------

## How far to the side the car will be after some meters.
func _get_side_at(distance: float) -> float:
	return move_toward(_side, _side_goal, distance * PASSING_SLOPE)


## Finds the first person, animal or vehicle in the way that does not drive on the same route.
func _look() -> void:
	_block = null
	_block_distance = INF
	var reach := clampf(speed * speed / (2.0 * traffic.settings.braking) + speed + 6.0, 9.0, LOOK_MAX)
	var from := _get_point(half.z, _side) + _slip
	var to := _get_point(half.z + reach, _side_goal) + _slip
	var hits := _find_bodies(from, to, half.x * 2.0 + 3.0, traffic.obstacle_mask, 0.5)
	for body in hits:
		# Friends and cows are animated bodies, which are static bodies too.
		if body is StaticBody3D and not body is AnimatableBody3D:
			continue
		var margin := CAR_MARGIN if body is RigidBody3D else PEOPLE_MARGIN
		if _side_goal != 0.0:
			margin *= PASSING_MARGIN
		if body is TrafficCar:
			var car: TrafficCar = body
			if car.state == State.PARKED:
				continue
			if car.state == State.DRIVING and (_ghost > 0.0 or car.route[0] in route):
				continue
		var distance := _get_distance_to(body, half.x + margin, minf(reach, _block_distance))
		if distance < _block_distance:
			_block = body
			_block_distance = distance
	if _block != null:
		_block_speed = _get_body_velocity(_block).dot(-global_basis.z)


static func _get_body_velocity(body: Node3D) -> Vector3:
	if body is TrafficCar:
		return (body as TrafficCar).get_velocity()
	if body is RigidBody3D:
		return (body as RigidBody3D).linear_velocity
	if body is CharacterBody3D:
		return (body as CharacterBody3D).velocity
	return Vector3.ZERO


func _get_distance_to(body: Node3D, width: float, reach: float) -> float:
	var size := get_half_size(body)
	var distance := 0.0
	while distance < reach:
		var at := _get_point(half.z + distance, _get_side_at(distance)) + _slip
		if get_gap(body, size, at) < width:
			return distance
		distance += LOOK_STEP
	return INF


## Bodies in a box on the ground between two positions.
func _find_bodies(from: Vector2, to: Vector2, width: float, mask: int, height: float) -> Array[Node3D]:
	var along := to - from
	var middle := (from + to) * 0.5
	_look_box.size = Vector3(width, 0.9, maxf(along.length(), 0.5))
	var query := traffic.shape_query
	query.shape = _look_box
	query.collision_mask = mask
	query.exclude = [get_rid()]
	query.transform = Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.y)), Vector3(middle.x, height + 0.45, middle.y))
	var bodies: Array[Node3D] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 24):
		bodies.append(hit["collider"] as Node3D)
	return bodies


# --- Junctions ------------------------------------------------------------------------------

## Tells the links on the route that this car comes soon.
func _announce() -> void:
	for way in _announced:
		way.coming.erase(self)
	_announced.clear()
	var ahead := route[0].length - place
	for i in range(1, route.size()):
		if ahead > maxf(speed, 2.0) * traffic.settings.give_way_seconds + half.z + 4.0:
			return
		if route[i].is_link and route[i] not in _granted:
			route[i].coming.append(self)
			_announced.append(route[i])
		ahead += route[i].length


## Seconds until the front of the car reaches a link on its route.
func get_arrival(link: LaneGraph.Way) -> float:
	var ahead := -place - half.z
	for way in route:
		if way == link:
			return maxf(ahead, 0.0) / maxf(speed, 1.5)
		ahead += way.length
	return INF


## Whether the car stands or brakes for a traffic light.
func is_held() -> bool:
	return _held


## Stops before the first traffic light that is not green, and before the first link that is not free yet.
func _get_junction_speed(delta: float) -> float:
	var ahead := -place
	var reach := speed * speed / (2.0 * traffic.settings.braking) + 8.0
	_held = false
	for way in route:
		if way.light != null:
			var line := ahead + way.stop - half.z
			if line > reach + STOP_GAP:
				return INF
			if line > -PASSED and _must_stop(way, line - STOP_GAP):
				_held = true
				return _get_speed_before(line - STOP_GAP, 0.0) if line > STOP_GAP else 0.0
		if way.is_link and way not in _granted and not (way.first.is_empty() and way.crossing.is_empty()):
			var room := ahead - half.z - 0.5
			if room > reach:
				return INF
			if ahead <= 0.0 or (steps % 4 == 0 and _may_enter(way)):
				way.users.append(self)
				_granted.append(way)
				_waited = 0.0
			else:
				if speed < 0.5 and room < 2.0:
					_waited += delta
				return _get_speed_before(room, 0.0) if room > 0.0 else 0.0
		ahead += way.length
		if ahead > maxf(LOOK_MAX, reach + half.z):
			break
	return INF


## Whether the light of a lane tells the car to stop, with `room` meters left to do that.
## Yellow stops who can do that calmly and who would not reach the line before red. Nobody brakes when that
## cannot work any more.
func _must_stop(way: LaneGraph.Way, room: float) -> bool:
	var light := way.light.get_light(way.phase, traffic.light_time)
	if light == TrafficSignal.Light.GREEN:
		return false
	var needed := speed * speed / (2.0 * maxf(room, 0.05))
	if needed <= traffic.settings.yellow_braking or speed < 2.0:
		return true
	if needed > traffic.settings.emergency_braking:
		return false
	if light == TrafficSignal.Light.RED:
		return true
	# A bend at the junction makes the last meters slow.
	var pace := (speed + minf(speed, way.get_limit(way.stop))) * 0.5
	return room / pace > way.light.get_seconds_to_red(way.phase, traffic.light_time) - 0.3


func _may_enter(link: LaneGraph.Way) -> bool:
	var patience := traffic.settings.patience * _temper
	if _waited > patience * 3.0:
		return true
	for group: PackedInt32Array in [link.first, link.crossing]:
		for id in group:
			for car in traffic.graph.get_way(id).users:
				if car != self:
					return false
	if _waited < patience:
		for id in link.first:
			var other := traffic.graph.get_way(id)
			for car in other.coming:
				# Who also waits there does not count for long, who waits for a red light not at all.
				if car != self and not car._held and not (car.speed < 0.5 and _waited > 1.5) \
						and car.get_arrival(other) < traffic.settings.give_way_seconds:
					return false
	# Keep the junction free when there is no room behind it.
	for car in traffic.graph.get_way(link.next[0]).cars:
		if car.speed < 1.0 and car.place < car.half.z + half.z * 2.0 + 1.0:
			return false
	return true


# --- Patience -------------------------------------------------------------------------------

func _update_patience(delta: float) -> void:
	_ghost -= delta
	_since_honk += delta
	_since_try += delta
	if speed > 0.3:
		_idle = 0.0
		if speed > 1.0:
			_stuck = 0.0
		return
	_idle += delta
	if _is_at_a_light():
		_idle = 0.0
	if _idle > JAM_SECONDS and _is_only_traffic():
		_ghost = GHOST_SECONDS
		_idle = 0.0
	if _block == null or not is_instance_valid(_block) or _block_distance > 6.0:
		return
	_stuck += delta
	var settings := traffic.settings
	var is_empty := _is_empty(_block)
	if not is_empty and _stuck > settings.honk_seconds and _since_honk > 4.0 + 3.0 * _temper:
		_since_honk = 0.0
		traffic.honk(self)
	if _block is TrafficCar and (_block as TrafficCar).state == State.DRIVING:
		if _stuck > settings.around_seconds:
			_ghost = GHOST_SECONDS
			_stuck = 0.0
	elif _stuck > (settings.around_empty_seconds if is_empty else settings.around_seconds) and _since_try > 1.0:
		_since_try = 0.0
		_try_around()


## Whether nobody sits in a vehicle.
static func _is_empty(body: Node3D) -> bool:
	if body is RaycastVehicle:
		return not (body as RaycastVehicle).has_driver
	return body is TrafficCar and (body as TrafficCar).state != State.DRIVING


## Whether the car or the queue in front of it waits for a traffic light.
func _is_at_a_light() -> bool:
	var car := self
	for i in 12:
		if car._held:
			return true
		if car._leader == null or not is_instance_valid(car._leader) or car._leader.state != State.DRIVING:
			return false
		car = car._leader
	return false


## Whether a queue only waits for itself, and not for the player or something on the road.
func _is_only_traffic() -> bool:
	var car := self
	for i in 12:
		if car._block != null and not car._block is TrafficCar:
			return false
		if car._leader == null or not is_instance_valid(car._leader):
			return true
		car = car._leader
	return true


## Looks for room on the left and then on the right of what is in the way.
func _try_around() -> void:
	var size := get_half_size(_block)
	var pose := _get_pose(half.z + _block_distance + size.y)
	var offset := Vector2(_block.global_position.x, _block.global_position.z) - Vector2(pose.x, pose.y)
	var right := Vector2(-pose.w, pose.z)
	var turn := absf(Vector2(_block.global_basis.z.x, _block.global_basis.z.z).normalized().dot(right))
	var need := lerpf(size.x, size.y, turn) + half.x + 0.5
	var length := _block_distance + 2.0 * maxf(size.y, size.x) + 2.0
	for direction: float in [-1.0, 1.0]:
		var side := offset.dot(right) + direction * need
		if absf(side) > 5.5:
			continue
		var from := _get_point(half.z + minf(_block_distance, 2.5), side)
		var to := _get_point(half.z + length, side)
		if not _find_bodies(from, to, half.x * 2.0 + 0.2, traffic.solid_mask, 0.35).is_empty():
			continue
		if direction < 0.0 and _is_somebody_coming(to, _get_point(half.z + length + 25.0, side)):
			continue
		_side_goal = side
		_side_left = length + half.z * 2.0
		_block = null
		_block_distance = INF
		_stuck = 0.0
		return


func _is_somebody_coming(from: Vector2, to: Vector2) -> bool:
	for body in _find_bodies(from, to, half.x * 2.0, PhysicsLayers.VEHICLES, 0.35):
		if _get_body_velocity(body).length() > 1.0:
			return true
	return false


func stop_for(seconds: float) -> void:
	_pause = maxf(_pause, seconds)


# --- Crashes --------------------------------------------------------------------------------

## Hands the car to the physics engine.
func knock() -> void:
	if state == State.LOOSE:
		return
	var velocity := get_velocity()
	leave_road()
	state = State.LOOSE
	_rest = 0.0
	_mesh.show()
	_show_motion(0.0, true)
	freeze = false
	linear_velocity = velocity
	angular_velocity = Vector3.ZERO


func _slide(delta: float) -> void:
	speed = linear_velocity.length()
	if global_position.y < -3.0:
		traffic.remove_later(self)
		return
	_rest = _rest + delta if speed < REST_SPEED and angular_velocity.length() < 0.3 else 0.0
	if _rest < REST_SECONDS:
		return
	var at := global_transform
	freeze = true
	speed = 0.0
	state = State.STOPPED
	global_transform = at
	if has_driver and at.basis.y.y > 0.97:
		_drive_on()


## Goes back to the nearest lane when that is close and in the same direction.
func _drive_on() -> void:
	var at := get_flat_position()
	var heading := Vector2(-global_basis.z.x, -global_basis.z.z)
	var best: LaneGraph.Way = null
	var best_place := 0.0
	var best_distance := BACK_DISTANCE
	for id in traffic.graph.get_lanes_near(at, BACK_DISTANCE):
		var way := traffic.graph.get_way(id)
		var along := way.project(at)
		var pose := way.sample(along)
		var distance := at.distance_to(Vector2(pose.x, pose.y))
		if distance < best_distance and heading.dot(Vector2(pose.z, pose.w)) > 0.4:
			best = way
			best_place = along
			best_distance = distance
	if best == null:
		return
	var yaw := global_rotation.y
	_reset()
	state = State.DRIVING
	_enter_road(best, best_place)
	_place_on_road(0.0)
	_slip = at - get_flat_position()
	_slip_yaw = angle_difference(global_rotation.y, yaw)
	_pause = 2.0
	_place_on_road(0.0)
	traffic.honk(self)
