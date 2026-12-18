class_name Economy
extends Node3D
## Everything about money in one scene: the pump, the shops, food and the saved game.

const LOW_FUEL_RATIO: float = 0.15
## Above this ratio the player needs nothing.
const FULL_RATIO: float = 0.995

@export var player: Player
@export var vehicles: Array[RaycastVehicle] = []

var _food_seconds: float = 0.0
var _low_fuel_vehicle: RaycastVehicle = null
## The counter of the Aldi, for older code that asks for it.
@warning_ignore("unused_private_class_variable")
var _supermarket: Shop:
	get:
		var counter := counters.get_counter(&"supermarket")
		return counter.shop if counter != null else null

@onready var station: FuelStation = %Station
@onready var save_game: SaveGame = %SaveGame
@onready var counters: ShopCounters = %Counters
@onready var _kiosk: Shop = %Kiosk
@onready var _menu: ShopMenu = %ShopMenu


func _ready() -> void:
	station.info = FuelStations.get_info(station.get_station_id())
	station.player = player
	station.vehicles = vehicles.duplicate()
	counters.player = player
	save_game.player = player
	save_game.vehicles = vehicles
	save_game.enabled = player != null and SaveGame.is_allowed(get_tree())
	save_game.load_state()
	_kiosk.interacted.connect(_on_shop_used.bind(_kiosk))
	counters.used.connect(_on_counter_used)
	EventBus.game_event.connect(_on_game_event)
	EventBus.player_entered_vehicle.connect(_on_player_entered)
	for vehicle in vehicles:
		vehicle.fuel_changed.connect(_warn_about_fuel.bind(vehicle))
		if vehicle.data.fuel_type == &"diesel":
			vehicle.add_child(JerrycanSpout.new(vehicle))


## A car that the player takes from the street can be filled too. It is not saved.
func _on_player_entered(vehicle: RaycastVehicle) -> void:
	if vehicle not in station.vehicles:
		station.vehicles.append(vehicle)
		vehicle.fuel_changed.connect(_warn_about_fuel.bind(vehicle))
		vehicle.tree_exiting.connect(station.vehicles.erase.bind(vehicle))
	_warn_about_fuel(vehicle)


## Throws the saved game away. Reload the main scene afterwards.
func start_new_game() -> void:
	save_game.enabled = false
	SaveGame.delete(save_game.path)
	GameState.reset()


func _physics_process(delta: float) -> void:
	if _food_seconds > 0.0:
		_food_seconds -= delta
		player.stamina.refill()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("eat"):
		eat()


## Eats the food that helps most with what the player lacks. Returns false when nothing was eaten.
func eat() -> bool:
	if player != null and not player.can_act():
		return false
	var food := choose_food()
	if food.is_empty():
		EventBus.message_requested.emit(tr("FOOD_NONE"))
		return false
	if player != null and _get_gain(food) <= 0.0:
		EventBus.message_requested.emit(tr("FOOD_FULL"))
		return false
	var is_sobering := Drunk.get_glasses() > 0.0 and Drunk.get_sobering(food) > 0.0
	GameState.take_item(food)
	if PriceList.is_old_food(food):
		_food_seconds = PriceList.get_food_seconds()
		if player != null:
			player.feed()
		EventBus.message_requested.emit(tr("FOOD_EATEN") % Shop.get_item_name(food))
	else:
		_apply_good(food)
		var effect := Shop.get_effect_text(food)
		if is_sobering:
			EventBus.message_requested.emit(tr("FOOD_SOBERING") % Shop.get_item_name(food))
		elif effect.is_empty():
			EventBus.message_requested.emit(tr("FOOD_EATEN_PLAIN") % Shop.get_item_name(food))
		else:
			EventBus.message_requested.emit(tr("FOOD_EATEN_EFFECT") % [Shop.get_item_name(food), effect])
	EventBus.game_event.emit(&"ate", {"item": food})
	return true


## Gives the player the health and stamina of a good.
func _apply_good(item: StringName) -> void:
	if player == null:
		return
	var good := PriceList.get_good(item)
	player.health.heal(float(good.get("health", 0.0)))
	var stamina := player.stamina
	stamina.current = minf(stamina.current + float(good.get("stamina", 0.0)), stamina.capacity)
	stamina.is_exhausted = stamina.is_exhausted and stamina.get_ratio() < stamina.restart_ratio


## A glass at the counter still does what the menu says.
func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"drank":
		_apply_good(StringName(str(data.get("item", ""))))


## The food in the pockets that gives most of what is missing, empty without food. The cheapest wins a draw.
func choose_food() -> StringName:
	var best: StringName = &""
	for food in PriceList.get_edible():
		if GameState.count_item(food) < 1.0:
			continue
		var is_better := _get_gain(food) > _get_gain(best) + 0.01
		var is_cheaper := is_equal_approx(_get_gain(food), _get_gain(best)) and PriceList.get_price(food) < PriceList.get_price(best)
		if best.is_empty() or is_better or is_cheaper:
			best = food
	return best


## How much health and stamina a food would really add now. Sobering up counts when there is something to sober.
func _get_gain(food: StringName) -> float:
	if player == null or food.is_empty():
		return 0.0
	return _get_body_gain(food) + minf(Drunk.get_sobering(food), Drunk.get_glasses()) * Drunk.DATA.sober_weight


func _get_body_gain(food: StringName) -> float:
	var health_room := player.health.capacity - player.health.current
	var stamina_room := player.stamina.capacity - player.stamina.current
	if health_room < player.health.capacity * (1.0 - FULL_RATIO):
		health_room = 0.0
	if stamina_room < player.stamina.capacity * (1.0 - FULL_RATIO):
		stamina_room = 0.0
	if PriceList.is_old_food(food):
		return minf(player.data.food_health, health_room) + stamina_room
	var good := PriceList.get_good(food)
	return minf(float(good["health"]), health_room) + minf(float(good["stamina"]), stamina_room)


func _on_shop_used(_user: Player, shop: Shop) -> void:
	_menu.open(shop)


## A shop that was robbed today sells nothing to the player.
func _on_counter_used(shop: Shop) -> void:
	if shop.is_refusing():
		EventBus.message_requested.emit(counters.get_counter(shop.shop_id).get_refusal())
	else:
		_menu.open(shop)


## Warns once when the tank of the player gets low, and again when it is empty.
func _warn_about_fuel(vehicle: RaycastVehicle) -> void:
	if player == null or player.vehicle != vehicle:
		return
	if vehicle.is_out_of_fuel():
		EventBus.message_requested.emit(_get_fuel_text("FUEL_EMPTY", vehicle.global_position))
	elif vehicle.get_fuel_ratio() >= LOW_FUEL_RATIO:
		_low_fuel_vehicle = null
	elif _low_fuel_vehicle != vehicle:
		_low_fuel_vehicle = vehicle
		EventBus.message_requested.emit(_get_fuel_text("FUEL_LOW", vehicle.global_position))


## Names the nearest station that stands in the world. Near Peut the text is the one it always was.
func _get_fuel_text(key: String, at: Vector3) -> String:
	var nearest: FuelStation = station
	for node in get_tree().get_nodes_in_group(FuelStation.GROUP):
		var other := node as FuelStation
		if other.global_position.distance_to(at) < nearest.global_position.distance_to(at):
			nearest = other
	if nearest.get_station_id() == FuelStation.DEFAULT_ID:
		return tr(key)
	return tr("STATION_" + key) % str(nearest.info.get("place", nearest.info.get("name", "")))
