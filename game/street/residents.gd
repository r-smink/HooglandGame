class_name Residents
extends Node3D
## Fills the streets around the player with residents. They come from a pool, out of sight of the camera.

const RESIDENT: PackedScene = preload("res://street/resident.tscn")
const UPDATE_INTERVAL: float = 0.5
const CHAT_INTERVAL: float = 0.6
const GREET_INTERVAL: float = 0.1
const GREET_DISTANCE: float = 2.0
## Nobody is greeted this close to the goal of a mission or to something else to use.
const GOAL_DISTANCE: float = 7.0
const OTHER_DISTANCE: float = 2.6
const VEHICLE_DISTANCE: float = 110.0
const MAX_VEHICLES: int = 48
## Residents look for vehicles in turns, once in this many steps.
const TURNS: int = 3
const SHADOW_DISTANCE: float = 22.0
## Up to the first distance the limbs move in every step, up to the second in every second step and so on.
const DETAIL_DISTANCES: Array[float] = [16.0, 32.0, 55.0]
const DETAIL_STEPS: Array[int] = [1, 2, 4, 6]
const HIDDEN_STEPS: int = 8
## A jump of the player over this distance is a teleport. Then the street fills up at once.
const TELEPORT_DISTANCE: float = 40.0
const FILL_SECONDS: float = 3.0
const FILL_DISTANCE: float = 8.0
const INDOOR_HEIGHT: float = 100.0
const SPACE_BETWEEN: float = 5.0
## Share of the spots at the far edge that is passed over, so most people walk close by.
const FAR_REFUSAL: float = 0.85
const DRIVER_SECONDS: float = 3.6
## The police asks this group who saw a crime.
const WITNESS_GROUP: StringName = &"witnesses"
const WITNESS_MIN_DISTANCE: float = 0.6
const GREET_LINES: Array[String] = ["RESIDENT_HELLO_1", "RESIDENT_HELLO_2", "RESIDENT_HELLO_3", "RESIDENT_HELLO_4",
	"RESIDENT_HELLO_5", "RESIDENT_HELLO_6", "RESIDENT_HELLO_7", "RESIDENT_HELLO_8", "RESIDENT_HELLO_9", "RESIDENT_HELLO_10"]
const DRIVER_LINES: Array[String] = ["RESIDENT_DRIVER_1", "RESIDENT_DRIVER_2", "RESIDENT_DRIVER_3", "RESIDENT_DRIVER_4"]

static var _village: WalkNetwork = null

@export var player: Player
@export var data: ResidentData

## The village, unless a test sets its own network before this enters the tree.
var network: WalkNetwork = null
## The same seed gives the same people.
var crowd_seed: int = 3828

var _random := RandomNumberGenerator.new()
var _pool: Array[Resident] = []
var _active: Array[Resident] = []
var _made: int = 0
var _spots: PackedInt32Array = []
var _wanted: int = 0
var _step: int = 0
var _since_update: float = INF
var _since_chat: float = 0.0
var _since_greet: float = 0.0
var _fill_left: float = FILL_SECONDS
var _last_player_at: Vector3 = Vector3.INF
var _goal: Vector3 = Vector3.INF
var _vehicles: Array[StreetVehicle] = []
var _greet_target: Resident = null
var _next_line: int = 0
var _camera: Camera3D = null
var _frustum: Array[Plane] = []

@onready var _greeting: Interactable = $Greeting


func _ready() -> void:
	_random.seed = crowd_seed
	add_to_group(WITNESS_GROUP)
	if network == null:
		if _village == null:
			_village = WalkNetwork.load_from()
		network = _village
	_greeting.interacted.connect(_on_greeted)
	EventBus.driver_left.connect(_on_driver_left)
	EventBus.blip_changed.connect(_on_blip_changed)
	EventBus.player_entered_vehicle.connect(_add_vehicle)


func get_active() -> Array[Resident]:
	return _active


func get_wanted_count() -> int:
	return _wanted


## Whether somebody on the street can see a place. Who lies on the ground or stands on that very spot sees nothing.
func has_witness(at: Vector3, distance: float) -> bool:
	var space := get_world_3d().direct_space_state
	for resident in _active:
		var offset := resident.global_position.distance_to(at)
		if offset > distance or offset < WITNESS_MIN_DISTANCE or resident.is_down():
			continue
		var query := PhysicsRayQueryParameters3D.create(
				resident.global_position + Vector3.UP * 1.6, at + Vector3.UP * 1.1, PhysicsLayers.WORLD)
		if space.intersect_ray(query).is_empty():
			return true
	return false


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var center := player.global_position
	if not _last_player_at.is_finite() or center.distance_to(_last_player_at) > TELEPORT_DISTANCE:
		for i in range(_active.size() - 1, -1, -1):
			_retire(i)
		_fill_left = FILL_SECONDS
		_since_update = INF
	_last_player_at = center
	_fill_left -= delta
	_step += 1
	_camera = get_viewport().get_camera_3d()
	if _camera != null:
		_frustum = _camera.get_frustum()
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		_since_update = 0.0
		_update_crowd(center)
	for i in data.max_created_per_step:
		if _active.size() < _wanted:
			_try_to_add(center)
	_update_vehicles(delta)
	_move_all(center, delta)
	_since_chat += delta
	if _since_chat >= CHAT_INTERVAL:
		_since_chat = 0.0
		_start_chats()
	_since_greet += delta
	if _since_greet >= GREET_INTERVAL:
		_since_greet = 0.0
		_update_greeting()


func _move_all(center: Vector3, delta: float) -> void:
	for i in _active.size():
		var resident := _active[i]
		if (_step + i) % TURNS == 0:
			resident.is_on_screen = _is_in_view(resident.global_position)
			var distance := resident.global_position.distance_to(center)
			resident.set_detail(distance, distance < SHADOW_DISTANCE)
			resident.notice_player()
			if not _vehicles.is_empty():
				resident.wait_for_traffic(_vehicles, delta * TURNS)
				resident.watch_vehicles(_vehicles, delta * TURNS)
		resident.step(delta)
		if (_step + i) % _get_detail_steps(resident) == 0:
			resident.animate()


func _get_detail_steps(resident: Resident) -> int:
	if not resident.is_on_screen and resident.player_distance > DETAIL_DISTANCES[0]:
		return HIDDEN_STEPS
	for i in DETAIL_DISTANCES.size():
		if resident.player_distance < DETAIL_DISTANCES[i]:
			return DETAIL_STEPS[i]
	return DETAIL_STEPS[-1]


# --- Who is there ---------------------------------------------------------------------------

func _update_crowd(center: Vector3) -> void:
	_spots = network.get_points_near(center, data.appear_max)
	_wanted = 0
	if center.y < INDOOR_HEIGHT:
		_wanted = _get_crowd(network.get_activity(network.get_points_near(center, data.activity_radius)))
		# A single path does not get the crowd of a whole street.
		_wanted = mini(_wanted, floori(_spots.size() / 4.0))
	for i in range(_active.size() - 1, -1, -1):
		var at := _active[i].global_position
		var distance := at.distance_to(center)
		var can_leave := distance > data.remove_unseen or (_active.size() > _wanted + 3 and distance > 50.0)
		if distance > data.remove_distance or (can_leave and not _is_visible(at)):
			_retire(i)


func _get_crowd(activity: float) -> int:
	var low := clampi(floori(activity), 0, data.crowd.size() - 1)
	var high := mini(low + 1, data.crowd.size() - 1)
	return roundi(lerpf(data.crowd[low], data.crowd[high], clampf(activity - low, 0.0, 1.0)))


func _retire(index: int) -> void:
	_active[index].retire()
	_pool.append(_active[index])
	_active.remove_at(index)


## Tries one random spot. Busy places are chosen more often.
func _try_to_add(center: Vector3) -> void:
	if _spots.is_empty():
		return
	var from := _spots[_random.randi() % _spots.size()]
	if _random.randf() * 6.0 > network.activity[from] + 0.3:
		return
	var neighbors := network.get_neighbors(from)
	var next := neighbors[_random.randi() % neighbors.size()]
	if network.is_crossing(from, next):
		return
	var at := network.get_position(from).lerp(network.get_position(next), _random.randf())
	var distance := at.distance_to(Vector3(center.x, 0, center.z))
	var is_filling := _fill_left > 0.0
	if distance < (FILL_DISTANCE if is_filling else data.appear_min) or distance > data.appear_max:
		return
	# More people close by than far away.
	if _random.randf() < distance / data.appear_max * FAR_REFUSAL:
		return
	for other in _active:
		if other.global_position.distance_squared_to(at) < SPACE_BETWEEN * SPACE_BETWEEN:
			return
	var ground := Resident.get_ground(get_world_3d(), at)
	if not is_finite(ground):
		return
	at.y = ground
	if not is_filling and distance < data.appear_in_sight and _is_visible(at):
		return
	var is_pair := _active.size() + 2 <= _wanted and _random.randf() < data.pair_chance
	var first := _take()
	first.appear(at, from, next)
	if is_pair:
		var second := _take()
		second.appear(at + (network.get_position(next) - network.get_position(from)).normalized() * 1.05, next, from)
		var seconds := _random.randf_range(15.0, 50.0)
		first.chat_with(second, seconds)
		second.chat_with(first, seconds)


## Somebody who is not on the street now. Everybody looks different.
func _take() -> Resident:
	var resident: Resident
	if _pool.is_empty():
		resident = RESIDENT.instantiate()
		resident.name = "Resident%d" % _made
		resident.data = data
		resident.network = network
		resident.player = player
		resident.random = _random
		resident.setup(ResidentLooks.create(crowd_seed + _made))
		resident.was_hit.connect(_on_resident_hit)
		_made += 1
		add_child(resident)
		for vehicle in _vehicles:
			_ignore(resident, vehicle.body)
	else:
		resident = _pool.pop_at(_random.randi() % _pool.size())
	_active.append(resident)
	return resident


func _is_in_view(at: Vector3) -> bool:
	for plane in _frustum:
		if plane.distance_to(at + Vector3.UP) > 1.5:
			return false
	return true


## In view of the camera, and not behind a building.
func _is_visible(at: Vector3) -> bool:
	if _camera == null or not _is_in_view(at):
		return false
	var space := get_world_3d().direct_space_state
	for height: float in [0.3, 1.8]:
		var query := PhysicsRayQueryParameters3D.create(
				_camera.global_position, at + Vector3.UP * height, PhysicsLayers.WORLD)
		if space.intersect_ray(query).is_empty():
			return true
	return false


# --- Vehicles -------------------------------------------------------------------------------

func _update_vehicles(delta: float) -> void:
	for i in range(_vehicles.size() - 1, -1, -1):
		if is_instance_valid(_vehicles[i].body) and _vehicles[i].body.is_inside_tree():
			_vehicles[i].update(delta)
		else:
			_vehicles.remove_at(i)
	if _step % 15 == 0:
		_find_vehicles()


## Forgets vehicles far away and adds new ones.
func _find_vehicles() -> void:
	for i in range(_vehicles.size() - 1, -1, -1):
		if _vehicles[i].body.global_position.distance_to(player.global_position) > VEHICLE_DISTANCE * 1.2:
			_vehicles.remove_at(i)
	var ball := SphereShape3D.new()
	ball.radius = VEHICLE_DISTANCE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = player.global_position
	query.collision_mask = PhysicsLayers.VEHICLES
	for hit in get_world_3d().direct_space_state.intersect_shape(query, MAX_VEHICLES):
		if hit["collider"] is PhysicsBody3D:
			_add_vehicle(hit["collider"] as PhysicsBody3D)


func _add_vehicle(body: PhysicsBody3D) -> void:
	for vehicle in _vehicles:
		if vehicle.body == body:
			return
	_vehicles.append(StreetVehicle.new(body))
	for resident in _active:
		_ignore(resident, body)
	for resident in _pool:
		_ignore(resident, body)


## A vehicle never bumps into residents, they get out of its way themselves.
func _ignore(resident: Resident, body: PhysicsBody3D) -> void:
	if is_instance_valid(body) and body is RigidBody3D:
		resident.add_collision_exception_with(body)


## The driver of a taken car: angry for a moment, then a resident like all others.
func _on_driver_left(at: Vector3, yaw: float) -> void:
	if _pool.is_empty() and _active.size() > roundi(data.crowd[-1]):
		for i in _active.size():
			if _active[i].player_distance > 20.0 and not _is_visible(_active[i].global_position):
				_retire(i)
				break
	var ground := Resident.get_ground(get_world_3d(), at)
	var driver := _take()
	driver.appear(Vector3(at.x, ground if is_finite(ground) else at.y, at.z), -1, -1)
	driver.start_as_driver(yaw, DRIVER_SECONDS, tr(DRIVER_LINES[_random.randi() % DRIVER_LINES.size()]))


# --- Contact --------------------------------------------------------------------------------

func _on_resident_hit(victim: Resident) -> void:
	for other in _active:
		if other != victim and other.global_position.distance_to(victim.global_position) < data.startle_distance:
			other.startle(victim.global_position)


func _start_chats() -> void:
	for resident in _active:
		if resident.state == Resident.State.TALK and _random.randf() < 0.45:
			resident.take_turn(_random.randf_range(1.2, 2.8))
	for i in _active.size():
		var one := _active[i]
		if one.player_distance > Resident.LOOK_DISTANCE or not one.can_chat():
			continue
		for j in range(i + 1, _active.size()):
			var other := _active[j]
			if (other.global_position.distance_squared_to(one.global_position) < 5.0 and other.can_chat()
					and absf(angle_difference(one.get_yaw(), other.get_yaw())) > 2.2 and _random.randf() < 0.4):
				var seconds := _random.randf_range(6.0, 18.0)
				one.chat_with(other, seconds)
				other.chat_with(one, seconds)
				return


func _on_blip_changed(id: StringName, at: Vector3, _color: Color) -> void:
	if id == &"goal":
		_goal = at


## Puts the one zone for greeting on the nearest resident, unless there is something more important to press E for.
func _update_greeting() -> void:
	_greet_target = null
	if not player.is_driving():
		var nearest := GREET_DISTANCE
		for resident in _active:
			var distance := resident.global_position.distance_to(player.global_position)
			if distance < nearest and resident.is_calm():
				nearest = distance
				_greet_target = resident
	if _greet_target != null and _is_something_else_near():
		_greet_target = null
	_greeting.enabled = _greet_target != null
	if _greet_target != null:
		_greeting.global_position = _greet_target.global_position + Vector3.UP * 0.9


func _is_something_else_near() -> bool:
	if _goal.is_finite() and _goal.distance_to(player.global_position) < GOAL_DISTANCE:
		return true
	var ball := SphereShape3D.new()
	ball.radius = OTHER_DISTANCE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = player.global_position + Vector3.UP * 0.9
	query.collision_mask = PhysicsLayers.INTERACTION
	query.collide_with_bodies = false
	query.collide_with_areas = true
	query.exclude = [_greeting.get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var zone := hit["collider"] as Interactable
		if zone != null and zone.enabled:
			return true
	return false


func _on_greeted(_player: Player) -> void:
	if _greet_target == null or not _greet_target.is_calm():
		return
	_greet_target.greet(tr(GREET_LINES[_next_line % GREET_LINES.size()]))
	_next_line += 1
	_greeting.enabled = false
	# Time to read it before the next line.
	_since_greet = -2.0
