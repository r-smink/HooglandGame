class_name PhoneIcon
extends Button
## One app on the home screen of the phone: a rounded square with one or two letters, the name below it and a red dot
## with a number. Drawn in code from what the PhoneApp tells.

const TILE: float = 66.0
const CELL := Vector2(100.0, 108.0)
const BADGE_COLOR := Color(0.92, 0.22, 0.2)

var app: PhoneApp = null

var _badge: int = 0


func _init(shown_app: PhoneApp = null) -> void:
	app = shown_app
	custom_minimum_size = CELL
	focus_mode = Control.FOCUS_ALL
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if app != null:
		name = String(app.get_id()).to_pascal_case()
		tooltip_text = app.get_title()


## Reads the badge again. Returns true when the app is installed.
func refresh() -> bool:
	if app == null:
		return false
	var badge := app.get_badge()
	if badge != _badge:
		_badge = badge
		queue_redraw()
	return app.is_installed()


func get_badge() -> int:
	return _badge


func _draw() -> void:
	if app == null:
		return
	var font := get_theme_default_font()
	var tile := Rect2((size.x - TILE) * 0.5, 4.0, TILE, TILE)
	var color := app.get_color()
	if is_pressed():
		color = color.darkened(0.2)
	elif is_hovered() or has_focus():
		color = color.lightened(0.12)
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.corner_detail = 8
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 2.0)
	if has_focus():
		box.border_color = Color.WHITE
		box.set_border_width_all(3)
	draw_style_box(box, tile)
	# A soft shine on the upper half, so the icon is not flat.
	var shine := StyleBoxFlat.new()
	shine.bg_color = Color(1.0, 1.0, 1.0, 0.1)
	shine.set_corner_radius_all(14)
	draw_style_box(shine, Rect2(tile.position + Vector2(5.0, 5.0), Vector2(TILE - 10.0, TILE * 0.42)))
	var glyph := app.get_glyph().left(2)
	var glyph_size := 32 if glyph.length() < 2 else 26
	var glyph_color := Color.WHITE if color.get_luminance() < 0.7 else Color(0.1, 0.1, 0.12)
	draw_string(font, Vector2(tile.position.x, tile.get_center().y + glyph_size * 0.36), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, TILE, glyph_size, glyph_color)
	draw_string(font, Vector2(0.0, tile.end.y + 22.0), app.get_title(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14,
			Color(0.0, 0.0, 0.0, 0.5))
	draw_string(font, Vector2(0.0, tile.end.y + 21.0), app.get_title(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color.WHITE)
	if _badge > 0:
		var number := str(_badge) if _badge < 100 else "99+"
		var width := maxf(22.0, font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x + 12.0)
		var dot := StyleBoxFlat.new()
		dot.bg_color = BADGE_COLOR
		dot.set_corner_radius_all(11)
		dot.border_color = Color(1.0, 1.0, 1.0, 0.9)
		dot.set_border_width_all(1)
		var spot := Rect2(tile.end.x - width + 8.0, tile.position.y - 6.0, width, 22.0)
		draw_style_box(dot, spot)
		draw_string(font, Vector2(spot.position.x, spot.position.y + 16.0), number, HORIZONTAL_ALIGNMENT_CENTER, width, 13, Color.WHITE)
