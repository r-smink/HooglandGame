class_name ShopMenu
extends CanvasLayer
## Buy menu. Pauses the game while it is open. Mouse, arrow keys and controller all work.

var _shop: Shop = null
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

@onready var _title: Label = %Title
@onready var _balance: Label = %Balance
@onready var _goods: VBoxContainer = %Goods
@onready var _status: Label = %Status
@onready var _close_button: Button = %Close


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func open(shop: Shop) -> void:
	if visible:
		return
	_shop = shop
	_title.text = tr("SHOP_" + String(shop.shop_id).to_upper())
	_status.text = ""
	for old in _goods.get_children():
		_goods.remove_child(old)
		old.queue_free()
	for item in shop.get_goods():
		var button := Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(_on_item_pressed.bind(item))
		_goods.add_child(button)
	_update_texts()
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	var first: Button = _goods.get_child(0)
	first.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


func _on_item_pressed(item: StringName) -> void:
	if _shop.buy(item):
		_status.text = tr("SHOP_BOUGHT") % Shop.get_item_name(item)
	else:
		_status.text = tr("SHOP_TOO_EXPENSIVE")
	_update_texts()


func _update_texts() -> void:
	_balance.text = tr("SHOP_BALANCE") % DutchFormat.euros(GameState.get_euros())
	var goods := _shop.get_goods()
	for i in goods.size():
		var button: Button = _goods.get_child(i)
		button.text = "%s   %s" % [DutchFormat.euros(PriceList.get_price(goods[i])), Shop.get_item_name(goods[i])]
		var owned := roundi(GameState.count_item(goods[i]))
		if owned > 0:
			button.text += "   " + tr("SHOP_OWNED") % owned
