class_name FuelStation
extends Node3D
## Fills vehicles and jerrycans. The player holds a key at the pump, on foot or behind the wheel.

const VEHICLE_REACH: float = 7.0
const STANDING_SPEED: float = 0.5
## Room in the tank below which it counts as full.
const FULL_MARGIN: float = 0.01
const RED_HINT_KEY: String = "red_diesel_hint"
const BLIP_COLOR: Color = Color(0.25, 0.75, 0.5)
const GROUP: StringName = &"fuel_stations"
const DEFAULT_ID: StringName = &"peut"

var player: Player
var vehicles: Array[RaycastVehicle] = []
## What data/fuel_stations.json says about this station: its id, name, fuels and prices. Empty is Peut as it always was.
var info: Dictionary = {}

var _sale: FuelSale = null
var _vehicle: RaycastVehicle = null
## The key that must stay pressed during the sale.
var _action: StringName = &""
var _drive_prompt: String = ""

@onready var _model: FuelStationModel = %Model
@onready var _pumps: Array[Interactable] = [%PumpNorth, %PumpSouth]


## Makes this the station of `station_info`. Call it before the station enters the tree, so the model is built for it.
func setup(station_info: Dictionary) -> void:
	info = station_info
	name = "Station" + String(get_station_id()).to_pascal_case()
	(get_node("Model") as FuelStationModel).settings = station_info


func _ready() -> void:
	add_to_group(GROUP)
	for pump in _pumps:
		pump.interacted.connect(_on_pump_used.bind(pump))
	EventBus.player_exited_vehicle.connect(_on_player_exited)
	EventBus.blip_changed.emit.call_deferred(get_station_id(), global_position, BLIP_COLOR)


func _exit_tree() -> void:
	_stop()


func is_filling() -> bool:
	return _sale != null


func get_station_id() -> StringName:
	return StringName(str(info.get("id", DEFAULT_ID)))


## The price of a liter here. A station may ask its own price, else the price list counts.
func get_fuel_price(fuel: StringName) -> float:
	return FuelStations.get_price(info, fuel)


func sells(fuel: StringName) -> bool:
	return FuelStations.sells(info, fuel)


## The nearest parked vehicle at this pump, one that can take fuel before one that is full.
func find_vehicle(at: Vector3) -> RaycastVehicle:
	var best: RaycastVehicle = null
	var best_distance := INF
	for vehicle in vehicles:
		var distance := vehicle.global_position.distance_to(at)
		if distance > VEHICLE_REACH or vehicle.has_driver or vehicle.data.fuel_capacity <= 0.0:
			continue
		if _is_full(vehicle):
			distance += VEHICLE_REACH
		if distance < best_distance:
			best = vehicle
			best_distance = distance
	return best


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if _sale != null:
		_fill(delta)
	elif _can_fill_from_seat() and Input.is_action_just_pressed("refuel"):
		_start(player.vehicle, &"refuel")
	_update_prompts()


func _on_pump_used(_user: Player, pump: Interactable) -> void:
	if _sale != null:
		return
	# A station that rested because nobody was near works again.
	set_physics_process(true)
	var vehicle := find_vehicle(pump.global_position)
	if _wants_jerrycan(vehicle):
		_fill_jerrycan()
	elif vehicle != null:
		_start(vehicle, &"interact")
	else:
		EventBus.message_requested.emit(tr("PUMP_NO_VEHICLE"))


func _can_fill_from_seat() -> bool:
	if not player.is_driving() or player.vehicle.data.fuel_capacity <= 0.0:
		return false
	return player.vehicle.linear_velocity.length() < STANDING_SPEED \
			and _get_pump_distance(player.vehicle.global_position) <= VEHICLE_REACH


func _get_pump_distance(at: Vector3) -> float:
	return minf(_pumps[0].global_position.distance_to(at), _pumps[1].global_position.distance_to(at))


func _start(vehicle: RaycastVehicle, action: StringName) -> void:
	if _is_full(vehicle):
		EventBus.message_requested.emit(tr("PUMP_FULL"))
		return
	if vehicle.data.type_id == &"tractor":
		_show_red_hint()
	_vehicle = vehicle
	_action = action
	var fuel := _choose_fuel(vehicle)
	_sale = FuelSale.new(fuel, get_fuel_price(fuel))


func _fill(delta: float) -> void:
	if not Input.is_action_pressed(_action) or not _is_still_at_pump():
		_stop()
		return
	var wanted := minf(PriceList.get_liters_per_second() * delta, _get_room(_vehicle))
	var sold := _sale.add(wanted, GameState.get_euros())
	_vehicle.add_fuel(sold)
	_model.show_sale(_sale.liters, _sale.get_euros())
	if sold < wanted - 0.0001:
		EventBus.message_requested.emit(tr("PUMP_NO_MONEY"))
		_stop()
	elif _is_full(_vehicle):
		EventBus.message_requested.emit(tr("PUMP_FULL"))
		_stop()


func _is_still_at_pump() -> bool:
	if _action == &"refuel":
		return player.vehicle == _vehicle and _can_fill_from_seat()
	return not player.is_driving() and not _vehicle.has_driver \
			and _get_pump_distance(player.global_position) < VEHICLE_REACH * 0.5


## Pays for what is in the tank.
func _stop() -> void:
	if _sale == null:
		return
	var sale := _sale
	_sale = null
	if sale.liters <= 0.0:
		return
	GameState.pay(sale.get_euros(), _get_fuel_name(sale.fuel))
	_send_event(sale.fuel, sale.liters, sale.get_euros(), _vehicle.data.type_id)


func _wants_jerrycan(vehicle: RaycastVehicle) -> bool:
	return GameState.count_item(&"jerrycan") >= 1.0 and (vehicle == null or vehicle.data.type_id != &"tractor")


func _fill_jerrycan() -> void:
	var fuel := &"red_diesel" if _may_sell_red() else &"diesel"
	var liters := PriceList.get_jerrycan_liters()
	var euros := liters * get_fuel_price(fuel)
	if not GameState.pay(euros, tr("JERRYCAN_REASON")):
		EventBus.message_requested.emit(tr("JERRYCAN_TOO_EXPENSIVE") % DutchFormat.euros(euros))
		return
	GameState.take_item(&"jerrycan")
	GameState.add_item(&"diesel_can")
	_model.show_sale(liters, euros)
	EventBus.message_requested.emit(tr("JERRYCAN_FILLED"))
	_send_event(fuel, liters, euros, &"jerrycan")


func _send_event(fuel: StringName, liters: float, euros: float, vehicle: StringName) -> void:
	EventBus.game_event.emit(&"fuel_bought", {
		"fuel": fuel, "liters": liters, "euros": euros, "vehicle": vehicle})


## Told once, until the pump may sell red diesel.
func _show_red_hint() -> void:
	if not sells(&"red_diesel") or GameState.has_flag(&"red_diesel") or GameState.extra.has(RED_HINT_KEY):
		return
	GameState.extra[RED_HINT_KEY] = true
	EventBus.message_requested.emit(tr("PUMP_RED_HINT"))


func _choose_fuel(vehicle: RaycastVehicle) -> StringName:
	return FuelSale.choose_fuel(vehicle.data, _may_sell_red())


## Red diesel is old stock of Peut. The other stations do not have it.
func _may_sell_red() -> bool:
	return GameState.has_flag(&"red_diesel") and sells(&"red_diesel")


func _get_room(vehicle: RaycastVehicle) -> float:
	return vehicle.data.fuel_capacity - vehicle.fuel_liters


func _is_full(vehicle: RaycastVehicle) -> bool:
	return _get_room(vehicle) < FULL_MARGIN


func _get_fuel_name(fuel: StringName) -> String:
	return tr("FUEL_" + String(fuel).to_upper())


func _update_prompts() -> void:
	for pump in _pumps:
		pump.prompt_key = _get_pump_prompt(pump)
	var prompt := ""
	if player.is_driving():
		if _sale != null:
			prompt = _get_sale_text()
		elif _can_fill_from_seat():
			prompt = tr("PUMP_PROMPT_FUEL") % ["T", _get_fuel_name(_choose_fuel(player.vehicle))]
	if prompt != _drive_prompt:
		_drive_prompt = prompt
		EventBus.interaction_prompt_changed.emit(prompt)


## On foot the player shows the prompt of the pump.
func _on_player_exited(_left_vehicle: RaycastVehicle) -> void:
	if not _drive_prompt.is_empty():
		_drive_prompt = ""
		EventBus.interaction_prompt_changed.emit("")


func _get_pump_prompt(pump: Interactable) -> String:
	if _sale != null:
		return _get_sale_text()
	if _get_pump_distance(player.global_position) > VEHICLE_REACH:
		return "PUMP_PROMPT"
	var vehicle := find_vehicle(pump.global_position)
	if _wants_jerrycan(vehicle):
		return "PUMP_PROMPT_JERRYCAN"
	if vehicle == null:
		return "PUMP_PROMPT"
	return tr("PUMP_PROMPT_FUEL") % ["E", _get_fuel_name(_choose_fuel(vehicle))]


func _get_sale_text() -> String:
	return tr("PUMP_RUNNING") % [
		_get_fuel_name(_sale.fuel), DutchFormat.liters(_sale.liters), DutchFormat.euros(_sale.get_euros())]
