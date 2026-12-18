class_name OpeningHours
extends RefCounted
## When a place is open. Shops, bars, gyms and the like close for the night, homes never do.
## The hours of a place are the field "hours": [open, close] in its data, or else those of its kind in the
## night shop data.

const DATA: NightShopData = preload("res://nightshop/data/night_shops.tres")
## Hours that mean: never closed.
const ALWAYS := Vector2i(0, 24)


## Kind of a place, empty for a home. `home` comes from HomeManager.load_homes().
static func get_kind(id: StringName, home: Dictionary) -> StringName:
	if DATA.kinds.has(id):
		return DATA.kinds[id]
	return &"shop" if home.get("shop", false) or home.has("hours") else &""


## Opening and closing hour of a place. ALWAYS for a home and for a shop that never closes.
static func get_hours(id: StringName, home: Dictionary) -> Vector2i:
	var own: Variant = home.get("hours")
	if own is Array and (own as Array).size() == 2 and _is_number((own as Array)[0]) and _is_number((own as Array)[1]):
		return _clean(Vector2i(int((own as Array)[0]), int((own as Array)[1])))
	var kind := get_kind(id, home)
	return _clean(DATA.hours.get(kind, ALWAYS)) if not kind.is_empty() else ALWAYS


## True for a place that is closed for a part of the day.
static func can_close(id: StringName, home: Dictionary) -> bool:
	return get_hours(id, home) != ALWAYS


static func is_open(hours: Vector2i, hour: float) -> bool:
	if hours == ALWAYS:
		return true
	hour = fposmod(hour, 24.0)
	if hours.x < hours.y:
		return hour >= hours.x and hour < hours.y
	return hour >= hours.x or hour < hours.y


## Game minutes until the place closes, INF when it is closed or never closes.
static func get_minutes_left(hours: Vector2i, hour: float) -> float:
	if hours == ALWAYS or not is_open(hours, hour):
		return INF
	return fposmod(float(hours.y) - fposmod(hour, 24.0), 24.0) * 60.0


## "08:00".
static func format(hour: int) -> String:
	return "%02d:00" % posmod(hour, 24)


static func _clean(hours: Vector2i) -> Vector2i:
	var result := Vector2i(posmod(hours.x, 24), posmod(hours.y, 24))
	return ALWAYS if result.x == result.y else result


static func _is_number(value: Variant) -> bool:
	return value is float or value is int
