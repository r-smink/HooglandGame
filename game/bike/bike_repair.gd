class_name BikeRepair
extends Node3D
## The bike corner of Willem, outside by his door: a work stand, a toolbox and a bike on its head. He repairs the bike
## of the player for a price per broken part, and fetches it for a little extra when it stands somewhere else.
## When the hero is Willem himself the repair is free and done by the player.

## The bike is as new again. euros is what was paid.
signal repaired(euros: float)

const HOUSEHOLD: StringName = &"tolsma"
## The person id of Willem.
const MECHANIC: StringName = &"jurn"
const BLIP: StringName = &"BikeRepair"
const LINES: int = 8
## Places as seen from the spot in front of his door, looking at the building: x to the right, z away from the wall.
const OLD_BIKE := Vector3(5.6, 0, 2.8)
const STAND := Vector3(4.3, 0, 4.9)
const TOOLBOX := Vector3(4.85, 0, 2.15)
const PUMP := Vector3(5.75, 0, 1.45)
const SPARE_WHEEL := Vector3(5.9, 0, 4.5)
const ZONE := Vector3(4.4, 1.0, 3.2)
## Where a repaired bike is put down.
const READY := Vector3(3.7, 0, 3.6)

const STEEL := Color(0.62, 0.64, 0.67)
const DARK := Color(0.14, 0.14, 0.15)
const RED := Color(0.72, 0.12, 0.1)
const BLUE := Color(0.16, 0.3, 0.55)
const OLD_PAINT := Color(0.8, 0.45, 0.12)

## A bike within this many meters of the corner does not have to be fetched.
@export var near_distance: float = 14.0
@export var fade_seconds: float = 0.35
@export var work_seconds: float = 3.0
@export var blip_color: Color = Color(1.0, 0.6, 0.15)

var _bikes: BikeOwner = null
var _is_busy: bool = false
var _is_snapped: bool = false
var _materials: Dictionary[Color, StandardMaterial3D] = {}

@onready var _zone: Interactable = %Zone
@onready var _sound: AudioStreamPlayer3D = %Sound
@onready var _dark: ColorRect = %Dark
@onready var _props: Node3D = %Props


func _ready() -> void:
	global_transform = get_place()
	_zone.position = ZONE
	_sound.position = OLD_BIKE + Vector3.UP
	_sound.stream = BikeSounds.get_tinkering()
	_zone.interacted.connect(func(_user: Player) -> void: start())
	_zone.enabled = false
	_dark.modulate.a = 0.0
	_dark.hide()
	_build()


func _exit_tree() -> void:
	EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)


func setup(bikes: BikeOwner) -> void:
	_bikes = bikes


## The spot in front of the door of Willem, looking at the building.
static func get_place() -> Transform3D:
	var home: Dictionary = HomeManager.load_homes().get(HOUSEHOLD, {})
	return HomeManager.get_door(home) if not home.is_empty() else Transform3D.IDENTITY


static func is_own_work() -> bool:
	return GameState.hero == MECHANIC


## Euros for everything that is wrong with a bike, without fetching it.
static func get_price(bike: Bicycle) -> float:
	if not bike.is_damaged() or is_own_work():
		return 0.0
	var data: BicycleData = bike.data
	var prices: Dictionary[StringName, float] = {
		Bicycle.MUDGUARD: data.repair_mudguard, Bicycle.WHEEL: data.repair_wheel, Bicycle.TYRE: data.repair_tyre,
		Bicycle.CHAIN: data.repair_chain}
	var price := data.repair_checkup
	for fault in bike.faults:
		price += prices[fault]
	return price


## The bike stands too far away to work on.
func needs_fetching(bike: Bicycle) -> bool:
	return bike.global_position.distance_to(global_transform * OLD_BIKE) > near_distance


func get_fetch_fee(bike: Bicycle) -> float:
	if is_own_work() or not bike.is_damaged() or not needs_fetching(bike):
		return 0.0
	return (bike.data as BicycleData).fetch_fee


func get_total(bike: Bicycle) -> float:
	return get_price(bike) + get_fetch_fee(bike)


func is_busy() -> bool:
	return _is_busy


## The text of the prompt for a bike, empty when nothing is wrong with it.
func get_prompt(bike: Bicycle) -> String:
	if not bike.is_damaged():
		return ""
	if is_own_work():
		return tr("PROMPT_BIKE_REPAIR_OWN")
	var key := "PROMPT_BIKE_REPAIR_FETCH" if needs_fetching(bike) else "PROMPT_BIKE_REPAIR"
	return tr(key) % roundi(get_total(bike))


## Called by the owner of the bike, twice per second.
func update() -> void:
	var bike := _bikes.bike
	_snap_to_ground()
	_zone.prompt_key = get_prompt(bike)
	_zone.enabled = bike.is_damaged() and not bike.has_driver and not _is_busy
	var has_broken_part := not bike.faults.is_empty()
	EventBus.blip_changed.emit(BLIP, global_position if has_broken_part else Vector3.INF, blip_color)


## Repairs the bike of the player. Returns false when there is nothing to do or no money.
func start() -> bool:
	var bike := _bikes.bike
	if _is_busy or not bike.is_damaged():
		return false
	var euros := get_total(bike)
	if not GameState.can_pay(euros):
		EventBus.message_requested.emit(tr("BIKE_REPAIR_NO_MONEY") % roundi(euros))
		return false
	_is_busy = true
	_zone.enabled = false
	var is_fetched := needs_fetching(bike)
	if is_own_work():
		EventBus.message_requested.emit(tr("BIKE_REPAIR_OWN_START"))
	else:
		EventBus.message_requested.emit(tr("BIKE_REPAIR_FETCHING" if is_fetched else "BIKE_REPAIR_START"))
	_sound.play()
	var tween := create_tween()
	# Willem works behind a dark screen. The own work of Willem is seen, unless the bike has to come from far.
	var is_dark := is_fetched or not is_own_work()
	if is_dark:
		_dark.show()
		tween.tween_property(_dark, "modulate:a", 1.0, fade_seconds)
	tween.tween_interval(work_seconds)
	tween.tween_callback(_finish.bind(euros, is_fetched))
	if is_dark:
		tween.tween_property(_dark, "modulate:a", 0.0, fade_seconds)
		tween.tween_callback(_dark.hide)
	return true


func _finish(euros: float, is_fetched: bool) -> void:
	var bike := _bikes.bike
	_is_busy = false
	# The price was checked at the start. Somebody who spent the money since then is lucky.
	if euros > 0.0:
		GameState.pay(minf(euros, GameState.get_euros()), "bike_repair")
	bike.repair()
	if is_fetched or not is_own_work():
		if _bikes.player != null and _bikes.player.vehicle == bike:
			_bikes.player.leave_vehicle()
		_bikes.park(global_transform.translated_local(READY))
	if is_own_work():
		EventBus.message_requested.emit(tr("BIKE_REPAIR_OWN_DONE"))
	else:
		EventBus.message_requested.emit(tr("BIKE_WILLEM_%d" % (_bikes.repairs % LINES + 1)))
	_bikes.repairs += 1
	EventBus.game_event.emit(&"bike_repaired", {"euros": euros})
	repaired.emit(euros)
	update()


# --- The corner -----------------------------------------------------------------------------

## Everything stands on y 0 until the ground below it is loaded.
func _snap_to_ground() -> void:
	if _is_snapped or not is_inside_tree():
		return
	var at := global_transform * OLD_BIKE
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_is_snapped = true
		global_position.y = (hit["position"] as Vector3).y


func _build() -> void:
	_build_old_bike()
	_build_stand()
	# Toolbox with an open lid and a wrench on top.
	_add_box(TOOLBOX + Vector3(0, 0.11, 0), Vector3(0.46, 0.22, 0.22), RED, 0.4)
	_add_box(TOOLBOX + Vector3(0, 0.3, -0.12), Vector3(0.46, 0.18, 0.02), RED, 0.4)
	_add_box(TOOLBOX + Vector3(0.05, 0.228, 0.02), Vector3(0.26, 0.016, 0.035), STEEL, 0.7)
	_add_box(TOOLBOX + Vector3(0.36, 0.012, 0.2), Vector3(0.2, 0.018, 0.03), STEEL, 1.9)
	# Pump: a foot, a barrel and a handle.
	_add_box(PUMP + Vector3(0, 0.012, 0), Vector3(0.22, 0.024, 0.07), DARK, 0.3)
	_add_tube(PUMP + Vector3(0, 0.02, 0), PUMP + Vector3(0, 0.56, 0), 0.022, BLUE)
	_add_tube(PUMP + Vector3(0, 0.56, 0), PUMP + Vector3(0, 0.66, 0), 0.006, STEEL)
	_add_box(PUMP + Vector3(0, 0.67, 0), Vector3(0.2, 0.025, 0.03), DARK, 0.3)
	# The front wheel of the old bike lies beside the stand.
	var wheel := MeshInstance3D.new()
	wheel.mesh = BicycleBuilder.build(OLD_PAINT)["wheel"]
	wheel.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5).rotated(Vector3.UP, 0.5), SPARE_WHEEL + Vector3(0, 0.03, 0))
	_props.add_child(wheel)
	_add_collider(OLD_BIKE + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 1.7))
	_add_collider(STAND + Vector3(0, 0.7, 0), Vector3(0.3, 1.4, 0.3))
	_add_collider(TOOLBOX + Vector3(0, 0.15, 0), Vector3(0.46, 0.3, 0.26))


## An old bike on its saddle and handlebar, without its front wheel.
func _build_old_bike() -> void:
	var meshes := BicycleBuilder.build(OLD_PAINT)
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.BACK, PI), OLD_BIKE + Vector3(0, 0.955, 0))
	_props.add_child(root)
	var fork := Basis(Vector3.RIGHT, BicycleBuilder.FORK_TILT)
	var parts: Dictionary[String, Transform3D] = {
		"frame": Transform3D.IDENTITY, "saddle": Transform3D.IDENTITY,
		"mudguard": Transform3D(Basis.IDENTITY, BicycleBuilder.REAR_AXLE),
		"wheel": Transform3D(Basis(Vector3.RIGHT, 0.7), BicycleBuilder.REAR_AXLE),
		"fork": Transform3D(fork * Basis(Vector3.UP, 0.12), BicycleBuilder.FRONT_AXLE),
		"crank": Transform3D(Basis(Vector3.RIGHT, 0.9), BicycleBuilder.BRACKET),
	}
	for part in parts:
		var instance := MeshInstance3D.new()
		instance.mesh = meshes[part]
		instance.transform = parts[part]
		root.add_child(instance)


## A work stand: three feet, a pole and a clamp, with a small sign.
func _build_stand() -> void:
	for i in 3:
		var foot := Vector3(0.36, 0.02, 0).rotated(Vector3.UP, TAU * i / 3.0 + 0.4)
		_add_tube(STAND + foot, STAND + Vector3(0, 0.3, 0), 0.016, DARK)
	_add_tube(STAND + Vector3(0, 0.28, 0), STAND + Vector3(0, 1.42, 0), 0.022, STEEL)
	_add_tube(STAND + Vector3(0, 1.4, 0), STAND + Vector3(0.0, 1.4, -0.34), 0.018, DARK)
	_add_box(STAND + Vector3(0, 1.4, -0.38), Vector3(0.06, 0.11, 0.1), RED, 0.0)
	_add_box(STAND + Vector3(0, 1.1, 0.03), Vector3(0.84, 0.2, 0.02), Color(0.93, 0.9, 0.82), 0.0)
	var text := Label3D.new()
	text.text = tr("BIKE_REPAIR_SIGN")
	text.pixel_size = 0.0022
	text.font_size = 34
	text.outline_size = 0
	text.modulate = Color(0.12, 0.2, 0.16)
	text.position = STAND + Vector3(0, 1.1, 0.045)
	_props.add_child(text)


func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.6
		_materials[color] = material
	return _materials[color]


func _add_box(center: Vector3, size: Vector3, color: Color, yaw: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_props.add_child(instance)


func _add_tube(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = _get_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	instance.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
	_props.add_child(instance)


func _add_collider(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	%Solid.add_child(shape)
