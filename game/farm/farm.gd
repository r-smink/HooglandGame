class_name Farm
extends Node3D
## The farmland of Hoogland-West: crops, animals, the tractor work and the places to sell.

const FIELDS_FILE: String = "res://farm/data/fields.json"
const TRACTOR_POINT: StringName = &"farm_tractor"
const HARVEST_FLAG: StringName = &"harvest"
const MOWING_MISSION: StringName = &"story_04"
const HARVEST_MISSION: StringName = &"story_11"
## Kept in memory, so nothing has to be read from disk while driving.
const ASSETS: PackedStringArray = [
	"res://farm/meshes/maize_near.res", "res://farm/meshes/maize_far.res", "res://farm/meshes/grain_near.res",
	"res://farm/meshes/grain_far.res", "res://farm/meshes/grass_near.res", "res://farm/meshes/grass_far.res",
	"res://farm/meshes/cow.res", "res://farm/meshes/sheep.res", "res://farm/meshes/horse.res",
	"res://farm/materials/maize_block.tres", "res://farm/materials/grain_block.tres", "res://farm/materials/grass_block.tres",
]
const REPORT_SECONDS: float = 1.0
const LOCKED_MESSAGE_SECONDS: float = 12.0
const SLOW_UPDATE_SECONDS: float = 0.25
## How hard the crop holds the tractor back, per second, and for how long after the last cut.
const WORK_DRAG: float = 6.0
const WORK_DRAG_SECONDS: float = 0.5
## Within this distance of a field the tractor gets the right machine.
const MACHINE_DISTANCE: float = 12.0

@export var player: Player
@export var tractor: RaycastVehicle
@export var settings: FarmData
## Turn of the parked tractor in degrees.
@export var tractor_yaw: float = 55.0

var fields: Array[CropField] = []
var herds: Array[Herd] = []
var dairy: Dairy = null

var _own_fields: Array[CropField] = []
var _implement: Implement = null
## Cut area in m2 per crop since the last report.
var _cut_area: Dictionary[StringName, float] = {}
var _since_report: float = 0.0
var _since_locked_message: float = INF
var _since_slow_update: float = INF
var _since_cut: float = INF
var _assets: Array[Resource] = []
var _build_turn: int = 0

@onready var _tank: FarmStand = %MilkTank
@onready var _coop: FarmStand = %Coop


func _ready() -> void:
	for file in ASSETS:
		_assets.append(load(file))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIELDS_FILE))
	for entry: Dictionary in data["fields"]:
		var field := CropField.create(entry, settings)
		fields.append(field)
		add_child(field)
		if field.is_own:
			_own_fields.append(field)
	for entry: Dictionary in data["herds"]:
		var herd := Herd.create(entry, settings)
		herds.append(herd)
		add_child(herd)
		if herd.is_own:
			dairy = Dairy.new()
			dairy.setup(herd, settings)
			add_child(dairy)
	_place_stand(_tank, data["stands"]["farm_milk_tank"])
	_place_stand(_coop, data["stands"]["coop"])

	if tractor != null:
		_implement = tractor.get_node_or_null("Implement") as Implement
		var park := WorldPoints.resolve(TRACTOR_POINT)
		park.basis = Basis(Vector3.UP, deg_to_rad(tractor_yaw))
		tractor.teleport(park.translated(Vector3.UP * 0.1))
		_update_tractor_freeze()
		EventBus.inventory_changed.connect(_on_inventory_changed)


func get_field(field_name: String) -> CropField:
	for field in fields:
		if field.name == field_name:
			return field
	return null


func is_unlocked(crop: StringName) -> bool:
	if crop == &"grass":
		return GameState.is_finished(MOWING_MISSION)
	return GameState.has_flag(HARVEST_FLAG) or GameState.is_finished(HARVEST_MISSION)


func _place_stand(stand: FarmStand, spot: Array) -> void:
	stand.settings = settings
	stand.transform = Transform3D(Basis(Vector3.UP, float(spot[2])), Vector3(float(spot[0]), 0.0, float(spot[1])))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else Vector3.INF
	if not eye.is_finite() and is_instance_valid(player):
		eye = player.global_position
	if not eye.is_finite():
		return
	# One field per frame may build something, in turns.
	var may_build := true
	for i in fields.size():
		var index := (i + _build_turn) % fields.size()
		if fields[index].update_view(eye, may_build):
			may_build = false
	_build_turn = (_build_turn + 1) % fields.size()


func _physics_process(delta: float) -> void:
	for field in _own_fields:
		field.grow(delta)
	if is_instance_valid(player):
		for herd in herds:
			herd.update(player.global_position, player.vehicle, delta)
	if dairy != null:
		dairy.update(delta)
	if not is_instance_valid(tractor):
		return
	_since_locked_message += delta
	_since_slow_update += delta
	if _since_slow_update >= SLOW_UPDATE_SECONDS:
		_since_slow_update = 0.0
		_update_tractor_freeze()
		_update_machine()
	_since_cut += delta
	if tractor.has_driver:
		_work()
		_apply_work_drag()
	_since_report += delta
	if _since_report >= REPORT_SECONDS:
		_since_report = 0.0
		_report()


## Cuts the crop in front of the tractor, over the width of the machine.
func _work() -> void:
	if tractor.get_forward_speed() < settings.min_work_speed:
		return
	for field in _own_fields:
		if field.get_distance(tractor.global_position) > settings.work_width + settings.cut_ahead:
			continue
		var samples := ceili(settings.work_width) + 2
		for i in samples:
			var across := (float(i) / (samples - 1) - 0.5) * settings.work_width
			for ahead: float in [settings.cut_ahead, settings.cut_ahead * 0.5]:
				var at := tractor.global_transform * Vector3(across, 0.0, -ahead)
				if not field.is_ripe(at):
					continue
				if not is_unlocked(field.crop):
					_show_locked(field.crop)
					return
				_since_cut = 0.0
				_cut_area[field.crop] = _cut_area.get(field.crop, 0.0) + field.cut(at)
				if _implement != null:
					_implement.show_work()


func _apply_work_drag() -> void:
	var excess := tractor.get_forward_speed() - settings.work_speed_kmh / 3.6
	if _since_cut < WORK_DRAG_SECONDS and excess > 0.0:
		tractor.apply_central_force(tractor.global_basis.z * excess * tractor.mass * WORK_DRAG)


func _show_locked(crop: StringName) -> void:
	if _since_locked_message < LOCKED_MESSAGE_SECONDS:
		return
	_since_locked_message = 0.0
	EventBus.message_requested.emit(tr("FARM_MOWING_LOCKED" if crop == &"grass" else "FARM_HARVEST_LOCKED"))


## Stores the harvest of the last second and tells the missions about it.
func _report() -> void:
	for crop in _cut_area:
		var area := _cut_area[crop]
		var amount := area * settings.get_yield(crop)
		GameState.add_item(crop, amount)
		if crop == &"grass":
			EventBus.game_event.emit(&"grass_mown", {"m2": area})
		else:
			EventBus.game_event.emit(&"crop_harvested", {"crop": crop, "kg": amount})
	_cut_area.clear()


func _update_machine() -> void:
	if _implement == null:
		return
	for field in _own_fields:
		if field.crop != _implement.crop and field.get_distance(tractor.global_position) < MACHINE_DISTANCE:
			_implement.set_crop(field.crop)
			_on_inventory_changed(field.crop, GameState.count_item(field.crop))
			return


func _on_inventory_changed(item: StringName, count: float) -> void:
	if _implement != null and item == _implement.crop:
		_implement.set_load(count / settings.trailer_kg if item != &"grass" else 0.0)


## The parked tractor must not fall when the ground below it is not loaded.
func _update_tractor_freeze() -> void:
	if tractor.has_driver:
		tractor.freeze = false
		return
	var from := tractor.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, PhysicsLayers.WORLD)
	query.exclude = [tractor.get_rid()]
	tractor.freeze = get_world_3d().direct_space_state.intersect_ray(query).is_empty()
