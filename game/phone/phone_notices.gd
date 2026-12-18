class_name PhoneNotices
extends Control
## What the phone shows on the game screen while it is in the pocket: the banner of a notification at the top right, and a
## small phone with the number of unread messages at the right edge.

const BANNER_WIDTH: float = 520.0
## Below the wallet, clear of the texts of a mission in the middle.
const BANNER_TOP: float = 104.0
const BANNER_RIGHT: float = 48.0
const MARK_RIGHT: float = 40.0
## Share of the height of the screen at which the mark sits.
const MARK_HEIGHT: float = 0.36
const PANEL_COLOR := Color(0.07, 0.08, 0.1, 0.93)
const EDGE_COLOR := Color(1.0, 1.0, 1.0, 0.16)
const BADGE_COLOR := Color(0.92, 0.22, 0.2)

var _banner: PanelContainer = null
var _tile: Panel = null
var _tile_box: StyleBoxFlat = null
var _glyph: Label = null
var _title: Label = null
var _text: Label = null
var _seconds_left: float = 0.0
var _seconds: float = 0.0
var _fade: float = 0.3
var _mark: PanelContainer = null
var _mark_count: Label = null
var _mark_key: Label = null
var _count: int = 0


func _init() -> void:
	name = "Notices"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_banner()
	_build_mark()


## Shows a banner for some seconds. It slides in, and fades out at the end.
func show_banner(title: String, text: String, color: Color, glyph: String, seconds: float, fade_seconds: float) -> void:
	_title.text = title
	_text.text = text
	_text.visible = not text.is_empty()
	_tile_box.bg_color = color
	_glyph.text = glyph.left(2)
	_seconds = maxf(seconds, 0.01)
	_seconds_left = _seconds
	_fade = clampf(fade_seconds, 0.01, _seconds * 0.5)
	_banner.reset_size()
	_banner.show()
	_place_banner()


func hide_banner() -> void:
	_seconds_left = 0.0
	_banner.hide()


func is_banner_shown() -> bool:
	return _banner.visible


func get_banner_title() -> String:
	return _title.text if _banner.visible else ""


func get_banner_text() -> String:
	return _text.text if _banner.visible else ""


## The small phone at the edge with a number. Hidden with 0.
func show_mark(count: int, key: String) -> void:
	_count = maxi(count, 0)
	_mark.visible = _count > 0
	_mark_count.text = str(_count) if _count < 100 else "99+"
	_mark_key.text = key
	_mark_key.visible = not key.is_empty()


func get_mark_count() -> int:
	return _count if _mark.visible else 0


func tick(delta: float) -> void:
	if _mark.visible:
		_mark.position = Vector2(size.x - _mark.size.x - MARK_RIGHT, size.y * MARK_HEIGHT)
	if not _banner.visible:
		return
	_seconds_left -= delta
	if _seconds_left <= 0.0:
		_banner.hide()
		return
	_place_banner()


func _place_banner() -> void:
	var age := _seconds - _seconds_left
	var slide := smoothstep(0.0, 1.0, clampf(age / _fade, 0.0, 1.0))
	_banner.modulate.a = minf(slide, clampf(_seconds_left / _fade, 0.0, 1.0))
	_banner.position = Vector2(size.x - _banner.size.x - BANNER_RIGHT + (1.0 - slide) * 60.0, BANNER_TOP)


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.custom_minimum_size.x = BANNER_WIDTH
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel", _create_box(22, 14.0))
	_banner.hide()
	add_child(_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(row)
	_tile = Panel.new()
	_tile.custom_minimum_size = Vector2(48.0, 48.0)
	_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_box = StyleBoxFlat.new()
	_tile_box.set_corner_radius_all(13)
	_tile.add_theme_stylebox_override("panel", _tile_box)
	row.add_child(_tile)
	_glyph = _create_label(24, Color.WHITE)
	_glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tile.add_child(_glyph)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	_title = _create_label(21, Color.WHITE)
	_title.name = "Title"
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(_title)
	_text = _create_label(18, Color(0.82, 0.84, 0.88))
	_text.name = "Text"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.max_lines_visible = 2
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(_text)


func _build_mark() -> void:
	_mark = PanelContainer.new()
	_mark.name = "Mark"
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.add_theme_stylebox_override("panel", _create_box(16, 9.0))
	_mark.hide()
	add_child(_mark)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.add_child(row)
	var device := Control.new()
	device.custom_minimum_size = Vector2(18.0, 30.0)
	device.mouse_filter = Control.MOUSE_FILTER_IGNORE
	device.draw.connect(_draw_device.bind(device))
	row.add_child(device)
	var dot := PanelContainer.new()
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var red := StyleBoxFlat.new()
	red.bg_color = BADGE_COLOR
	red.set_corner_radius_all(12)
	red.content_margin_left = 8.0
	red.content_margin_right = 8.0
	red.content_margin_top = 1.0
	red.content_margin_bottom = 1.0
	dot.add_theme_stylebox_override("panel", red)
	row.add_child(dot)
	_mark_count = _create_label(16, Color.WHITE)
	_mark_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.add_child(_mark_count)
	var key := PanelContainer.new()
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(1.0, 1.0, 1.0, 0.1)
	cap.border_color = Color(1.0, 1.0, 1.0, 0.55)
	cap.set_border_width_all(1)
	cap.set_corner_radius_all(5)
	cap.content_margin_left = 7.0
	cap.content_margin_right = 7.0
	key.add_theme_stylebox_override("panel", cap)
	row.add_child(key)
	_mark_key = _create_label(15, Color(1.0, 1.0, 1.0, 0.9))
	key.add_child(_mark_key)
	_mark_key.visibility_changed.connect(func() -> void: key.visible = _mark_key.visible)


## A small phone: an outline with a dark screen.
func _draw_device(device: Control) -> void:
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(0.2, 0.45, 0.62)
	outline.border_color = Color(1.0, 1.0, 1.0, 0.9)
	outline.set_border_width_all(2)
	outline.border_width_bottom = 5
	outline.border_width_top = 3
	outline.set_corner_radius_all(4)
	device.draw_style_box(outline, Rect2(Vector2.ZERO, device.size))


func _create_box(radius: int, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_COLOR
	box.border_color = EDGE_COLOR
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


func _create_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
