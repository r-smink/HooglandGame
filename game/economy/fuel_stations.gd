class_name FuelStations
extends Node3D
## The fuel stations of data/fuel_stations.json. Peut stands in the scene of the economy, the others are built here:
## each at its world point, with its own name, prices and fuels. A station without staff has a pay terminal and no shop.

const FILE: String = "res://economy/data/fuel_stations.json"
const SCENE: String = "res://economy/fuel_station.tscn"
## A station far from the player does nothing.
const ACTIVE_DISTANCE: float = 80.0
const CHECK_SECONDS: float = 0.5

static var _infos: Array[Dictionary] = []

var player: Player = null

## Shared by every station that is built here: a car that the player takes from the street can be filled too.
var _vehicles: Array[RaycastVehicle] = []
var _stations: Dictionary[StringName, FuelStation] = {}
var _since_check: float = INF


func setup(parts: GameParts) -> void:
	if parts == null:
		return
	player = parts.player
	_vehicles = parts.vehicles.duplicate()


func _ready() -> void:
	EventBus.player_entered_vehicle.connect(_on_player_entered)
	var scene: PackedScene = load(SCENE)
	for info in get_infos():
		if info.get("built_in", false):
			continue
		var station: FuelStation = scene.instantiate()
		station.setup(info)
		station.player = player
		station.vehicles = _vehicles
		station.transform = WorldPoints.resolve(str(info["point"]))
		add_child(station)
		_stations[station.get_station_id()] = station


## Every station of the data file, Peut included.
static func get_infos() -> Array[Dictionary]:
	if _infos.is_empty():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_infos.assign(data["stations"])
	return _infos


## Empty for an unknown station.
static func get_info(id: StringName) -> Dictionary:
	for info in get_infos():
		if StringName(str(info["id"])) == id:
			return info
	return {}


## The price of a liter at a station. Without a price of its own the price list counts.
static func get_price(info: Dictionary, fuel: StringName) -> float:
	var prices: Dictionary = info.get("prices", {})
	return float(prices.get(String(fuel), PriceList.get_fuel_price(fuel)))


## A station without a list of fuels sells everything.
static func sells(info: Dictionary, fuel: StringName) -> bool:
	return not info.has("fuels") or String(fuel) in (info["fuels"] as Array)


static func is_manned(info: Dictionary) -> bool:
	return bool(info.get("manned", true))


## The shop of a station, empty for a station without staff.
static func get_shop(info: Dictionary) -> StringName:
	return StringName(str(info.get("shop", ""))) if is_manned(info) else &""


static func get_station_position(info: Dictionary) -> Vector3:
	return WorldPoints.resolve(str(info.get("point", ""))).origin


## The station that is nearest to a position, for hints. Empty without stations.
static func find_nearest(at: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for info in get_infos():
		var distance := get_station_position(info).distance_to(at)
		if distance < best_distance:
			best = info
			best_distance = distance
	return best


## For example "Esso aan de Bunschoterstraat".
static func get_nearest_place(at: Vector3) -> String:
	var info := find_nearest(at)
	return str(info.get("place", info.get("name", "")))


## A station that was built here, null for Peut and unknown ids.
func get_station(id: StringName) -> FuelStation:
	return _stations.get(id)


func _physics_process(delta: float) -> void:
	_since_check += delta
	if _since_check < CHECK_SECONDS or player == null:
		return
	_since_check = 0.0
	for id in _stations:
		var station := _stations[id]
		var is_near := station.global_position.distance_to(player.global_position) < ACTIVE_DISTANCE
		if is_near != station.is_physics_processing():
			station.set_physics_process(is_near or station.is_filling())


func _on_player_entered(vehicle: RaycastVehicle) -> void:
	if vehicle not in _vehicles:
		_vehicles.append(vehicle)
		vehicle.tree_exiting.connect(_vehicles.erase.bind(vehicle))
