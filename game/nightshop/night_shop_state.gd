class_name NightShopState
extends RefCounted
## What the hero did in closed shops tonight: which alarms are off, which shops are locked after an alarm and
## where the till and the shelves were emptied. A night runs from noon to noon, so it does not end at midnight.
## Saved in GameState.extra[KEY] as {"night": 3, "shops": {"ah": ["off", "till"]}}.

const KEY: String = "night_shops"
## The alarm of the shop was switched off.
const OFF: String = "off"
## The alarm went off: the app does not open this door again tonight.
const LOCKED: String = "locked"
const TILL: String = "till"
const GOODS: String = "goods"


## The number of the night: that of the day on which it started.
static func get_night() -> int:
	return DayNight.get_day() if DayNight.get_hour() >= 12.0 else DayNight.get_day() - 1


static func has(shop: StringName, mark: String) -> bool:
	var marks: Variant = _get_shops().get(String(shop))
	return marks is Array and (marks as Array).has(mark)


static func add(shop: StringName, mark: String) -> void:
	if has(shop, mark):
		return
	var shops := _get_shops()
	var marks: Array = shops[String(shop)] if shops.get(String(shop)) is Array else []
	marks.append(mark)
	shops[String(shop)] = marks


## Shops with this mark tonight.
static func get_shops(mark: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for shop: Variant in _get_shops():
		if has(StringName(str(shop)), mark):
			result.append(StringName(str(shop)))
	return result


## A new night, or a broken or old save, starts clean.
static func _get_shops() -> Dictionary:
	var state: Variant = GameState.extra.get(KEY)
	var night: Variant = (state as Dictionary).get("night") if state is Dictionary else null
	if not state is Dictionary or not (state as Dictionary).get("shops") is Dictionary \
			or not (night is float or night is int) or int(night) != get_night():
		state = {"night": get_night(), "shops": {}}
		GameState.extra[KEY] = state
	return (state as Dictionary)["shops"]
