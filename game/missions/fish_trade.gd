class_name FishTrade
extends RefCounted
## Sells the fish in the pockets per kilo. An item is one fish; what each one weighs is noted when it is caught.

const FILE: String = "res://missions/fish_prices.json"
## Kilos of every fish in the pockets, per kind, oldest first. In GameState.extra.
const CATCH_KEY: String = "catch"

static var _data: Dictionary = {}


## Person id of who buys fish.
static func get_buyer() -> StringName:
	return StringName(str(_get_data().get("buyer", "")))


static func get_kinds() -> Array[StringName]:
	var kinds: Array[StringName] = []
	for fish: String in _get_data().get("euros_per_kilo", {}):
		kinds.append(StringName(fish))
	return kinds


static func get_price(fish: StringName) -> float:
	return float((_get_data().get("euros_per_kilo", {}) as Dictionary).get(String(fish), 0.0))


## Call this for every fish_caught event.
static func note_catch(fish: StringName, kilos: float) -> void:
	if get_price(fish) <= 0.0 or kilos <= 0.0:
		return
	var noted: Dictionary = GameState.extra.get_or_add(CATCH_KEY, {})
	var weights: Array = noted.get_or_add(String(fish), [])
	weights.append(kilos)


## Kilos of one kind in the pockets. A fish that was not weighed counts as a usual one.
static func get_kilos(fish: StringName) -> float:
	var count := GameState.count_item(fish)
	# A count with a fraction is already a weight.
	if absf(count - roundf(count)) > 0.01:
		return count
	var weights: Array = (GameState.extra.get(CATCH_KEY, {}) as Dictionary).get(String(fish), [])
	var usual := float((_get_data().get("usual_kilos", {}) as Dictionary).get(String(fish), 1.0))
	var kilos := 0.0
	# The oldest fish went first, as bait or into a mission.
	for index in roundi(count):
		var at := weights.size() - 1 - index
		kilos += float(weights[at]) if at >= 0 else usual
	return kilos


static func get_worth() -> float:
	var euros := 0.0
	for fish in get_kinds():
		euros += snappedf(get_kilos(fish) * get_price(fish), 0.01)
	return euros


## Sells every fish in the pockets. Returns {"kilos": float, "euros": float}.
static func sell_all() -> Dictionary:
	var sale := {"kilos": 0.0, "euros": 0.0}
	for fish in get_kinds():
		var count := GameState.count_item(fish)
		if count <= 0.0:
			continue
		var kilos := get_kilos(fish)
		var euros := snappedf(kilos * get_price(fish), 0.01)
		GameState.take_item(fish, count)
		(GameState.extra.get(CATCH_KEY, {}) as Dictionary).erase(String(fish))
		GameState.earn(euros, TranslationServer.translate("FISH_SALE_REASON"))
		EventBus.game_event.emit(&"sold", {"item": String(fish), "count": count, "kilos": kilos, "euros": euros})
		sale["kilos"] += kilos
		sale["euros"] += euros
	return sale


static func _get_data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data
