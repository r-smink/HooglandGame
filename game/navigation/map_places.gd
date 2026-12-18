class_name MapPlaces
extends RefCounted
## The fixed places on the map of the phone: the home of the hero, fuel, shops, gyms, bars and the farm.
## Which kinds there are and their colors is in data/places.json. Shops come from the home data.

const FILE: String = "res://navigation/data/places.json"
const HOME: StringName = &"home"
const SHOP: StringName = &"shop"

static var _data: Dictionary = {}
static var _fixed: Array[Dictionary] = []


## Every place as {"id": StringName, "kind": StringName, "name": String (translated), "at": Vector3}. The home
## of the hero is first.
static func get_places(hero: StringName) -> Array[Dictionary]:
	_load()
	var places: Array[Dictionary] = []
	var home := HomeManager.get_home_start(hero).origin
	if home.is_finite():
		places.append({"id": HOME, "kind": HOME, "name": _translate("PHONE_MAP_PLACE_HOME"),
				"at": Vector3(home.x, 0.0, home.z)})
	places.append_array(_fixed)
	return places


## The kinds in the order of the legend.
static func get_kinds() -> Array[StringName]:
	_load()
	var kinds: Array[StringName] = []
	for kind: String in _get_dictionary("kinds"):
		kinds.append(StringName(kind))
	return kinds


static func get_kind_color(kind: StringName) -> Color:
	_load()
	var data: Variant = _get_dictionary("kinds").get(String(kind))
	return Color(str((data as Dictionary).get("color", "ffffff"))) if data is Dictionary else Color.WHITE


static func get_kind_name(kind: StringName) -> String:
	_load()
	var data: Variant = _get_dictionary("kinds").get(String(kind))
	return _translate(str((data as Dictionary).get("name", ""))) if data is Dictionary else ""


static func _load() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not parsed is Dictionary:
		push_error("Not a places file: " + FILE)
		_data = {"kinds": {}}
		return
	_data = parsed
	var places: Variant = _data.get("places")
	if places is Array:
		for place: Variant in places:
			if place is Dictionary:
				_add((place as Dictionary).get("id"), (place as Dictionary).get("kind"),
						_translate(str((place as Dictionary).get("name", ""))),
						WorldPoints.resolve((place as Dictionary).get("point")).origin)
	# Everything in the home data that is not a home is a shop, with the name on its sign.
	var households: Variant = JSON.parse_string(FileAccess.get_file_as_string(HomeManager.FILE))
	var shop_kinds := _get_dictionary("shop_kinds")
	var homes := HomeManager.load_homes()
	var ids: Array[StringName] = homes.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		return str(homes[a].get("sign", "")).naturalnocasecmp_to(str(homes[b].get("sign", ""))) < 0)
	for id in ids:
		if households is Dictionary and (households as Dictionary).has(String(id)):
			continue
		var home := homes[id]
		if not home.has("door") or str(home.get("sign", "")).is_empty():
			continue
		_add(id, shop_kinds.get(String(id), SHOP), str(home["sign"]), WorldPoints.resolve(home["door"]).origin)


static func _add(id: Variant, kind: Variant, place_name: String, at: Vector3) -> void:
	if at.is_finite() and not place_name.is_empty():
		_fixed.append({"id": StringName(str(id)), "kind": StringName(str(kind)), "name": place_name,
				"at": Vector3(at.x, 0.0, at.z)})


static func _get_dictionary(key: String) -> Dictionary:
	var value: Variant = _data.get(key)
	return value if value is Dictionary else {}


static func _translate(key: String) -> String:
	return String(TranslationServer.translate(key))
