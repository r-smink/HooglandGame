class_name Shop
extends Interactable
## A counter where the player can buy goods. The menu is opened by Economy.

@export var shop_id: StringName = &"peut"


func get_goods() -> Array[StringName]:
	return PriceList.get_shop_goods(shop_id)


## Returns false when there is not enough money.
func buy(item: StringName) -> bool:
	var price := PriceList.get_price(item)
	if not GameState.pay(price, get_item_name(item)):
		return false
	GameState.add_item(item)
	EventBus.game_event.emit(&"bought", {"item": item, "count": 1, "euros": price})
	return true


static func get_item_name(item: StringName) -> String:
	return TranslationServer.translate("ITEM_" + String(item).to_upper())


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
