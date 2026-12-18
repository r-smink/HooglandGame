class_name Safe
extends RefCounted
## What lies in the safe of every home. Saved in GameState.extra["safe"][household] as
## {"cents": whole number, "items": {item: count}}, old saves start with empty safes.

const KEY: String = "safe"
## The safe of the farm of Henk stands in the hall of the farmhouse, the home "farm" in homes.json. The hero may use it.
## The key never changed, so old saves keep what lies in it.
const FARM: StringName = &"farm"
## Money moves in notes of this many euros, or all at once.
const MONEY_STEP: float = 10.0


static func get_items(household: StringName) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	var stored: Dictionary = _read(household).get("items", {})
	for item: String in stored:
		if float(stored[item]) > 0.0001:
			result[StringName(item)] = float(stored[item])
	return result


static func count_item(household: StringName, item: StringName) -> float:
	return get_items(household).get(item, 0.0)


static func get_euros(household: StringName) -> float:
	return int(_read(household).get("cents", 0)) / 100.0


## Puts items of the player in the safe. `locked` is how many of them belong to a running mission.
## Returns how many were moved.
static func put_item(household: StringName, item: StringName, count: float, locked: float = 0.0) -> float:
	var moved := minf(count, GameState.count_item(item) - locked)
	if moved <= 0.0001 or not GameState.take_item(item, moved):
		return 0.0
	_change_item(household, item, moved)
	return moved


## Gives items from the safe back to the player. Returns how many were moved.
static func take_item(household: StringName, item: StringName, count: float) -> float:
	var moved := minf(count, count_item(household, item))
	if moved <= 0.0001:
		return 0.0
	_change_item(household, item, -moved)
	GameState.add_item(item, moved)
	return moved


static func put_euros(household: StringName, euros: float) -> float:
	var moved := minf(euros, GameState.get_euros())
	if moved < 0.005 or not GameState.pay(moved):
		return 0.0
	_change_cents(household, roundi(moved * 100.0))
	return moved


static func take_euros(household: StringName, euros: float) -> float:
	var moved := minf(euros, get_euros(household))
	if moved < 0.005:
		return 0.0
	_change_cents(household, -roundi(moved * 100.0))
	GameState.earn(moved)
	return moved


static func _read(household: StringName) -> Dictionary:
	var safes: Dictionary = GameState.extra.get(KEY, {})
	return safes.get(String(household), {})


static func _open(household: StringName) -> Dictionary:
	if not GameState.extra.has(KEY):
		GameState.extra[KEY] = {}
	var safes: Dictionary = GameState.extra[KEY]
	if not safes.has(String(household)):
		safes[String(household)] = {"cents": 0, "items": {}}
	return safes[String(household)]


static func _change_item(household: StringName, item: StringName, change: float) -> void:
	var content := _open(household)
	if not content.has("items"):
		content["items"] = {}
	var items: Dictionary = content["items"]
	var count := float(items.get(String(item), 0.0)) + change
	if count > 0.0001:
		items[String(item)] = count
	else:
		items.erase(String(item))


static func _change_cents(household: StringName, change: int) -> void:
	var content := _open(household)
	content["cents"] = maxi(int(content.get("cents", 0)) + change, 0)
