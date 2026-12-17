class_name FuelSale
extends RefCounted
## Counts the liters and the price of one visit to the pump.

var fuel: StringName
var price: float
var liters: float = 0.0


func _init(fuel_name: StringName, price_per_liter: float) -> void:
	fuel = fuel_name
	price = price_per_liter


## Red diesel is for the tractor only, and only when the pump may sell it.
static func choose_fuel(data: VehicleData, is_red_allowed: bool) -> StringName:
	if data.fuel_type == &"diesel" and data.type_id == &"tractor" and is_red_allowed:
		return &"red_diesel"
	return data.fuel_type


## Price so far, rounded to cents.
func get_euros() -> float:
	return roundi(liters * price * 100.0) / 100.0


## Sells what the wallet can still pay of the wanted liters, and returns how much that is.
func add(wanted: float, euros_in_wallet: float) -> float:
	var sold := clampf(euros_in_wallet / price - liters, 0.0, wanted)
	liters += sold
	return sold
