class_name GarageData
extends Resource
## Tunable values of the garages: prices, colours and places.

@export_group("Prices")
## Euros per kind of vehicle, see VehicleData.type_id.
@export var prices: Dictionary[StringName, float] = {}
## For a kind that is not in the list.
@export var default_price: float = 150.0

@export_group("Colours")
## Ids for the names in the translations: GARAGE_COLOR_<ID> and GARAGE_COLOR_<ID>_E.
@export var color_ids: Array[StringName] = []
@export var colors: Array[Color] = []
## A colour this close to one of the list counts as that colour.
@export var same_color_distance: float = 0.12

@export_group("Bay")
## Width and length in which the vehicle has to stand.
@export var bay_size: Vector2 = Vector2(3.6, 6.4)
## Slower than this, in m/s, the vehicle stands still.
@export var stop_speed: float = 0.6
@export var spray_seconds: float = 3.0
@export var fade_seconds: float = 0.5
@export var places: Array[GaragePlace] = []
@export var blip_color: Color = Color(0.95, 0.55, 0.85)

@export_group("Roy")
## Share of all missions that has to be finished before the player may spray at Roy's home.
@export_range(0.0, 1.0) var unlock_share: float = 0.5
## Place of the bay seen from where the car of Roy is parked, and its turn in degrees.
@export var roy_offset: Vector3 = Vector3(-6.0, 0.0, 2.1)
@export var roy_turn_degrees: float = 90.0
## Chance that the colour comes out a bit different, and how much: share of the hue circle and of the brightness.
@export_range(0.0, 1.0) var clumsy_chance: float = 0.35
@export var clumsy_hue: float = 0.035
@export var clumsy_value: float = 0.14
## Lines of Roy when somebody else is the hero: GARAGE_ROY_LINE_1 and so on.
@export var roy_lines: int = 4


func get_price(type_id: StringName) -> float:
	return prices.get(type_id, default_price)


## Index of the colour of the list that looks most like a colour.
func find_nearest(color: Color) -> int:
	var best := -1
	var best_distance := INF
	for i in colors.size():
		var distance := get_distance(colors[i], color)
		if distance < best_distance:
			best = i
			best_distance = distance
	return best


## Index of the colour of the list that a colour is, or -1 for a colour of its own.
func find_same(color: Color) -> int:
	var nearest := find_nearest(color)
	return nearest if nearest >= 0 and get_distance(colors[nearest], color) <= same_color_distance else -1


static func get_distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
