class_name Traffic
extends Node3D
## Cars that drive and stand near the player, the traffic lights, and what happens when the player takes or hits a car.

## The player drove through a red light, at the stop line.
signal ran_red_light(position: Vector3)

const POPULATION_INTERVAL: float = 0.1
const LANES_INTERVAL: float = 1.0
## A longer step than this is a jump over the map.
const JUMP_DISTANCE: float = 100.0
## After a jump cars may appear in view for a moment, the screen is still dark then.
const FILL_SECONDS: float = 1.5
const FILL_DISTANCE: float = 22.0
const STREET_CAR: PackedScene = preload("res://vehicles/street_car.tscn")
const PROMPT_KEY: String = "PROMPT_STEAL_CAR"
const DOOR_DISTANCE: float = 0.9
const HIT_PAUSE: float = 1.5
const CRASH_REACH: float = 9.0
const CRASH_MIN_SPEED: float = 0.4
const LIGHTS_INTERVAL: float = 0.1
## The lights follow the game clock, and jump to it when they differ more than this many seconds.
const CLOCK_SLACK: float = 4.0
const START_HOUR: float = 9.0
## A light counts for who is at most this far before, past or beside its stop line.
const LIGHT_BEFORE: float = 30.0
const LIGHT_PAST: float = 4.0
const LIGHT_BESIDE: float = 6.0

@export var player: Player
## Vehicles that are not traffic. Cars that the player takes are added to this list, and removed again.
@export var vehicles: Array[RaycastVehicle] = []
@export var settings: TrafficSettings

## Set by main.gd. Without it the ground counts as loaded.
var streamer: WorldStreamer = null
var graph: LaneGraph = null
## Moving cars, also those that stand still after a crash.
var cars: Array[TrafficCar] = []
var stolen: Array[StreetCar] = []
var parked: ParkedCars = null
var lights: SignalLights = null
## Seconds since the start of the game day, the time of the traffic lights.
var light_time: float = 0.0
var random := RandomNumberGenerator.new()
var shape_query := PhysicsShapeQueryParameters3D.new()
var obstacle_mask: int = PhysicsLayers.PLAYER | PhysicsLayers.VEHICLES | PhysicsLayers.CHARACTERS | PhysicsLayers.PROPS
var solid_mask: int = PhysicsLayers.WORLD | obstacle_mask

var _pool: Array[TrafficCar] = []
var _removed: Array[TrafficCar] = []
var _center: Vector2 = Vector2.INF
var _lanes: PackedInt32Array = []
## Added up chance per lane.
var _chances: PackedFloat32Array = []
var _since_lanes: float = INF
var _since_population: float = 0.0
var _fill_left: float = FILL_SECONDS
var _since_hit: float = INF
var _steal_target: TrafficCar = null
var _stolen_count: int = 0
var _since_lights: float = INF
var _last_clock: float = -1.0
## The stop line that the player drives up to, and the distance to it.
var _player_way: LaneGraph.Way = null
var _player_room: float = 0.0

@onready var _door: Interactable = %Door
@onready var _horn: AudioStreamPlayer3D = %Horn


func _ready() -> void:
	if graph == null:
		graph = LaneGraph.load_from()
	random.randomize()
	EventBus.time_changed.connect(_show_night.unbind(1))
	_show_night()
	parked = ParkedCars.new()
	parked.name = "Parked"
	add_child(parked)
	parked.setup(self)
	for item in graph.signals:
		item.setup(settings)
	add_to_group(&"traffic")
	lights = SignalLights.new()
	lights.name = "Lights"
	add_child(lights)
	lights.setup(graph.signals)
	_last_clock = _get_clock()
	light_time = _last_clock
	if streamer != null:
		streamer.chunk_loaded.connect(_on_chunk_loaded)
		lights.hide_props(streamer)
	_door.prompt_key = PROMPT_KEY
	_door.enabled = false
	_door.interacted.connect(_on_door_used)


func _exit_tree() -> void:
	for car in _pool:
		car.free()
	_pool.clear()


func _physics_process(delta: float) -> void:
	_update_lights(delta)
	if player == null or not player.can_process():
		return
	var center := Vector2(player.global_position.x, player.global_position.z)
	if center.distance_to(_center) > JUMP_DISTANCE:
		_start_at(center)
	_center = center
	var velocity := Vector2.ZERO
	if player.is_driving():
		velocity = Vector2(player.vehicle.linear_velocity.x, player.vehicle.linear_velocity.z)

	for car in cars:
		car.update(delta)
	_check_crashes(delta)
	_check_player(delta)
	_remove_marked()
	_update_population(delta)
	parked.update(center, velocity * 0.5, delta)
	_update_door()
	_update_stolen()
	_check_red_light()


func _start_at(center: Vector2) -> void:
	for car in cars:
		recycle(car)
	cars.clear()
	_removed.clear()
	parked.clear_bodies()
	parked.rebuild(center)
	_fill_left = FILL_SECONDS
	_since_lanes = INF


# --- Traffic lights -------------------------------------------------------------------------

## Seconds of the game day on the game clock. Without a clock it is always morning.
func _get_clock() -> float:
	var hour := float(GameState.extra.get("clock", START_HOUR))
	return fposmod(hour, 24.0) / 24.0 * TrafficSignal.DAY_SECONDS


func _update_lights(delta: float) -> void:
	light_time = fposmod(light_time + delta, TrafficSignal.DAY_SECONDS)
	var clock := _get_clock()
	# A clock that stands still is not followed, the lights then keep their own time.
	if clock != _last_clock:
		_last_clock = clock
		var late := fposmod(clock - light_time + TrafficSignal.DAY_SECONDS * 0.5, TrafficSignal.DAY_SECONDS) \
				- TrafficSignal.DAY_SECONDS * 0.5
		if absf(late) > CLOCK_SLACK:
			light_time = clock
	_since_lights += delta
	if _since_lights >= LIGHTS_INTERVAL:
		_since_lights = 0.0
		lights.update(light_time)


func _on_chunk_loaded(_chunk: Vector2i) -> void:
	lights.hide_props(streamer)


## The lane with a traffic light that somebody at a position drives on, in that direction. Null without one.
func find_light_lane(at: Vector3, direction: Vector3) -> LaneGraph.Way:
	var spot := Vector2(at.x, at.z)
	var heading := Vector2(direction.x, direction.z).normalized()
	var reach := LIGHT_BEFORE + 60.0
	var best: LaneGraph.Way = null
	var nearest := LIGHT_BESIDE
	for item in graph.signals:
		if item.at.distance_squared_to(spot) > reach * reach:
			continue
		for id in item.lanes:
			var way := graph.get_way(id)
			var along := way.project(spot)
			if along > way.stop + LIGHT_PAST or along < way.stop - LIGHT_BEFORE:
				continue
			var pose := way.sample(along)
			var beside := spot.distance_to(Vector2(pose.x, pose.y))
			if beside < nearest and heading.dot(Vector2(pose.z, pose.w)) > 0.5:
				best = way
				nearest = beside
	return best


## Whether the traffic light is red for somebody who drives at a position in a direction: from 30 m before
## the stop line until just past it. False where there is no light, and for green and yellow.
func is_red_for(at: Vector3, direction: Vector3) -> bool:
	var way := find_light_lane(at, direction)
	return way != null and way.light.get_light(way.phase, light_time) == TrafficSignal.Light.RED


## Tells when the player drives over a stop line while the light is red.
func _check_red_light() -> void:
	if not player.is_driving():
		_player_way = null
		return
	var vehicle := player.vehicle
	var velocity := vehicle.linear_velocity
	var way := find_light_lane(vehicle.global_position, velocity) if velocity.length_squared() > 1.0 else null
	if way == null:
		_player_way = null
		return
	var room := way.stop - way.project(Vector2(vehicle.global_position.x, vehicle.global_position.z))
	if way == _player_way and _player_room > 0.0 and room <= 0.0 \
			and way.light.get_light(way.phase, light_time) == TrafficSignal.Light.RED:
		var pose := way.sample(way.stop)
		ran_red_light.emit(Vector3(pose.x, 0.0, pose.y))
	_player_way = way
	_player_room = room


# --- Cars -----------------------------------------------------------------------------------

## Cars with a driver switch their lamps on when it gets dark.
func _show_night() -> void:
	var material := load("res://traffic/car_material.tres") as ShaderMaterial
	material.set_shader_parameter(&"night", DayNight.get_lamp_power())


func create_car(type: CarType, paint: Color) -> TrafficCar:
	var car: TrafficCar = _pool.pop_back() if not _pool.is_empty() else TrafficCar.new()
	car.traffic = self
	car.setup(type, paint)
	add_child(car)
	return car


## Puts a car away for later. Does not change the list of cars.
func recycle(car: TrafficCar) -> void:
	car.leave_road()
	if car == _steal_target:
		_steal_target = null
	remove_child(car)
	car.freeze = true
	_pool.append(car)


## Cars call this during their own update.
func remove_later(car: TrafficCar) -> void:
	if car not in _removed:
		_removed.append(car)


func _remove_marked() -> void:
	for car in _removed:
		cars.erase(car)
		recycle(car)
	_removed.clear()


func honk(car: TrafficCar) -> void:
	if _horn.playing:
		return
	_horn.global_position = car.global_position + Vector3.UP
	_horn.pitch_scale = 1.15 - 0.2 * car.type.vehicle.mass / 1500.0
	_horn.play()


## Driving cars within some meters, for people who want to cross or step aside.
func get_cars_near(at: Vector3, distance: float) -> Array[TrafficCar]:
	var found: Array[TrafficCar] = []
	for car in cars:
		if car.global_position.distance_squared_to(at) < distance * distance:
			found.append(car)
	return found


# --- Who drives where -----------------------------------------------------------------------

func _update_population(delta: float) -> void:
	_fill_left -= delta
	_since_lanes += delta
	_since_population += delta
	if _since_population < POPULATION_INTERVAL:
		return
	_since_population = 0.0
	if _since_lanes > LANES_INTERVAL:
		_since_lanes = 0.0
		_find_lanes()
	for car in cars:
		if _is_done(car):
			remove_later(car)
	_remove_marked()
	var wanted := get_wanted_count()
	for attempt in 8 if _fill_left > 0.0 else 3:
		if cars.size() >= wanted:
			return
		_add_car()


func get_wanted_count() -> int:
	return mini(roundi(_chances[-1]), settings.max_cars) if not _chances.is_empty() else 0


func _find_lanes() -> void:
	_lanes = graph.get_lanes_near(_center, settings.radius)
	_chances.clear()
	var total := 0.0
	for id in _lanes:
		var way := graph.get_way(id)
		total += minf(way.length, settings.radius) / 1000.0 * settings.density[way.kind]
		_chances.append(total)


func _is_done(car: TrafficCar) -> bool:
	var distance := car.get_flat_position().distance_to(_center)
	if distance > settings.remove_radius or not _is_ground_ready(car.global_position):
		return true
	return car.state == TrafficCar.State.STOPPED and distance > settings.min_distance and is_hidden(car.global_position)


func _is_ground_ready(at: Vector3) -> bool:
	return streamer == null or streamer.is_ground_ready(at)


## Tries to let one car appear somewhere, not in view.
func _add_car() -> void:
	var way := graph.get_way(_lanes[mini(_chances.bsearch(random.randf() * _chances[-1]), _lanes.size() - 1)])
	if way.length < 10.0:
		return
	var distance := random.randf_range(5.0, way.length - 5.0)
	var pose := way.sample(distance)
	var at := Vector2(pose.x, pose.y)
	var spot := Vector3(at.x, 0.0, at.y)
	var reach := at.distance_to(_center)
	if reach > settings.radius or not _is_ground_ready(spot):
		return
	if _fill_left > 0.0:
		if reach < FILL_DISTANCE:
			return
	elif reach < settings.min_distance or (reach < settings.far_distance and not is_hidden(spot)):
		return
	for car in cars:
		if car.get_flat_position().distance_squared_to(at) < 196.0:
			return
	for vehicle in vehicles:
		if vehicle.global_position.distance_squared_to(spot) < 196.0:
			return
	# Nobody appears right before a light that is not green.
	if way.light != null and distance < way.stop and way.stop - distance < LIGHT_BEFORE \
			and way.light.get_light(way.phase, light_time) != TrafficSignal.Light.GREEN:
		return
	var type := _choose_type()
	var car := create_car(type, type.colors[random.randi_range(0, type.colors.size() - 1)])
	car.start_driving(way, distance)
	cars.append(car)


func _choose_type() -> CarType:
	var shares := PackedFloat32Array()
	for type in settings.types:
		shares.append(type.share)
	return settings.types[random.rand_weighted(shares)]


## Whether the camera cannot see a car at a position, because of its direction or a building.
func is_hidden(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var eye := camera.global_position
	var target := at + Vector3.UP * 1.2
	var ahead := -camera.global_basis.z
	var to := target - eye
	# The corner of a wide screen, with some room for the size of a car.
	var angle := deg_to_rad(camera.fov * 0.5) * 1.75
	if to.angle_to(ahead) > angle + 4.0 / maxf(to.length(), 4.0):
		return true
	var query := PhysicsRayQueryParameters3D.create(eye, target, PhysicsLayers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# --- Crashes --------------------------------------------------------------------------------

## Cars that are about to be hit become real bodies just before it happens, so both feel the crash.
func _check_crashes(delta: float) -> void:
	for vehicle in vehicles:
		if vehicle.freeze or not vehicle.is_inside_tree():
			continue
		_check_crash(vehicle, vehicle.linear_velocity + _get_push(vehicle), delta)
	for car in cars:
		if car.state == TrafficCar.State.LOOSE and car.speed > 1.0:
			_check_crash(car, car.linear_velocity, delta)


## A driver who starts against another car pushes it, also without speed.
static func _get_push(vehicle: RaycastVehicle) -> Vector3:
	if not vehicle.has_driver or vehicle.is_out_of_fuel():
		return Vector3.ZERO
	return vehicle.global_basis.z * (vehicle.brake - vehicle.throttle)


func _check_crash(body: RigidBody3D, velocity: Vector3, delta: float) -> void:
	for car in cars:
		if car != body and car.state != TrafficCar.State.LOOSE and _will_hit(body, velocity, car, delta):
			car.knock()
	if velocity.length() < CRASH_MIN_SPEED:
		return
	for car: TrafficCar in parked.bodies.values():
		if _will_hit(body, velocity, car, delta):
			_free_parked(car)
			car.knock()


## Turns a parked car into one of the moving cars.
func _free_parked(car: TrafficCar) -> void:
	parked.take(car.spot)
	car.spot = -1
	cars.append(car)


static func _will_hit(body: RigidBody3D, velocity: Vector3, car: TrafficCar, delta: float) -> bool:
	var offset := car.global_position - body.global_position
	if offset.length_squared() > CRASH_REACH * CRASH_REACH or absf(offset.y) > 2.0:
		return false
	var closing := (velocity - car.get_velocity()).dot(offset.normalized())
	if closing < CRASH_MIN_SPEED:
		return false
	return are_touching(body, TrafficCar.get_half_size(body), car, TrafficCar.get_half_size(car), 0.08 + closing * delta * 1.5)


## Whether two boxes on the ground are closer than a margin.
static func are_touching(a: Node3D, half_a: Vector2, b: Node3D, half_b: Vector2, margin: float) -> bool:
	var offset := Vector2(b.global_position.x - a.global_position.x, b.global_position.z - a.global_position.z)
	var axes: Array[Vector2] = []
	for body: Node3D in [a, b]:
		axes.append(Vector2(body.global_basis.x.x, body.global_basis.x.z).normalized())
		axes.append(Vector2(body.global_basis.z.x, body.global_basis.z.z).normalized())
	for axis in axes:
		var reach := absf(axis.dot(axes[0])) * half_a.x + absf(axis.dot(axes[1])) * half_a.y \
				+ absf(axis.dot(axes[2])) * half_b.x + absf(axis.dot(axes[3])) * half_b.y
		if absf(axis.dot(offset)) > reach + margin:
			return false
	return true


## A moving car that touches the player on foot hurts and stops.
func _check_player(delta: float) -> void:
	_since_hit += delta
	if player.is_driving() or _since_hit < HIT_PAUSE:
		return
	for car in cars:
		if car.speed < settings.hit_min_speed or absf(car.global_position.y - player.global_position.y) > 1.8:
			continue
		var offset := _center - car.get_flat_position()
		if offset.length_squared() > 25.0 or TrafficCar.get_gap(car, TrafficCar.get_half_size(car), _center) > 0.42:
			continue
		var velocity := car.get_velocity()
		if offset.dot(Vector2(velocity.x, velocity.z)) <= 0.0:
			continue
		_since_hit = 0.0
		EventBus.player_hurt.emit(settings.hit_damage + car.speed * settings.hit_damage_per_speed, &"car")
		player.velocity = velocity * settings.hit_push + Vector3.UP * 2.0
		car.stop_for(HIT_PAUSE * 2.0)
		return


# --- Taking a car ---------------------------------------------------------------------------

## One door for all traffic: it moves to the nearest car that can be taken.
func _update_door() -> void:
	_steal_target = null
	if not player.is_driving():
		var nearest := settings.steal_distance
		for group: Array in [cars, parked.bodies.values()]:
			for car: TrafficCar in group:
				var offset := car.get_flat_position() - _center
				if offset.length_squared() > 25.0 or car.speed > settings.steal_speed or car.global_basis.y.y < 0.7 \
						or absf(car.global_position.y - player.global_position.y) > 1.5:
					continue
				var gap := TrafficCar.get_gap(car, TrafficCar.get_half_size(car), _center)
				if gap < nearest:
					nearest = gap
					_steal_target = car
	_door.enabled = _steal_target != null
	if _steal_target != null:
		# A bit away from the player, so a person or another door that is nearer goes first.
		var to_car := _steal_target.get_flat_position() - _center
		var spot := _center + to_car.normalized() * DOOR_DISTANCE
		_door.global_position = Vector3(spot.x, player.global_position.y + 0.8, spot.y)


func _on_door_used(_user: Player) -> void:
	if _steal_target != null and not player.is_driving():
		steal(_steal_target)


## The player gets in. The car becomes a real vehicle at the same place and speed.
func steal(car: TrafficCar) -> StreetCar:
	var at := car.global_transform
	var velocity := car.get_velocity()
	var had_driver := car.has_driver
	var taken: StreetCar = STREET_CAR.instantiate()
	taken.setup(car.type, car.paint)
	_stolen_count += 1
	taken.name = "StreetCar%d" % _stolen_count
	if car.spot >= 0:
		parked.take(car.spot)
	else:
		cars.erase(car)
	recycle(car)
	_steal_target = null
	_door.enabled = false

	taken.transform = global_transform.affine_inverse() * at
	add_child(taken)
	taken.linear_velocity = velocity
	taken.fuel_liters = taken.data.fuel_capacity * random.randf_range(0.3, 0.8)
	taken.reset_physics_interpolation()
	stolen.append(taken)
	vehicles.append(taken)
	if had_driver:
		var beside := at * Vector3(-taken.data.body_size.x * 0.5 - 0.75, 0.0, 0.0)
		EventBus.driver_left.emit(Vector3(beside.x, 0.0, beside.z), at.basis.get_euler().y)
	player.enter_vehicle(taken)
	while stolen.size() > settings.max_stolen:
		_remove_stolen(_find_oldest())
	return taken


func _find_oldest() -> StreetCar:
	for car in stolen:
		if not car.has_driver:
			return car
	return stolen[0]


func _update_stolen() -> void:
	for car: StreetCar in stolen.duplicate():
		if car.has_driver:
			continue
		var at := Vector2(car.global_position.x, car.global_position.z)
		if at.distance_to(_center) > settings.stolen_radius or car.global_position.y < -20.0:
			_remove_stolen(car)


func _remove_stolen(car: StreetCar) -> void:
	stolen.erase(car)
	vehicles.erase(car)
	EventBus.blip_changed.emit(StringName(car.name), Vector3.INF, Color.WHITE)
	car.queue_free()
