class_name FarmStand
extends Node3D
## A place that buys what the farm makes. The front is -Z.

## "tank" buys milk, "coop" buys the harvest.
@export_enum("tank", "coop") var kind: String = "tank"

var settings: FarmData

@onready var _zone: Interactable = $Zone


func _ready() -> void:
	_zone.interacted.connect(func(_player: Player) -> void: sell_all())


func get_prices() -> Dictionary[StringName, float]:
	return settings.tank_prices if kind == "tank" else settings.coop_prices


## Sells everything that this place buys. Returns the earned amount.
func sell_all() -> float:
	var prices := get_prices()
	var total := 0.0
	var parts: PackedStringArray = []
	for item in prices:
		var count := GameState.count_item(item)
		if count <= 0.0 or not GameState.take_item(item, count):
			continue
		var euros := roundf(count * prices[item] * 100.0) / 100.0
		total += euros
		parts.append(tr("FARM_AMOUNT_" + String(item).to_upper()) % count)
		GameState.earn(euros, tr("FARM_SOLD_REASON"))
		EventBus.game_event.emit(&"sold", {"item": item, "count": count, "euros": euros})
	if parts.is_empty():
		EventBus.message_requested.emit(tr("FARM_NO_MILK" if kind == "tank" else "FARM_NO_HARVEST"))
	else:
		EventBus.message_requested.emit(tr("FARM_SOLD") % [", ".join(parts), ("%.2f" % total).replace(".", ",")])
	return total
