class_name PriceList
extends RefCounted
## Prices of fuel and goods. Old goods come from data/prices.json, the goods of a shop that can be entered
## from its file in homes/shops/ or from data/<shop id>_goods.json.

const FILE: String = "res://economy/data/prices.json"
const FOLDER: String = "res://economy/data"
const GOODS_ENDING: String = "_goods.json"

static var _data: Dictionary = {}
## Shop id to {"goods": Array[StringName], "prices": {item: price}, "groups": {item: heading}, "till", "apron", "staff", "title", "door",
## "is_home"}.
static var _shops: Dictionary[StringName, Dictionary] = {}
## Item to {"name", "price", "health", "stamina", "alcohol", "sober"}.
static var _goods: Dictionary[StringName, Dictionary] = {}
## Shop id to a factor on all its prices, only while somebody set one.
static var _factors: Dictionary[StringName, float] = {}


static func get_fuel_price(fuel: StringName) -> float:
	var prices: Dictionary = _get_data()["fuel_prices"]
	return float(prices[String(fuel)])


static func get_liters_per_second() -> float:
	return float(_get_data()["liters_per_second"])


static func get_jerrycan_liters() -> float:
	return float(_get_data()["jerrycan_liters"])


## The usual price of an item, 0.0 when nobody sells it.
static func get_price(item: StringName) -> float:
	return float(get_good(item).get("price", 0.0))


## What an item is: "name" (empty for a name from the translations), "price", "health", "stamina",
## "alcohol" (glasses, drunk at the counter) and "sober" (glasses that it takes away).
static func get_good(item: StringName) -> Dictionary:
	_load()
	return _goods.get(item, {})


static func get_shop_goods(shop: StringName) -> Array[StringName]:
	var goods: Array[StringName] = []
	goods.assign(get_shop(shop).get("goods", []))
	return goods


## Heading above an item in the menu of a shop, or empty.
static func get_shop_group(shop: StringName, item: StringName) -> String:
	var groups: Dictionary = get_shop(shop).get("groups", {})
	return str(groups.get(item, ""))


## A shop may ask its own price. While a factor is set for the shop (see set_shop_factor) everything costs that many
## times as much.
static func get_shop_price(shop: StringName, item: StringName) -> float:
	var prices: Dictionary = get_shop(shop).get("prices", {})
	var price := float(prices.get(item, get_price(item)))
	return price if not _factors.has(shop) else snappedf(price * _factors[shop], 0.01)


## Makes everything in a shop cost `factor` times the usual price, until it is set back to 1. Not saved: who sets
## it (an evening with Jorben, for example) sets it back when it ends.
static func set_shop_factor(shop: StringName, factor: float) -> void:
	if is_equal_approx(factor, 1.0):
		_factors.erase(shop)
	else:
		_factors[shop] = factor


static func get_shop_factor(shop: StringName) -> float:
	return _factors.get(shop, 1.0)


static func get_shop(shop: StringName) -> Dictionary:
	_load()
	return _shops.get(shop, {})


## Shops inside a building: a home with "shop": true.
static func get_home_shops() -> Array[StringName]:
	_load()
	var ids: Array[StringName] = []
	for shop in _shops:
		if _shops[shop]["is_home"]:
			ids.append(shop)
	return ids


## Old food, in the order in which it is eaten. It heals the fixed amount of the player and gives a minute of energy.
static func get_food() -> Array[StringName]:
	return _to_names(_get_data()["food"])


static func get_food_seconds() -> float:
	return float(_get_data()["food_seconds"])


## The "food" list of prices.json decides. Take an item off that list and the numbers of the shops count for it.
static func is_old_food(item: StringName) -> bool:
	return item in get_food()


static func is_new_food(item: StringName) -> bool:
	var good := get_good(item)
	return not is_old_food(item) and not is_alcohol(item) \
			and (float(good.get("health", 0.0)) > 0.0 or float(good.get("stamina", 0.0)) > 0.0)


## Glasses of alcohol in one serving, 0.0 for everything else. Alcohol is drunk at the counter and never carried.
static func get_alcohol(item: StringName) -> float:
	return float(get_good(item).get("alcohol", 0.0))


static func is_alcohol(item: StringName) -> bool:
	return get_alcohol(item) > 0.0


## Everything that can be eaten with the eat button.
static func get_edible() -> Array[StringName]:
	_load()
	var edible: Array[StringName] = []
	for item in _goods:
		if is_new_food(item) or is_old_food(item) or Drunk.is_sobering_drink(item):
			edible.append(item)
	return edible


static func get_robbery(key: String) -> float:
	var robbery: Dictionary = _get_data()["robbery"]
	return float(robbery[key])


## Adds or replaces a shop. `data` has the format of a file in homes/shops/. Also used by tests.
static func add_shop(shop: StringName, data: Dictionary) -> void:
	_load()
	_add_shop(shop, data, true)


## Forgets everything, the files are read again when needed.
static func reload() -> void:
	_data = {}
	_shops.clear()
	_goods.clear()


static func _get_data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


static func _load() -> void:
	if not _shops.is_empty():
		return
	var data := _get_data()
	var prices: Dictionary = data["goods"]
	for item: String in prices:
		_goods[StringName(item)] = _to_good(prices[item] if prices[item] is Dictionary else {"price": prices[item]})
		_goods[StringName(item)]["is_old"] = true
	var old_shops: Dictionary = data["shops"]
	for shop: String in old_shops:
		_shops[StringName(shop)] = _create_shop(StringName(shop), {}, false)
		_shops[StringName(shop)]["goods"] = _to_names(old_shops[shop])
	var homes := HomeManager.load_homes()
	for home in homes:
		if homes[home].get("shop", false):
			_add_shop(home, homes[home], true)
	var aliases: Dictionary = data.get("goods_aliases", {})
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(GOODS_ENDING):
			_add_goods_file(FOLDER.path_join(file), str(aliases.get(file.trim_suffix(GOODS_ENDING), file.trim_suffix(GOODS_ENDING))))


static func _create_shop(shop: StringName, data: Dictionary, is_home: bool) -> Dictionary:
	var all_settings: Dictionary = _get_data().get("shop_settings", {})
	var settings: Dictionary = all_settings.get(String(shop), {})
	var goods: Array[StringName] = []
	return {
		"goods": goods, "prices": {}, "groups": {}, "is_home": is_home, "title": str(data.get("sign", "")), "door": str(data.get("door", "")),
		"till": float(data.get("till", settings.get("till", _get_data().get("default_till", 100.0)))),
		"apron": str(data.get("apron", settings.get("apron", _get_data().get("default_apron", "4d6b48")))),
		"staff": StringName(str(data.get("staff", settings.get("staff", "")))),
	}


## A shop without goods of its own keeps the goods it had.
static func _add_shop(shop: StringName, data: Dictionary, is_home: bool) -> void:
	var old: Dictionary = _shops.get(shop, {})
	_shops[shop] = _create_shop(shop, data, is_home or old.get("is_home", false))
	if data.get("goods") is Array and not (data["goods"] as Array).is_empty():
		_set_goods(shop, data["goods"])
	elif not old.is_empty():
		for key: String in ["goods", "prices", "groups"]:
			_shops[shop][key] = old[key]


static func _set_goods(shop: StringName, list: Array) -> void:
	var goods: Array[StringName] = []
	var prices: Dictionary = {}
	var groups: Dictionary = {}
	for entry: Variant in list:
		var item := StringName(str((entry as Dictionary).get("item", "")) if entry is Dictionary else str(entry))
		if item.is_empty() or item in goods:
			continue
		if entry is Dictionary:
			var good := _to_good(entry)
			_learn(item, good)
			if (entry as Dictionary).has("price"):
				prices[item] = good["price"]
			groups[item] = str((entry as Dictionary).get("group", ""))
		if not _goods.has(item):
			push_error("Shop %s sells %s, which has no price" % [shop, item])
			continue
		goods.append(item)
	_shops[shop]["goods"] = goods
	_shops[shop]["prices"] = prices
	_shops[shop]["groups"] = groups


## The first name and the first effect that are given for an item count everywhere: an item is one thing.
## Goods of prices.json keep their name from the translations.
static func _learn(item: StringName, good: Dictionary) -> void:
	if not _goods.has(item):
		_goods[item] = good
		return
	var known := _goods[item]
	if str(known["name"]).is_empty() and not known.has("is_old"):
		known["name"] = good["name"]
	if is_zero_approx(float(known["health"])) and is_zero_approx(float(known["stamina"])):
		known["health"] = good["health"]
		known["stamina"] = good["stamina"]
	for key: String in ["alcohol", "sober"]:
		if is_zero_approx(float(known.get(key, 0.0))):
			known[key] = good[key]


## A goods file is a list of goods, {"goods": [...]} with an optional "shop", "till", "apron" and "staff",
## or such a part per shop id.
static func _add_goods_file(path: String, shop_from_name: String) -> void:
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if content is Array:
		_add_goods_part(StringName(shop_from_name), {"goods": content})
	elif content is Dictionary and (content as Dictionary).get("goods") is Array:
		_add_goods_part(StringName(str((content as Dictionary).get("shop", shop_from_name))), content)
	elif content is Dictionary:
		for shop: String in content:
			if content[shop] is Dictionary and (content[shop] as Dictionary).get("goods") is Array:
				_add_goods_part(StringName(shop), content[shop])
	else:
		push_error("No goods in %s" % path)


static func _add_goods_part(shop: StringName, data: Dictionary) -> void:
	if not _shops.has(shop):
		_shops[shop] = _create_shop(shop, data, false)
	for key: String in ["till", "apron", "staff"]:
		if data.has(key):
			_shops[shop][key] = data[key]
	_shops[shop]["staff"] = StringName(str(_shops[shop]["staff"]))
	_set_goods(shop, data["goods"])


static func _to_good(entry: Dictionary) -> Dictionary:
	return {
		"name": str(entry.get("name", "")), "price": float(entry.get("price", 0.0)),
		"health": float(entry.get("health", 0.0)), "stamina": float(entry.get("stamina", 0.0)),
		"alcohol": float(entry.get("alcohol", 0.0)), "sober": float(entry.get("sober", 0.0)),
	}


static func _to_names(values: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for value: String in values:
		names.append(StringName(value))
	return names
