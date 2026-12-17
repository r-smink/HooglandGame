class_name Economy
extends Node3D
## Everything about money in one scene: the pump, the shops, food and the saved game.

const LOW_FUEL_RATIO: float = 0.15
const SUPERMARKET_POINT: StringName = &"home_supermarket_counter"
const SUPERMARKET_DISTANCE: float = 150.0
const CHECK_SECONDS: float = 1.0

@export var player: Player
@export var vehicles: Array[RaycastVehicle] = []

var _food_seconds: float = 0.0
var _since_check: float = 0.0
var _supermarket: Shop = null
var _low_fuel_vehicle: RaycastVehicle = null

@onready var station: FuelStation = %Station
@onready var save_game: SaveGame = %SaveGame
@onready var _kiosk: Shop = %Kiosk
@onready var _menu: ShopMenu = %ShopMenu


func _ready() -> void:
	station.player = player
	station.vehicles = vehicles.duplicate()
	save_game.player = player
	save_game.vehicles = vehicles
	save_game.enabled = player != null and SaveGame.is_allowed(get_tree())
	save_game.load_state()
	_kiosk.interacted.connect(_on_shop_used.bind(_kiosk))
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
	_since_check += delta
	if _since_check >= CHECK_SECONDS:
		_since_check = 0.0
		_place_supermarket()
	if _food_seconds > 0.0:
		_food_seconds -= delta
		player.stamina.refill()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("eat"):
		eat()


## Eats one piece of food. Gives health, and the player does not get tired for a while after that.
func eat() -> bool:
	if player != null and not player.can_act():
		return false
	for food in PriceList.get_food():
		if GameState.take_item(food):
			_food_seconds = PriceList.get_food_seconds()
			if player != null:
				player.feed()
			EventBus.message_requested.emit(tr("FOOD_EATEN") % Shop.get_item_name(food))
			return true
	EventBus.message_requested.emit(tr("FOOD_NONE"))
	return false


func _on_shop_used(_user: Player, shop: Shop) -> void:
	_menu.open(shop)


## The counter is known when the homes are built, so look for it when the player comes near.
func _place_supermarket() -> void:
	if player == null or not WorldPoints.has_point(SUPERMARKET_POINT):
		return
	var counter := WorldPoints.resolve(SUPERMARKET_POINT)
	var offset := counter.origin - player.global_position
	if Vector2(offset.x, offset.z).length() > SUPERMARKET_DISTANCE:
		return
	if _supermarket == null:
		_supermarket = Shop.new()
		_supermarket.shop_id = &"supermarket"
		_supermarket.add_zone(Vector3(3.0, 2.0, 3.0))
		_supermarket.interacted.connect(_on_shop_used.bind(_supermarket))
		add_child(_supermarket)
	_supermarket.global_transform = counter


## Warns once when the tank of the player gets low, and again when it is empty.
func _warn_about_fuel(vehicle: RaycastVehicle) -> void:
	if player == null or player.vehicle != vehicle:
		return
	if vehicle.is_out_of_fuel():
		EventBus.message_requested.emit(tr("FUEL_EMPTY"))
	elif vehicle.get_fuel_ratio() >= LOW_FUEL_RATIO:
		_low_fuel_vehicle = null
	elif _low_fuel_vehicle != vehicle:
		_low_fuel_vehicle = vehicle
		EventBus.message_requested.emit(tr("FUEL_LOW"))
