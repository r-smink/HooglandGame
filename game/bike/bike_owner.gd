class_name BikeOwner
extends Node3D
## Looks after the bike of the player. It is there from the start of the game, stands at the home of the hero, is saved
## with its damage, and can be called back home. The repair at the door of Willem is the child Repair.

const BIKE: PackedScene = preload("res://vehicles/bicycle.tscn")
## Key in GameState.extra.
const SAVE_KEY: String = "bike"
const BLIP: StringName = &"Bike"
## The group of this node, so other systems find the bike without a reference.
const GROUP: StringName = &"bike_owner"
## Start option after "--": --ebike makes the bike electric at the start. For screenshots and testing.
const EBIKE_OPTION: String = "--ebike"
const CHECK_SECONDS: float = 0.5
## Below this height something fell out of the world.
const FALL_LIMIT: float = -8.0
## Places for the bike beside the front door, seen from the start spot of the hero, clear of the car and of every
## place of the scooter. The first free one wins.
const HOME_SPOTS: Array[Vector3] = [
	Vector3(1.7, 0, -0.9), Vector3(-3.4, 0, -2.9), Vector3(0.2, 0, -5.8), Vector3(-7.0, 0, -1.2), Vector3(9.4, 0, -4.4),
	Vector3(-1.0, 0, -7.6)]
const PARKED_SIZE := Vector3(0.7, 1.0, 1.9)

@export var player: Player
## Shared with the missions and the traffic. The bike is added to it.
@export var vehicles: Array[RaycastVehicle] = []
@export var paint: Color = Color(0.1, 0.24, 0.2)
@export var blip_color: Color = Color(0.6, 0.85, 0.45)
## The prompt to bring it back shows when it is further from home than this.
@export var away_distance: float = 25.0

var bike: Bicycle = null
## How often the bike was repaired, so the mechanic says something else every time.
var repairs: int = 0

var _since_check: float = 0.0
## The bike still has to find a free spot at home, as soon as the ground is there.
var _needs_home_spot: bool = false
## The game was saved on the bike.
var _wants_rider: bool = false
var _has_given_hint: bool = false
## The player was told what the motor does.
var _has_given_electric_hint: bool = false
var _home: Transform3D = Transform3D.IDENTITY
var _ground: BikeGround = null

@onready var _return_zone: Interactable = %ReturnZone
@onready var _repair: BikeRepair = %Repair


func _ready() -> void:
	add_to_group(GROUP)
	_home = get_home_place(0)
	_ground = BikeGround.load_from()
	_return_zone.interacted.connect(func(_user: Player) -> void: bring_home())
	_return_zone.enabled = false
	EventBus.player_entered_vehicle.connect(_on_player_entered)
	_create()
	if OS.get_cmdline_user_args().has(EBIKE_OPTION):
		make_electric()
	_repair.setup(self)


func _exit_tree() -> void:
	EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)


## A place beside the home of the hero, alongside the front of the house.
static func get_home_place(index: int) -> Transform3D:
	var start := HomeManager.get_home_start(GameState.hero)
	return start.translated_local(HOME_SPOTS[index]).rotated_local(Vector3.UP, PI / 2.0)


func get_repair() -> BikeRepair:
	return _repair


func is_electric() -> bool:
	return bike != null and bike.is_electric


## Willem rebuilt the bike: it has a motor from now on, wherever it stands and whoever sits on it. Whoever calls
## this tells the rest of the game.
func make_electric() -> void:
	if bike == null or bike.is_electric:
		return
	bike.is_electric = true
	_remember()


## Puts the bike back at home, wherever it is and however broken. The player steps off first.
func bring_home() -> void:
	if player != null and player.vehicle == bike:
		player.leave_vehicle()
	_needs_home_spot = true
	park(_home)
	EventBus.message_requested.emit(tr("BIKE_RETURNED"))


func _process(_delta: float) -> void:
	EventBus.blip_changed.emit(BLIP, Vector3.INF if bike.has_driver else bike.global_position, blip_color)


func _physics_process(delta: float) -> void:
	_since_check += delta
	if _since_check < CHECK_SECONDS:
		return
	_since_check = 0.0
	_watch()
	_repair.update()


func _create() -> void:
	bike = BIKE.instantiate()
	bike.name = "Bike"
	bike.paint = paint
	add_child(bike)
	vehicles.append(bike)
	bike.fault_added.connect(_on_fault_added)
	var saved := _get_saved()
	if saved.is_empty():
		_needs_home_spot = true
		park(_home)
	else:
		bike.set_state(saved["condition"], saved["faults"])
		bike.pull_side = saved["pull"]
		repairs = saved["repairs"]
		_wants_rider = saved["riding"]
		_has_given_hint = true
		_has_given_electric_hint = saved["electric_hint"]
		bike.is_electric = saved["electric"]
		park(Transform3D(Basis(Vector3.UP, saved["yaw"]), saved["position"]))
	# The flag of the rebuild and the bike never disagree, also with an old or a damaged save.
	if WillemBuddy.has_electric_bike():
		bike.is_electric = true


func _watch() -> void:
	if bike.global_position.y < FALL_LIMIT and not bike.has_driver:
		_needs_home_spot = true
		park(_home)
	_settle()
	if _needs_home_spot and not bike.freeze:
		_needs_home_spot = false
		_home = _find_free_home()
		park(_home)
		_settle()
	_return_zone.global_position = _home.origin + Vector3.UP
	var away := bike.global_position.distance_to(_home.origin)
	_return_zone.enabled = not bike.has_driver and away > away_distance and not _repair.is_busy()
	if _wants_rider and player != null and player.can_process() and not bike.freeze:
		_wants_rider = false
		if player.global_position.distance_to(bike.global_position) < 4.0:
			player.enter_vehicle(bike)
	bike.on_rough_ground = _ground != null and bike.has_driver and _ground.is_rough(bike.global_position)
	_remember()


func _on_player_entered(entered: RaycastVehicle) -> void:
	if entered != bike:
		return
	# One hint per time: the keys first, what the motor does on a later ride.
	if not _has_given_hint:
		_has_given_hint = true
		EventBus.message_requested.emit(tr("BIKE_HINT"))
	elif bike.is_electric and not _has_given_electric_hint:
		_has_given_electric_hint = true
		EventBus.message_requested.emit(tr("EBIKE_HINT"))


func _on_fault_added(fault: StringName) -> void:
	if fault == Bicycle.WHEEL:
		bike.pull_side = -1.0 if bike.random.randf() < 0.5 else 1.0
	var hint := tr("BIKE_REPAIR_HINT_OWN" if BikeRepair.is_own_work() else "BIKE_REPAIR_HINT")
	EventBus.message_requested.emit("%s %s" % [tr("BIKE_BROKE_" + String(fault).to_upper()), hint])
	_remember()


## The first place at home with nothing in the way.
func _find_free_home() -> Transform3D:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = PARKED_SIZE
	query.shape = box
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	query.exclude = [bike.get_rid()]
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
	var at := bike.global_position
	var broken: Array[String] = []
	for fault in bike.faults:
		broken.append(String(fault))
	GameState.extra[SAVE_KEY] = {
		"position": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)],
		"yaw": snappedf(bike.global_rotation.y, 0.001),
		"condition": snappedf(bike.condition, 0.1),
		"faults": broken,
		"pull": bike.pull_side,
		"repairs": repairs,
		"riding": bike.has_driver,
		"electric": bike.is_electric,
		"electric_hint": _has_given_electric_hint,
	}


## The saved bike with checked types, or nothing. A save can be damaged or edited.
static func _get_saved() -> Dictionary:
	var value: Variant = GameState.extra.get(SAVE_KEY)
	if not value is Dictionary:
		return {}
	var saved: Dictionary = value
	var at: Variant = saved.get("position")
	if not at is Array or (at as Array).size() != 3 or not (at as Array).all(_is_number):
		return {}
	if not _is_number(saved.get("yaw")) or not _is_number(saved.get("condition")):
		return {}
	var values: Array = at
	var broken: Array[StringName] = []
	if saved.get("faults") is Array:
		for fault: Variant in saved["faults"]:
			if fault is String or fault is StringName:
				broken.append(StringName(str(fault)))
	return {
		"position": Vector3(float(values[0]), float(values[1]), float(values[2])), "yaw": float(saved["yaw"]),
		"condition": float(saved["condition"]), "faults": broken,
		"pull": -1.0 if _is_number(saved.get("pull")) and float(saved["pull"]) < 0.0 else 1.0,
		"repairs": int(saved["repairs"]) if _is_number(saved.get("repairs")) else 0,
		"riding": _is_true(saved.get("riding")),
		"electric": _is_true(saved.get("electric")),
		"electric_hint": _is_true(saved.get("electric_hint")),
	}


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


## Comparing a value of another type with true is an error, so the type is checked first.
static func _is_true(value: Variant) -> bool:
	return value is bool and value


## Puts the bike somewhere without a rider. It waits there, frozen, until the ground is loaded.
func park(place: Transform3D) -> void:
	bike.freeze = true
	bike.teleport(place.translated(Vector3.UP * 0.25))
	_settle()


## Lets the parked bike go when there is ground below it, and holds it when there is not.
func _settle() -> void:
	if bike.has_driver:
		return
	var ground := _find_ground(bike.global_position)
	if not ground.is_finite():
		bike.freeze = true
	elif bike.freeze:
		var place := bike.global_transform
		place.origin = ground + Vector3.UP * 0.25
		bike.teleport(place)
		bike.freeze = false


## The ground below a position, or INF when the world is not loaded there.
func _find_ground(at: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF
