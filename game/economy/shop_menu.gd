class_name ShopMenu
extends CanvasLayer
## Buy menu. Pauses the game while it is open. Mouse, arrow keys and controller all work.

const ROW_HEIGHT: float = 46.0
const MAX_ROWS: int = 12

var _shop: Shop = null
var _buttons: Array[Button] = []
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

@onready var _title: Label = %Title
@onready var _balance: Label = %Balance
@onready var _goods: VBoxContainer = %Goods
@onready var _scroll: ScrollContainer = %Scroll
@onready var _status: Label = %Status
@onready var _close_button: Button = %Close


func _ready() -> void:
	hide()
	_close_button.pressed.connect(close)


func open(shop: Shop) -> void:
	if visible or shop.get_goods().is_empty():
		return
	_shop = shop
	_title.text = shop.get_title()
	_status.text = ""
	for old in _goods.get_children():
		_goods.remove_child(old)
		old.queue_free()
	_buttons.clear()
	var group := ""
	for item in shop.get_goods():
		if shop.get_group(item) != group:
			group = shop.get_group(item)
			_goods.add_child(_create_heading(group))
		var button := Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(_on_item_pressed.bind(item))
		_goods.add_child(button)
		_buttons.append(button)
	_scroll.custom_minimum_size.y = ROW_HEIGHT * mini(_goods.get_child_count(), MAX_ROWS)
	_update_texts()
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_buttons[0].grab_focus()


func _create_heading(text: String) -> Label:
	var heading := Label.new()
	heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	heading.text = text
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", Color(0.72, 0.9, 0.62))
	return heading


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
	var glasses := Drunk.get_glasses()
	if _shop.is_cut_off(item):
		_status.text = tr("BAR_REFUSED")
	elif _shop.buy(item):
		_status.text = Shop.get_served_text(item, glasses) if PriceList.is_alcohol(item) \
				else tr("SHOP_BOUGHT") % Shop.get_item_name(item)
	else:
		_status.text = tr("SHOP_TOO_EXPENSIVE")
	_update_texts()


func _update_texts() -> void:
	_balance.text = tr("SHOP_BALANCE") % DutchFormat.euros(GameState.get_euros())
	var goods := _shop.get_goods()
	for i in goods.size():
		var button := _buttons[i]
		button.text = "%s   %s" % [DutchFormat.euros(_shop.get_price(goods[i])), Shop.get_item_name(goods[i])]
		var effect := Shop.get_effect_text(goods[i])
		if not effect.is_empty():
			button.text += "   (%s)" % effect
		var owned := roundi(GameState.count_item(goods[i]))
		if owned > 0:
			button.text += "   " + tr("SHOP_OWNED") % owned
