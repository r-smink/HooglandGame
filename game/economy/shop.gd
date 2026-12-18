class_name Shop
extends Interactable
## A counter where the player can buy goods. The menu is opened by Economy.

@export var shop_id: StringName = &"peut"


func get_goods() -> Array[StringName]:
	return PriceList.get_shop_goods(shop_id)


func get_price(item: StringName) -> float:
	return PriceList.get_shop_price(shop_id, item)


func get_group(item: StringName) -> String:
	return PriceList.get_shop_group(shop_id, item)


## The name on the front of the building, or a text of our own for a shop without a door.
func get_title() -> String:
	var title := str(PriceList.get_shop(shop_id).get("title", ""))
	return title if not title.is_empty() else tr("SHOP_" + String(shop_id).to_upper())


## After a robbery the shop sells nothing to the player for the rest of the game day.
func is_refusing() -> bool:
	return ShopDays.is_robbed_today(shop_id)


## Returns false when there is not enough money.
func buy(item: StringName) -> bool:
	var price := get_price(item)
	if is_refusing() or not GameState.pay(price, get_item_name(item)):
		return false
	GameState.add_item(item)
	EventBus.game_event.emit(&"bought", {"item": item, "count": 1, "euros": price})
	return true


static func get_item_name(item: StringName) -> String:
	var name_in_data := str(PriceList.get_good(item).get("name", ""))
	return name_in_data if not name_in_data.is_empty() else String(TranslationServer.translate("ITEM_" + String(item).to_upper()))


## What eating an item does, for example "+25 gezondheid, +30 energie". Empty for things that are not food.
static func get_effect_text(item: StringName) -> String:
	if PriceList.is_old_food(item):
		return TranslationServer.translate("SHOP_EFFECT_OLD")
	var good := PriceList.get_good(item)
	var parts := PackedStringArray()
	if float(good.get("health", 0.0)) > 0.0:
		parts.append(String(TranslationServer.translate("SHOP_EFFECT_HEALTH")) % roundi(float(good["health"])))
	if float(good.get("stamina", 0.0)) > 0.0:
		parts.append(String(TranslationServer.translate("SHOP_EFFECT_STAMINA")) % roundi(float(good["stamina"])))
	return ", ".join(parts)


## Adds the zone in which the player can use the shop.
func add_zone(size: Vector3) -> void:
	collision_layer = PhysicsLayers.INTERACTION
	collision_mask = 0
	monitoring = false
	prompt_key = "PROMPT_SHOP"
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
