class_name HarryShop
extends CanvasLayer
## The bag of Harry after the trade: a box of rounds for the pistol. Pauses the game while it is open, like the crate
## of Roy. Mouse, arrow keys and controller all work through the ui_ actions. The price is in airgun/data/pistol.tres.

const PANEL_COLOR := Color(0.06, 0.08, 0.1, 0.94)
const ROW_WIDTH: float = 520.0

var settings: PistolData = null

var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _rounds: Button = null
var _status: Label = null
var _close_button: Button = null


func _init() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24.0)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 12)
	panel.add_child(lines)
	_add_label(lines, tr("HARRY_SHOP_TITLE"), 32, Color.WHITE)
	_rounds = _add_button(lines)
	_rounds.pressed.connect(func() -> void:
		buy()
		_fill())
	_status = _add_label(lines, "", 20, Color(1, 0.85, 0.5))
	_status.custom_minimum_size = Vector2(ROW_WIDTH, 60)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close_button = _add_button(lines)
	_close_button.text = tr("CRATE_CLOSE")
	_close_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.pressed.connect(close)
	EventBus.message_requested.connect(_on_message_requested)


## A box of rounds. Returns false when the money is not enough.
static func buy_rounds(data: PistolData) -> bool:
	if not GameState.pay(data.box_price, String(TranslationServer.translate("ITEM_PISTOL_AMMO"))):
		EventBus.message_requested.emit(
				String(TranslationServer.translate("PISTOL_ROUNDS_TOO_EXPENSIVE")) % DutchFormat.euros(data.box_price))
		return false
	GameState.add_item(AirGun.PISTOL_AMMO, data.box_size)
	EventBus.game_event.emit(&"bought", {"item": AirGun.PISTOL_AMMO, "count": data.box_size, "euros": data.box_price})
	EventBus.message_requested.emit(String(TranslationServer.translate("PISTOL_ROUNDS_BOUGHT"))
			% [data.box_size, DutchFormat.euros(data.box_price), floori(GameState.count_item(AirGun.PISTOL_AMMO) + 0.0001)])
	return true


func buy() -> bool:
	return buy_rounds(settings)


func open() -> void:
	if visible:
		return
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_fill()
	_status.text = tr("HARRY_SHOP_HELP")
	_rounds.grab_focus()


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


func get_status() -> String:
	return _status.text


func _on_message_requested(text: String) -> void:
	if visible:
		_status.text = text


func _fill() -> void:
	_rounds.text = tr("HARRY_SHOP_ROUNDS") % [settings.box_size, DutchFormat.euros(settings.box_price),
			floori(GameState.count_item(AirGun.PISTOL_AMMO) + 0.0001)]


func _add_button(parent: Control) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size.x = ROW_WIDTH
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 22)
	parent.add_child(button)
	return button


func _add_label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
