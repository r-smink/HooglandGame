class_name WalletDisplay
extends Control
## Balance at the top right, with every payment floating below it for a moment.

const EARN_COLOR: Color = Color(0.62, 0.92, 0.5)
const PAY_COLOR: Color = Color(1.0, 0.62, 0.5)
const SHOW_SECONDS: float = 2.6
const FADE_SECONDS: float = 0.7
const MAX_CHANGES: int = 4

@onready var _balance: Label = %Balance
@onready var _changes: VBoxContainer = %Changes


func _ready() -> void:
	# An instanced Control can lose its anchors in the exported game.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_balance.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(_balance, 24.0, 76.0)
	_changes.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_place(_changes, 78.0, 240.0)
	EventBus.money_changed.connect(_on_money_changed)
	_balance.text = DutchFormat.euros(GameState.get_euros())


func _place(control: Control, top: float, bottom: float) -> void:
	control.offset_left = -648.0
	control.offset_right = -48.0
	control.offset_top = top
	control.offset_bottom = bottom


func _on_money_changed(euros: float, change: float, reason: String) -> void:
	_balance.text = DutchFormat.euros(euros)
	if is_zero_approx(change):
		return
	if _changes.get_child_count() >= MAX_CHANGES:
		var oldest := _changes.get_child(0)
		_changes.remove_child(oldest)
		oldest.queue_free()
	var line := Label.new()
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.text = DutchFormat.change(change) + ("" if reason.is_empty() else "  " + reason)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_theme_font_size_override("font_size", 26)
	line.add_theme_color_override("font_color", EARN_COLOR if change > 0.0 else PAY_COLOR)
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	line.add_theme_constant_override("outline_size", 8)
	_changes.add_child(line)
	var tween := line.create_tween()
	tween.tween_interval(SHOW_SECONDS)
	tween.tween_property(line, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(line.queue_free)
