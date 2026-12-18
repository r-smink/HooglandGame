class_name AlarmHud
extends CanvasLayer
## What the alarm of a shop shows on screen: the countdown, the siren and the bar of holding the button at the till.

const RED := Color(0.95, 0.25, 0.2)
const AMBER := Color(1.0, 0.72, 0.2)
const WIDTH: float = 320.0

var _box: VBoxContainer = null
var _title: Label = null
var _bar: ProgressBar = null
var _hint: Label = null
var _hold_box: VBoxContainer = null
var _hold_text: Label = null
var _hold_bar: ProgressBar = null
var _flash: ColorRect = null


func _ready() -> void:
	layer = 6
	_flash = ColorRect.new()
	_flash.color = Color(RED, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.hide()
	add_child(_flash)
	_box = _create_box(Control.PRESET_CENTER_TOP, 84.0)
	_title = _create_label(_box, 30)
	_bar = _create_bar(_box)
	_hint = _create_label(_box, 18)
	_hold_box = _create_box(Control.PRESET_CENTER_BOTTOM, -220.0)
	_hold_text = _create_label(_hold_box, 20)
	_hold_bar = _create_bar(_hold_box)
	show_nothing()


func show_nothing() -> void:
	_box.hide()
	_flash.hide()


## `left` and `total` in seconds.
func show_countdown(left: float, total: float, hint: String) -> void:
	_box.show()
	_flash.hide()
	_bar.show()
	_title.text = tr("ALARM_COUNTDOWN") % ceili(maxf(left, 0.0))
	_title.modulate = AMBER.lerp(RED, 1.0 - clampf(left / maxf(total, 0.01), 0.0, 1.0))
	_bar.value = clampf(left / maxf(total, 0.01), 0.0, 1.0)
	_hint.text = hint


## `time` makes the text and the screen blink. `strength` is 0.0 far away and 1.0 in the shop.
func show_siren(time: float, strength: float, hint: String) -> void:
	_box.show()
	_bar.hide()
	_title.text = tr("ALARM_RINGING")
	_title.modulate = RED if fposmod(time, 0.6) < 0.3 else Color.WHITE
	_hint.text = hint
	_flash.visible = strength > 0.0
	_flash.color.a = 0.12 * strength * (0.5 + 0.5 * sin(time * TAU / 0.6))


## The bar of holding the button, hidden with a negative share.
func show_hold(text: String, share: float) -> void:
	_hold_box.visible = share >= 0.0
	_hold_text.text = text
	_hold_bar.value = clampf(share, 0.0, 1.0)


func is_showing_alarm() -> bool:
	return _box.visible


func is_showing_hold() -> bool:
	return _hold_box.visible


func get_title() -> String:
	return _title.text


func _create_box(preset: Control.LayoutPreset, top: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size.x = WIDTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	box.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	box.offset_left = -WIDTH * 0.5
	box.offset_right = WIDTH * 0.5
	box.offset_top = top
	box.offset_bottom = top
	box.grow_vertical = Control.GROW_DIRECTION_END
	return box


func _create_label(box: VBoxContainer, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
	label.add_theme_constant_override("outline_size", 6)
	box.add_child(label)
	return label


func _create_bar(box: VBoxContainer) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(WIDTH, 14.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	return bar
