class_name ScooterOwner
extends Node3D
## Looks after the scooters: the delivery scooter of the cafetaria during its mission, the broken scooter that Ali
## gives afterwards (flag scooter_wreck), and the working scooter once Colin tuned it (flag scooter). Both stand at
## the home of the hero, at the runtime point hero_scooter. The working one is saved and can be called back there.
## An old save with only the flag scooter keeps its working scooter and never sees the broken one.

const SCOOTER: PackedScene = preload("res://vehicles/scooter.tscn")
## The scooter after the tuning: faster than the old one.
const TUNED_DATA: VehicleData = preload("res://vehicles/data/scooter_tuned.tres")
const FLAG: StringName = ScooterParts.FLAG
const WRECK_FLAG: StringName = ScooterParts.WRECK_FLAG
const MISSION: StringName = &"story_toetje"
## The helper waits this far beside the scooter, to the right of it.
const HELPER_OFFSET := Vector3(1.4, 0, 0)
## Key in GameState.extra.
const SAVE_KEY: String = "scooter"
## Key in GameState.extra for the place of the broken scooter, which can be moved with the trailer.
const WRECK_SAVE_KEY: String = "scooter_wreck_place"
## Node name of the delivery scooter. The trailer asks for it again after loading a game.
const DELIVERY_NAME: String = "DeliveryScooter"
const OWN_BLIP: StringName = &"Scooter"
const DELIVERY_BLIP: StringName = &"DeliveryScooter"
const CHECK_SECONDS: float = 0.5
## Below this height something fell out of the world.
const FALL_LIMIT: float = -8.0
## Places for the scooter beside the front door, seen from the start spot of the hero. The first free one wins.
const HOME_SPOTS: Array[Vector3] = [
	Vector3(-4.3, 0, -1.3), Vector3(8.4, 0, -2.0), Vector3(2.2, 0, -3.8), Vector3(-2.6, 0, -4.2), Vector3(5.0, 0, -5.0)]
const PARKED_SIZE := Vector3(0.9, 1.0, 2.1)
## When the wreck is this far from its home spot, its spot moves along.
const WRECK_MOVED_DISTANCE: float = 3.0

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

@export_group("Broken scooter")
## Share of grey in the paint of the broken scooter.
@export var wreck_fade: float = 0.45

var scooter: Scooter = null
var delivery: Scooter = null
var wreck: ScooterWreck = null

var _since_check: float = 0.0
var _is_delivering: bool = false
## The scooter still has to find a free spot at home, as soon as the ground is there.
var _needs_home_spot: bool = false
## The game was saved on the scooter.
var _wants_rider: bool = false
var _home: Transform3D = Transform3D.IDENTITY

@onready var _return_zone: Interactable = %ReturnZone


func _ready() -> void:
	_set_home(get_home_place(0))
	_return_zone.interacted.connect(func(_user: Player) -> void: bring_home())
	_return_zone.enabled = false
	EventBus.flag_set.connect(_on_flag_set)
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_finished.connect(_on_mission_finished)
	EventBus.mission_failed.connect(_on_mission_failed)
	if GameState.has_flag(FLAG):
		_create_own()
	elif ScooterParts.has_wreck():
		_create_wreck()


func _exit_tree() -> void:
	for blip: StringName in [OWN_BLIP, DELIVERY_BLIP]:
		EventBus.blip_changed.emit(blip, Vector3.INF, Color.WHITE)


## A place beside the home of the hero, alongside the front of the house.
static func get_home_place(index: int) -> Transform3D:
	var start := HomeManager.get_home_start(GameState.hero)
	return start.translated_local(HOME_SPOTS[index]).rotated_local(Vector3.UP, PI / 2.0)


## Where the helper waits beside a scooter that stands at `home`, looking at it.
static func get_helper_place(home: Transform3D) -> Transform3D:
	return home.translated_local(HELPER_OFFSET).rotated_local(Vector3.UP, -PI / 2.0)


func has_scooter() -> bool:
	return scooter != null


func has_wreck() -> bool:
	return wreck != null


## The home spot of the scooter: the runtime points of the missions follow it.
func _set_home(place: Transform3D) -> void:
	_home = place
	WorldPoints.register(ScooterParts.POINT, place)
	WorldPoints.register(ScooterParts.HELPER_POINT, get_helper_place(place))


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
	if wreck != null:
		_watch_wreck()
	if delivery != null:
		_watch_delivery()


# --- The own scooter ------------------------------------------------------------------------

func _on_flag_set(flag: StringName) -> void:
	if flag == FLAG and scooter == null:
		_remove_wreck()
		_create_own()
	elif flag == WRECK_FLAG and wreck == null and ScooterParts.has_wreck():
		_create_wreck()
	elif wreck != null and String(flag).begins_with(ScooterParts.PART_FLAG_PREFIX):
		wreck.update_look()


func _create_own() -> void:
	scooter = _create("Scooter", own_paint, false, TUNED_DATA if ScooterParts.is_tuned() else null)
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
		_set_home(_find_free_home(scooter.get_rid()))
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


## The first place at home with nothing in the way. `own` is the body that stands there itself.
func _find_free_home(own: RID) -> Transform3D:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = PARKED_SIZE
	query.shape = box
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	query.exclude = [own]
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


# --- The broken scooter ---------------------------------------------------------------------

func _create_wreck() -> void:
	wreck = ScooterWreck.new()
	wreck.name = "BrokenScooter"
	wreck.paint = own_paint.lerp(Color(0.5, 0.5, 0.5), wreck_fade)
	add_child(wreck)
	wreck.inspected.connect(show_checklist)
	var saved := _get_saved_wreck()
	if saved.is_empty():
		wreck.global_transform = _home
		_needs_home_spot = true
	else:
		# Moved with the trailer before the game was saved: it stays there (or goes back on the trailer).
		var place := Transform3D(Basis(Vector3.UP, saved["yaw"]), saved["position"])
		wreck.global_transform = place
		_set_home(place)


func _remove_wreck() -> void:
	GameState.extra.erase(WRECK_SAVE_KEY)
	if wreck == null:
		return
	wreck.queue_free()
	wreck = null


func _remember_wreck() -> void:
	var at := wreck.global_position
	GameState.extra[WRECK_SAVE_KEY] = {
		"position": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)],
		"yaw": snappedf(wreck.global_rotation.y, 0.001),
	}


## The saved place of the broken scooter with checked types, or nothing.
static func _get_saved_wreck() -> Dictionary:
	var value: Variant = GameState.extra.get(WRECK_SAVE_KEY)
	if not value is Dictionary:
		return {}
	var saved: Dictionary = value
	var at: Variant = saved.get("position")
	if not at is Array or (at as Array).size() != 3 or not (at as Array).all(_is_number) \
			or not _is_number(saved.get("yaw")):
		return {}
	var values: Array = at
	return {"position": Vector3(float(values[0]), float(values[1]), float(values[2])), "yaw": float(saved["yaw"])}


## Stands at home as soon as the ground is there, on the first free spot. No E while a mission plays a game at it.
func _watch_wreck() -> void:
	var ground := _find_ground(wreck.global_position)
	if ground.is_finite() and _needs_home_spot:
		_needs_home_spot = false
		var collision: StaticBody3D = wreck.get_node("Collision")
		_set_home(_find_free_home(collision.get_rid()))
		ground = _find_ground(_home.origin)
		wreck.global_transform = _home
	var is_on_trailer := Trailer.is_cargo(wreck)
	if ground.is_finite() and not is_on_trailer:
		wreck.global_position.y = ground.y
	# Moved away, for example on the trailer: the missions at the scooter follow it.
	if not _needs_home_spot and wreck.global_position.distance_to(_home.origin) > WRECK_MOVED_DISTANCE:
		_set_home(wreck.global_transform)
	if not _needs_home_spot:
		_remember_wreck()
	wreck.set_inspectable(not _is_game_at_scooter())
	EventBus.blip_changed.emit(OWN_BLIP, wreck.global_position, own_blip_color.darkened(0.4))


## Shows the checklist of the parts in the dialogue box, or as a message when there are no missions (tests).
func show_checklist() -> void:
	var lines := ScooterParts.get_checklist_lines()
	var missions := _get_missions()
	if missions != null and missions.say_lines(lines):
		return
	for line: Dictionary in lines:
		EventBus.message_requested.emit(str(line["text"]))


func _get_missions() -> Missions:
	return get_tree().get_first_node_in_group(Missions.GROUP) as Missions if is_inside_tree() else null


## True when the running mission waits for a minigame at the scooter: then E is for that game.
func _is_game_at_scooter() -> bool:
	var missions := _get_missions()
	if missions == null or missions.run == null:
		return false
	var step := missions.run.get_step()
	return step.has("minigame") and str(step.get("at", "")) == String(ScooterParts.POINT)


# --- The delivery scooter -------------------------------------------------------------------

func _get_delivery_place() -> Transform3D:
	return Transform3D(
			Basis(Vector3.UP, deg_to_rad(delivery_yaw_degrees)), Vector3(delivery_position.x, 0.0, delivery_position.y))


func _on_mission_started(mission: StringName) -> void:
	if mission != MISSION:
		return
	_is_delivering = true
	if delivery == null:
		delivery = _create(DELIVERY_NAME, delivery_paint, true)
		_park(delivery, _get_delivery_place())
	elif not delivery.has_driver and not Trailer.is_cargo(delivery):
		_park(delivery, _get_delivery_place())
	delivery.fuel_liters = delivery.data.fuel_capacity


func _on_mission_finished(mission: StringName) -> void:
	if mission == MISSION:
		_is_delivering = false
		# On the trailer it is kept, like everything on the trailer.
		if not Trailer.is_cargo(delivery):
			_remove_delivery()


## Makes the delivery scooter again for the trailer after loading a game: it stood on the bed when the game was saved.
## It waits in front of the cafetaria until the trailer takes it. Returns the scooter.
func restore_delivery() -> Scooter:
	if delivery == null:
		delivery = _create(DELIVERY_NAME, delivery_paint, true)
		_park(delivery, _get_delivery_place())
		delivery.fuel_liters = delivery.data.fuel_capacity
	return delivery


func _on_mission_failed(mission: StringName, _reason: String) -> void:
	if mission == MISSION:
		_is_delivering = false


func _watch_delivery() -> void:
	# On the trailer it is neither lost nor forgotten.
	if player == null or Trailer.is_cargo(delivery):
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

func _create(node_name: String, paint: Color, has_box: bool, data: VehicleData = null) -> Scooter:
	var made: Scooter = SCOOTER.instantiate()
	made.name = node_name
	if data != null:
		made.data = data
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
