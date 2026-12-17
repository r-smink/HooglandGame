class_name PriceList
extends RefCounted
## Prices of fuel and goods from data/prices.json.

const FILE: String = "res://economy/data/prices.json"

static var _data: Dictionary = {}


static func get_fuel_price(fuel: StringName) -> float:
	var prices: Dictionary = _get_data()["fuel_prices"]
	return float(prices[String(fuel)])


static func get_liters_per_second() -> float:
	return float(_get_data()["liters_per_second"])


static func get_jerrycan_liters() -> float:
	return float(_get_data()["jerrycan_liters"])


static func get_price(item: StringName) -> float:
	var goods: Dictionary = _get_data()["goods"]
	return float(goods[String(item)])


static func get_shop_goods(shop: StringName) -> Array[StringName]:
	var shops: Dictionary = _get_data()["shops"]
	return _to_names(shops[String(shop)])


## Edible goods in the order in which they are eaten.
static func get_food() -> Array[StringName]:
	return _to_names(_get_data()["food"])


static func get_food_seconds() -> float:
	return float(_get_data()["food_seconds"])


static func _get_data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func _to_names(values: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for value: String in values:
		names.append(StringName(value))
	return names
