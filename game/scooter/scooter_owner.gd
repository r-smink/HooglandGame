class_name ScooterOwner
extends Node3D
## Looks after the scooters: the delivery scooter of the cafetaria during its mission, and the scooter that the
## player gets afterwards. That one stands at the home of the hero, is saved, and can be called back there.

const SCOOTER: PackedScene = preload("res://vehicles/scooter.tscn")
const FLAG: StringName = &"scooter"
const MISSION: StringName = &"story_toetje"
## Key in GameState.extra.
const SAVE_KEY: String = "scooter"
const OWN_BLIP: StringName = &"Scooter"
const DELIVERY_BLIP: StringName = &"DeliveryScooter"
const CHECK_SECONDS: float = 0.5
## Below this height something fell out of the world.
const FALL_LIMIT: float = -8.0
## Places for the scooter beside the front door, seen from the start spot of the hero. The first free one wins.
const HOME_SPOTS: Array[Vector3] = [
	Vector3(-4.3, 0, -1.3), Vector3(8.4, 0, -2.0), Vector3(2.2, 0, -3.8), Vector3(-2.6, 0, -4.2), Vector3(5.0, 0, -5.0)]
const PARKED_SIZE := Vector3(0.9, 1.0, 2.1)

@export var player: Player
## Shared with the missions and the traffic. The scooters are added to it while they exist.
@export var vehicles: Array[RaycastVehicle] = []

@export_group("Own scooter")
@export var own_paint: Color = Color(0.45, 0.68, 0.62)
@export var own_blip_color: Color = Color(0.55, 0.9, 0.8)
## The prompt to bring it back shows when it is further from home than this.
@export var away_distance: float = 25.0

@export_group("Delivery")
## Where the delivery scooter waits, in front of the cafetaria: x and z.
@export var delivery_position: Vector2 = Vector2(-31.0, -22.0)
@export var delivery_yaw_degrees: float = -70.0
@export var delivery_paint: Color = Color(0.8, 0.13, 0.1)
@export var delivery_blip_color: Color = Color(1.0, 0.5, 0.15)
## A lost delivery scooter is put back when the player walks up to the cafetaria without it.
@export var lost_distance: float = 40.0
@export var fetch_distance: float = 12.0
## After the mission it disappears when the player is this far away.
@export var forget_distance: float = 150.0

var scooter: Scooter = null
var delivery: Scooter = null

var _since_check: float = 0.0
var _is_delivering: bool = false
## The scooter still has to find a free spot at home, as soon as the ground is there.
var _needs_home_spot: bool = false
## The game was saved on the scooter.
var _wants_rider: bool = false
var _home: Transform3D = Transform3D.IDENTITY

@onready var _return_zone: Interactable = %ReturnZone


func _ready() -> void:
	_home = get_home_place(0)
	_return_zone.interacted.connect(func(_user: Player) -> void: bring_home())
	_return_zone.enabled = false
	EventBus.flag_set.connect(_on_flag_set)
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_finished.connect(_on_mission_finished)
	EventBus.mission_failed.connect(_on_mission_failed)
	if GameState.has_flag(FLAG):
		_create_own()


func _exit_tree() -> void:
	for blip: StringName in [OWN_BLIP, DELIVERY_BLIP]:
		EventBus.blip_changed.emit(blip, Vector3.INF, Color.WHITE)


## A place beside the home of the hero, alongside the front of the house.
static func get_home_place(index: int) -> Transform3D:
	var start := HomeManager.get_home_start(GameState.hero)
	return start.translated_local(HOME_SPOTS[index]).rotated_local(Vector3.UP, PI / 2.0)


func has_scooter() -> bool:
	return scooter != null


## Puts the own scooter back at home, wherever it is. The player steps off first.
func bring_home() -> void:
	if scooter == null:
		return
	if player != null and player.vehicle == scooter:
		player.leave_vehicle()
	_needs_home_spot = true
	_park(scooter, _home)
	EventBus.message_requested.emit(tr("SCOOTER_RETURNED"))


func _process(_delta: float) -> void:
	_show_blip(OWN_BLIP, scooter, own_blip_color)
	_show_blip(DELIVERY_BLIP, delivery, delivery_blip_color)


func _show_blip(id: StringName, vehicle: Scooter, color: Color) -> void:
	if vehicle != null:
		EventBus.blip_changed.emit(id, Vector3.INF if vehicle.has_driver else vehicle.global_position, color)


func _physics_process(delta: float) -> void:
	_since_check += delta
	if _since_check < CHECK_SECONDS:
		return
	_since_check = 0.0
	if scooter != null:
		_watch_own()
	if delivery != null:
		_watch_delivery()


# --- The own scooter ------------------------------------------------------------------------

func _on_flag_set(flag: StringName) -> void:
	if flag == FLAG and scooter == null:
		_create_own()


func _create_own() -> void:
	scooter = _create("Scooter", own_paint, false)
	var saved := _get_saved()
	if saved.is_empty():
		_needs_home_spot = true
		_park(scooter, _home)
	else:
		scooter.fuel_liters = saved["fuel"]
		_wants_rider = saved["riding"]
		_park(scooter, Transform3D(Basis(Vector3.UP, saved["yaw"]), saved["position"]))


func _watch_own() -> void:
	if scooter.global_position.y < FALL_LIMIT and not scooter.has_driver:
		_needs_home_spot = true
		_park(scooter, _home)
	_settle(scooter)
	if _needs_home_spot and not scooter.freeze:
		_needs_home_spot = false
		_home = _find_free_home()
		_park(scooter, _home)
		_settle(scooter)
	_return_zone.global_position = _home.origin + Vector3.UP
	var away := scooter.global_position.distance_to(_home.origin)
	_return_zone.enabled = not scooter.has_driver and away > away_distance
	if _wants_rider and player != null and player.can_process() and not scooter.freeze:
		_wants_rider = false
		if player.global_position.distance_to(scooter.global_position) < 4.0:
			player.enter_vehicle(scooter)
	_remember()


## The first place at home with nothing in the way.
func _find_free_home() -> Transform3D:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = PARKED_SIZE
	query.shape = box
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	query.exclude = [scooter.get_rid()]
	for index in HOME_SPOTS.size():
		var place := get_home_place(index)
		var ground := _find_ground(place.origin)
		if not ground.is_finite():
			continue
		place.origin = ground
		query.transform = place.translated(Vector3.UP * (PARKED_SIZE.y * 0.5 + 0.45))
		if space.intersect_shape(query, 1).is_empty():
			return place
	return get_home_place(0)


func _remember() -> void:
	var at := scooter.global_position
	GameState.extra[SAVE_KEY] = {
		"position": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)],
		"yaw": snappedf(scooter.global_rotation.y, 0.001),
		"fuel": snappedf(scooter.fuel_liters, 0.01),
		"riding": scooter.has_driver,
	}


## The saved scooter with checked types, or nothing. A save can be damaged or edited.
static func _get_saved() -> Dictionary:
	var value: Variant = GameState.extra.get(SAVE_KEY)
	if not value is Dictionary:
		return {}
	var saved: Dictionary = value
	var at: Variant = saved.get("position")
	if not at is Array or (at as Array).size() != 3 or not (at as Array).all(_is_number):
		return {}
	if not _is_number(saved.get("yaw")) or not _is_number(saved.get("fuel")):
		return {}
	var values: Array = at
	return {
		"position": Vector3(float(values[0]), float(values[1]), float(values[2])), "yaw": float(saved["yaw"]),
		"fuel": float(saved["fuel"]), "riding": saved.get("riding") == true,
	}


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


# --- The delivery scooter -------------------------------------------------------------------

func _get_delivery_place() -> Transform3D:
	return Transform3D(
			Basis(Vector3.UP, deg_to_rad(delivery_yaw_degrees)), Vector3(delivery_position.x, 0.0, delivery_position.y))


func _on_mission_started(mission: StringName) -> void:
	if mission != MISSION:
		return
	_is_delivering = true
	if delivery == null:
		delivery = _create("DeliveryScooter", delivery_paint, true)
		_park(delivery, _get_delivery_place())
	elif not delivery.has_driver:
		_park(delivery, _get_delivery_place())
	delivery.fuel_liters = delivery.data.fuel_capacity


func _on_mission_finished(mission: StringName) -> void:
	if mission == MISSION:
		_is_delivering = false
		_remove_delivery()


func _on_mission_failed(mission: StringName, _reason: String) -> void:
	if mission == MISSION:
		_is_delivering = false


func _watch_delivery() -> void:
	if player == null:
		return
	_settle(delivery)
	var place := _get_delivery_place()
	var is_near_shop := not player.is_driving() and player.global_position.distance_to(place.origin) < fetch_distance
	var distance := delivery.global_position.distance_to(place.origin)
	if not _is_delivering:
		if not delivery.has_driver and player.global_position.distance_to(delivery.global_position) > forget_distance:
			_remove_delivery()
	elif delivery.global_position.y < FALL_LIMIT or (is_near_shop and not delivery.has_driver and distance > lost_distance):
		if player.vehicle == delivery:
			player.leave_vehicle()
		_park(delivery, place)
		delivery.fuel_liters = delivery.data.fuel_capacity
		EventBus.message_requested.emit(tr("SCOOTER_DELIVERY_BACK"))


func _remove_delivery() -> void:
	if delivery == null:
		return
	if player != null and player.vehicle == delivery:
		player.leave_vehicle()
	vehicles.erase(delivery)
	EventBus.blip_changed.emit(DELIVERY_BLIP, Vector3.INF, Color.WHITE)
	delivery.queue_free()
	delivery = null


# --- Shared ---------------------------------------------------------------------------------

func _create(node_name: String, paint: Color, has_box: bool) -> Scooter:
	var made: Scooter = SCOOTER.instantiate()
	made.name = node_name
	made.paint = paint
	made.has_box = has_box
	add_child(made)
	vehicles.append(made)
	return made


## Puts a scooter somewhere without a rider. It waits there, frozen, until the ground is loaded.
func _park(vehicle: Scooter, place: Transform3D) -> void:
	vehicle.freeze = true
	vehicle.teleport(place.translated(Vector3.UP * 0.25))
	_settle(vehicle)


## Lets a parked scooter go when there is ground below it, and holds it when there is not.
func _settle(vehicle: Scooter) -> void:
	if vehicle.has_driver:
		return
	var ground := _find_ground(vehicle.global_position)
	if not ground.is_finite():
		vehicle.freeze = true
	elif vehicle.freeze:
		var place := vehicle.global_transform
		place.origin = ground + Vector3.UP * 0.25
		vehicle.teleport(place)
		vehicle.freeze = false


## The ground below a position, or INF when the world is not loaded there.
func _find_ground(at: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF
