class_name CrateMenu
extends CanvasLayer
## The crate at the home of the seller: pellets, and a scope for a good shot. Pauses the game while it is open.
## Mouse, arrow keys and controller all work through the ui_ actions.

const PANEL_COLOR := Color(0.05, 0.07, 0.07, 0.94)
const ROW_WIDTH: float = 520.0

var gun: AirGun = null

var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _pellets: Button = null
var _scope: Button = null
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
	_add_label(lines, tr("CRATE_TITLE"), 32, Color.WHITE)
	_pellets = _add_button(lines)
	_pellets.pressed.connect(func() -> void: _buy(gun.buy_pellets))
	_scope = _add_button(lines)
	_scope.pressed.connect(func() -> void: _buy(gun.buy_scope))
	_status = _add_label(lines, "", 20, Color(1, 0.85, 0.5))
	_status.custom_minimum_size = Vector2(ROW_WIDTH, 60)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close_button = _add_button(lines)
	_close_button.text = tr("CRATE_CLOSE")
	_close_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.pressed.connect(close)
	EventBus.message_requested.connect(_on_message_requested)


func open() -> void:
	if visible:
		return
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_fill()
	_status.text = tr("CRATE_HELP")
	_pellets.grab_focus()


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


func get_scope_button() -> Button:
	return _scope


func get_pellets_button() -> Button:
	return _pellets


func get_status() -> String:
	return _status.text


func _buy(sale: Callable) -> void:
	sale.call()
	_fill()


## What the rifle says about a sale is shown here, the line at the top of the screen stands still meanwhile.
func _on_message_requested(text: String) -> void:
	if visible:
		_status.text = text


func _fill() -> void:
	_pellets.text = tr("CRATE_PELLETS") % [gun.settings.tin_size, DutchFormat.euros(gun.get_tin_price()), gun.get_pellets()]
	var offer := gun.get_scope_offer()
	_scope.disabled = offer != AirGun.ScopeOffer.FOR_SALE
	if offer == AirGun.ScopeOffer.FOR_SALE:
		_scope.text = tr("CRATE_SCOPE") % DutchFormat.euros(gun.get_scope_price())
	elif offer == AirGun.ScopeOffer.SOLD:
		_scope.text = tr("CRATE_SCOPE_SOLD")
	else:
		_scope.text = tr("CRATE_SCOPE_LOCKED") % (tr("SCOPE_LOCKED") % Skills.get_unlock_level(Skills.SHOOTING, AirGun.SCOPE))
	if _scope.disabled and _scope.has_focus():
		_pellets.grab_focus()


func _add_button(parent: Control) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size.x = ROW_WIDTH
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.57, 0.57))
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
