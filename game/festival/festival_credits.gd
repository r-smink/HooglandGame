class_name FestivalCredits
extends CanvasLayer
## Short credits after the last night, over the festival terrain at sunrise. The lines roll up over a dark band in
## the lower half of the screen, so the field stays in sight. E, Escape or the time ends them.

signal closed

## Above the HUD and the minigames, below the phone.
const LAYER: int = 45
const BAND_COLOR := Color(0.04, 0.03, 0.08, 0.62)
const TITLE_COLOR := Color(1.0, 0.82, 0.35)
const HEAD_COLOR := Color(0.86, 0.7, 1.0)
const TEXT_COLOR := Color(1, 1, 1)
const SIZES: Dictionary[String, int] = {"title": 46, "head": 24, "text": 26, "gap": 18, "line": 24}
const LINE_GAP: float = 10.0
## Share of the screen height that the band takes.
const BAND_SHARE: float = 0.62

var seconds: float = 30.0
var elapsed: float = 0.0

var _band: ColorRect = null
var _roll: VBoxContainer = null
var _is_closed: bool = false


## lines: [[kind, text], ...] with kind "title", "head", "text", "gap", or "line" for something somebody says.
func _init(lines: Array = [], total_seconds: float = 30.0) -> void:
	layer = LAYER
	seconds = maxf(total_seconds, 1.0)
	_band = ColorRect.new()
	_band.color = BAND_COLOR
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.anchor_left = 0.0
	_band.anchor_right = 1.0
	_band.anchor_top = 1.0 - BAND_SHARE
	_band.anchor_bottom = 1.0
	_band.clip_contents = true
	add_child(_band)
	_roll = VBoxContainer.new()
	_roll.add_theme_constant_override("separation", roundi(LINE_GAP))
	_roll.anchor_left = 0.0
	_roll.anchor_right = 1.0
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_roll)
	for line: Variant in lines:
		if line is Array and (line as Array).size() >= 2:
			_add_line(str(line[0]), str(line[1]))


func get_line_count() -> int:
	return _roll.get_child_count()


func is_closed() -> bool:
	return _is_closed


func _process(delta: float) -> void:
	if _is_closed:
		return
	elapsed += delta
	var height := _band.size.y
	var travel := height + _roll.get_combined_minimum_size().y
	_roll.position.y = height - travel * clampf(elapsed / seconds, 0.0, 1.0)
	if elapsed >= seconds:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if _is_closed:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _is_closed:
		return
	_is_closed = true
	closed.emit()
	queue_free()


func _add_line(kind: String, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", SIZES.get(kind, SIZES["text"]))
	var color := TEXT_COLOR
	if kind == "title":
		color = TITLE_COLOR
	elif kind == "head":
		color = HEAD_COLOR
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(label)
