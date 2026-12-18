class_name Garages
extends Node3D
## The two car garages of the village and the corner at Roy's home: a vehicle that stands still in a bay can get
## another colour. A respray that Robert does not see also ends the wanted level.

## After the vehicle left the bay in its new colour.
signal resprayed(vehicle: RaycastVehicle, color: Color, place: StringName)

const ROY: StringName = &"roy"
const ROY_PLACE: StringName = &"garage_roy"
const CHECK_SECONDS: float = 0.5
const BUILD_DISTANCE: float = 170.0
const REMOVE_DISTANCE: float = 210.0

@export var player: Player
## Shared with main.gd: vehicles that come later, like the scooter, get their saved colour as well.
@export var vehicles: Array[RaycastVehicle] = []
## Optional. Without it a respray never changes the wanted level.
@export var police: Police
@export var data: GarageData

var bays: Array[SprayBay] = []
var roy_bay: SprayBay = null
var random := RandomNumberGenerator.new()

var _book: MissionBook = null
var _since_check: float = CHECK_SECONDS
var _restored: Dictionary[int, bool] = {}
var _bay: SprayBay = null
var _bay_vehicle: RaycastVehicle = null
## The prompt has to be made again, although the vehicle stands in the same bay.
var _is_stale: bool = false
## The bay of the open menu.
var _menu_bay: SprayBay = null
## The player closed the menu in this vehicle: E is for stepping out until it leaves the bay.
var _declined: RaycastVehicle = null
var _prompt: String = ""
var _next_roy_line: int = -1

@onready var _menu: ResprayMenu = %Menu


func _ready() -> void:
	random.randomize()
	for i in data.places.size():
		var place := data.places[i]
		var bay := _add_bay(place.id, place.title, place.get_transform(), place.door_distance)
		bay.look = i
		EventBus.blip_changed.emit.call_deferred(place.id, bay.position, data.blip_color)
	roy_bay = _add_bay(ROY_PLACE, tr("GARAGE_ROY_SIGN"), get_roy_place(data), 0.0)
	roy_bay.is_free = true
	_menu.chosen.connect(_on_color_chosen)
	EventBus.mission_finished.connect(func(_mission: StringName) -> void: _update_roy())
	EventBus.player_exited_vehicle.connect(_on_player_exited)
	_update_roy()
	_restore_colors()


func _exit_tree() -> void:
	for bay in bays:
		EventBus.blip_changed.emit(bay.id, Vector3.INF, Color.WHITE)


## Where the bay at Roy's home is: beside the house, seen from where his car is parked.
static func get_roy_place(garage_data: GarageData) -> Transform3D:
	return HomeManager.get_home_parking(ROY).translated_local(garage_data.roy_offset) \
			.rotated_local(Vector3.UP, deg_to_rad(garage_data.roy_turn_degrees))


func get_bay(id: StringName) -> SprayBay:
	for bay in bays:
		if bay.id == id:
			return bay
	return null


func is_menu_open() -> bool:
	return _menu.is_open()


# --- Roy ------------------------------------------------------------------------------------

## Missions that still have to be finished before the bay of Roy opens.
func get_missions_left() -> int:
	if _book == null:
		_book = MissionBook.load_all()
	var done := 0
	for id in _book.by_id:
		if GameState.is_finished(id):
			done += 1
	return maxi(ceili(_book.by_id.size() * data.unlock_share) - done, 0)


func is_open(bay: SprayBay) -> bool:
	return not bay.is_free or get_missions_left() == 0


func _update_roy() -> void:
	var left := get_missions_left()
	if left == 0:
		roy_bay.set_note(tr("GARAGE_ROY_OPEN"))
		if not GameState.extra.has(ROY_PLACE):
			GameState.extra[ROY_PLACE] = true
			EventBus.message_requested.emit(tr("GARAGE_ROY_UNLOCKED"))
	else:
		roy_bay.set_note(tr("GARAGE_ROY_LOCKED") % left)
	_is_stale = true
	var at := roy_bay.position if left == 0 else Vector3.INF
	EventBus.blip_changed.emit.call_deferred(ROY_PLACE, at, data.blip_color)


# --- Prices and colours ---------------------------------------------------------------------

func get_price(vehicle: RaycastVehicle, bay: SprayBay) -> float:
	return 0.0 if bay.is_free else data.get_price(vehicle.data.type_id)


## "Rood", or "rode" as in "een rode auto".
func get_color_name(color: Color, is_adjective: bool = false) -> String:
	var index := data.find_nearest(color)
	if index < 0:
		return ""
	return tr("GARAGE_COLOR_%s%s" % [String(data.color_ids[index]).to_upper(), "_E" if is_adjective else ""])


static func get_kind_name(vehicle: RaycastVehicle) -> String:
	var key := "GARAGE_KIND_" + String(vehicle.data.type_id).to_upper()
	var text := TranslationServer.translate(key)
	return String(text) if String(text) != key else String(TranslationServer.translate("GARAGE_KIND_CAR"))


## Gives the vehicle the colour for the price of the bay, at once and without the menu. Returns the line that
## tells how it went, or nothing when the player cannot pay. before is the colour it had, when that was changed
## already for a preview.
func respray(vehicle: RaycastVehicle, color: Color, bay: SprayBay, before: Color = Color(0, 0, 0, 0)) -> String:
	if before.a <= 0.0:
		before = VehiclePaint.get_color(vehicle)
	var price := get_price(vehicle, bay)
	if price > 0.0 and not GameState.pay(price, tr("GARAGE_REASON")):
		VehiclePaint.set_color(vehicle, before)
		return ""
	var line := tr("GARAGE_DONE") % get_color_name(color)
	if bay.is_free:
		line = _get_roy_line()
		if random.randf() < data.clumsy_chance:
			color = get_odd_shade(color)
			line = tr("GARAGE_ROY_SHADE")
	VehiclePaint.set_color(vehicle, color)
	if VehiclePaint.is_kept(vehicle):
		VehiclePaint.remember(vehicle, color)
	if police != null and police.get_level() > 0:
		if police.respray(vehicle):
			line = tr("GARAGE_WANTED_LOST_PLAIN")
			if data.find_nearest(before) != data.find_nearest(color):
				var kind := get_kind_name(vehicle)
				line = tr("GARAGE_WANTED_LOST") % [get_color_name(before, true), kind, get_color_name(color, true)]
		else:
			line = tr("GARAGE_WANTED_SEEN")
	EventBus.game_event.emit(&"resprayed", {"vehicle": vehicle.data.type_id, "place": bay.id, "euros": price})
	resprayed.emit(vehicle, color, bay.id)
	return line


## Nearly the colour on the tin.
func get_odd_shade(color: Color) -> Color:
	var hue := fposmod(color.h + random.randf_range(-1.0, 1.0) * data.clumsy_hue, 1.0)
	var change := data.clumsy_value * (1.0 if random.randf() < 0.5 else -1.0)
	# Black can only get lighter and white only darker.
	if color.v + change > 1.0 or color.v + change < 0.05:
		change = -change
	return Color.from_hsv(hue, clampf(color.s * random.randf_range(0.85, 1.0), 0.0, 1.0), clampf(color.v + change, 0.0, 1.0))


func _get_roy_line() -> String:
	if GameState.hero == ROY:
		return tr("GARAGE_ROY_SELF")
	if _next_roy_line < 0:
		_next_roy_line = random.randi() % maxi(data.roy_lines, 1)
	_next_roy_line = _next_roy_line % maxi(data.roy_lines, 1) + 1
	return tr("GARAGE_ROY_LINE_%d" % _next_roy_line)


# --- The bay --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_since_check += delta
	if _since_check >= CHECK_SECONDS:
		_since_check = 0.0
		_restore_colors()
		_update_visuals()
	var bay := find_bay()
	var vehicle := player.vehicle if bay != null else null
	if _declined != null and vehicle != _declined:
		_declined = null
		_is_stale = true
	if bay != _bay or vehicle != _bay_vehicle or _is_stale:
		_is_stale = false
		_bay = bay if bay != null and VehiclePaint.can_paint(vehicle) else null
		_bay_vehicle = vehicle
		_show_prompt(_get_prompt())


## The bay in which the vehicle of the player stands still. Not every vehicle can be painted, see VehiclePaint.
func find_bay() -> SprayBay:
	if not player.is_driving() or player.vehicle.linear_velocity.length() > data.stop_speed:
		return null
	for bay in bays:
		if bay.contains(player.vehicle):
			return bay
	return null


func _get_prompt() -> String:
	if _bay == null or _menu.is_open() or player.vehicle == _declined:
		return ""
	if not is_open(_bay):
		return tr("GARAGE_ROY_LOCKED") % get_missions_left()
	var price := get_price(player.vehicle, _bay)
	if price <= 0.0:
		return tr("GARAGE_PROMPT_FREE")
	return tr("GARAGE_PROMPT") % DutchFormat.euros(price)


func _show_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		EventBus.interaction_prompt_changed.emit(text)


func _on_player_exited(_left: RaycastVehicle) -> void:
	_prompt = ""


## Comes before the player, who would step out on the same key.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or _bay == null or _menu.is_open():
		return
	if player == null or not player.is_driving() or player.vehicle == _declined or not is_open(_bay):
		return
	get_viewport().set_input_as_handled()
	open_menu(_bay)


func open_menu(bay: SprayBay) -> void:
	var vehicle := player.vehicle
	if vehicle == null or _menu.is_open():
		return
	_menu_bay = bay
	var names := PackedStringArray()
	for color in data.colors:
		names.append(get_color_name(color))
	var price := get_price(vehicle, bay)
	var price_text := tr("GARAGE_FREE") if price <= 0.0 else tr("GARAGE_PRICE") % DutchFormat.euros(price)
	_show_prompt("")
	_is_stale = true
	_menu.open(bay.title, price_text, data.colors, names, data.find_same(VehiclePaint.get_color(vehicle)), vehicle)
	# After the menu the key is for stepping out again, until the vehicle moves.
	_declined = vehicle


func _on_color_chosen(color: Color) -> void:
	var vehicle := player.vehicle
	var bay := _menu_bay
	if vehicle == null or bay == null:
		_menu.close()
		return
	if data.find_same(_menu.get_color_before()) == data.find_same(color) and data.find_same(color) >= 0:
		_menu.show_status(tr("GARAGE_SAME_COLOR"))
		return
	var price := get_price(vehicle, bay)
	if not GameState.can_pay(price):
		_menu.show_status(tr("GARAGE_TOO_EXPENSIVE") % DutchFormat.euros(price))
		return
	var before := _menu.get_color_before()
	await _menu.play(data.spray_seconds, data.fade_seconds)
	var line := ""
	if is_instance_valid(vehicle):
		line = respray(vehicle, color, bay, before)
	await _menu.finish(data.fade_seconds)
	if not line.is_empty():
		EventBus.message_requested.emit(line)


# --- Kept colours and what is seen ----------------------------------------------------------

## Every vehicle gets its saved colour once, also one that joins later.
func _restore_colors() -> void:
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and vehicle.is_inside_tree() and not _restored.has(vehicle.get_instance_id()):
			_restored[vehicle.get_instance_id()] = true
			VehiclePaint.restore(vehicle)


func _update_visuals() -> void:
	for bay in bays:
		var distance := bay.global_position.distance_to(player.global_position)
		if distance < BUILD_DISTANCE:
			bay.set_built(true)
		elif distance > REMOVE_DISTANCE:
			bay.set_built(false)


func _add_bay(id: StringName, title: String, at: Transform3D, door_distance: float) -> SprayBay:
	var bay := SprayBay.new()
	bay.setup(id, title, at, data.bay_size, door_distance)
	add_child(bay)
	bays.append(bay)
	WorldPoints.register(id, at)
	return bay
