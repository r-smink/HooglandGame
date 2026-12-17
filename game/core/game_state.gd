extends Node
## Everything that is saved: money, items, flags and finished missions. Autoload GameState.

const START_EUROS: float = 50.0

## Person id of the character the player chose, see Cast. Kept in extra, so old saves are Boone.
var hero: StringName:
	get:
		return StringName(str(extra.get("hero", "boone")))
	set(value):
		extra["hero"] = String(value)

var items: Dictionary[StringName, float] = {}
var flags: Dictionary[StringName, bool] = {}
var finished_missions: Dictionary[StringName, bool] = {}
## Free storage per system, for example fuel levels. Values must survive JSON.
var extra: Dictionary[String, Variant] = {}

var _cents: int = 0


func _init() -> void:
	reset()


func reset() -> void:
	items.clear()
	flags.clear()
	finished_missions.clear()
	extra.clear()
	_cents = roundi(START_EUROS * 100.0)


func get_euros() -> float:
	return _cents / 100.0


func earn(euros: float, reason: String = "") -> void:
	_change(roundi(euros * 100.0), reason)


func can_pay(euros: float) -> bool:
	return _cents >= roundi(euros * 100.0)


## Returns false and takes nothing when there is not enough money.
func pay(euros: float, reason: String = "") -> bool:
	if euros < 0.0 or not can_pay(euros):
		return false
	_change(-roundi(euros * 100.0), reason)
	return true


func count_item(item: StringName) -> float:
	return items.get(item, 0.0)


func add_item(item: StringName, count: float = 1.0) -> void:
	items[item] = count_item(item) + count
	EventBus.inventory_changed.emit(item, items[item])


## Returns false and takes nothing when there are not enough.
func take_item(item: StringName, count: float = 1.0) -> bool:
	if count_item(item) + 0.0001 < count:
		return false
	items[item] = maxf(count_item(item) - count, 0.0)
	if items[item] < 0.0001:
		items.erase(item)
	EventBus.inventory_changed.emit(item, count_item(item))
	return true


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false)


func set_flag(flag: StringName) -> void:
	if not has_flag(flag):
		flags[flag] = true
		EventBus.flag_set.emit(flag)


func is_finished(mission_id: StringName) -> bool:
	return finished_missions.get(mission_id, false)


func to_dictionary() -> Dictionary:
	return {
		"cents": _cents, "items": items.duplicate(), "flags": flags.keys(),
		"finished_missions": finished_missions.keys(), "extra": extra.duplicate(true),
	}


func from_dictionary(data: Dictionary) -> void:
	reset()
	_cents = int(data.get("cents", _cents))
	var saved_items: Dictionary = data.get("items", {})
	for item: String in saved_items:
		items[StringName(item)] = float(saved_items[item])
	for flag: String in data.get("flags", []):
		flags[StringName(flag)] = true
	for mission: String in data.get("finished_missions", []):
		finished_missions[StringName(mission)] = true
	var saved_extra: Dictionary = data.get("extra", {})
	for key: String in saved_extra:
		extra[key] = saved_extra[key]
	EventBus.money_changed.emit(get_euros(), 0.0, "")


func _change(cents: int, reason: String) -> void:
	_cents += cents
	EventBus.money_changed.emit(get_euros(), cents / 100.0, reason)
