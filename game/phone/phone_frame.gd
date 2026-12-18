class_name PhoneFrame
extends Control
## The device around the apps, drawn in code: a dark rounded frame, the status bar with the time, the home screen
## with the icons, and the bar with back and home. The apps themselves are children of `screen`.

signal app_pressed(app: StringName)
signal back_pressed
signal home_pressed

const FRAME: float = 12.0
const STATUS_HEIGHT: float = 30.0
const BAR_HEIGHT: float = 46.0
const COLUMNS: int = 3
const BODY_COLOR := Color(0.06, 0.065, 0.08)
const EDGE_COLOR := Color(0.27, 0.28, 0.32)
const APP_BACK_COLOR := Color(0.085, 0.095, 0.12)
const SOFT_WHITE := Color(1.0, 1.0, 1.0, 0.85)

## The area of the apps, Phone.SCREEN_SIZE large.
var screen: Control = null

var _icons: Dictionary[StringName, PhoneIcon] = {}
var _home: Control = null
var _grid: GridContainer = null
var _app_back: ColorRect = null
var _status_time: Label = null
var _home_time: Label = null
var _home_date: Label = null
var _marks: Control = null
var _bar: ColorRect = null
var _back: Button = null
var _home_button: Button = null


static func get_device_size() -> Vector2:
	return Phone.SCREEN_SIZE + Vector2(FRAME * 2.0, FRAME * 2.0 + STATUS_HEIGHT + BAR_HEIGHT)


func _init() -> void:
	name = "Frame"
	size = get_device_size()
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_body()
	var glass := _build_glass()
	_build_status(glass)
	_build_screen(glass)
	_build_bar(glass)
	show_home(true)


func add_icon(app: PhoneApp) -> void:
	if _icons.has(app.get_id()):
		return
	var icon := PhoneIcon.new(app)
	icon.pressed.connect(func() -> void: app_pressed.emit(app.get_id()))
	_icons[app.get_id()] = icon
	_grid.add_child(icon)
	icon.visible = icon.refresh()


func get_icon(app: StringName) -> PhoneIcon:
	return _icons.get(app)


## The apps on the home screen, in the order of the icons.
func get_shown_apps() -> Array[StringName]:
	var shown: Array[StringName] = []
	for app in _icons:
		if _icons[app].visible:
			shown.append(app)
	return shown


## The home screen, or the plain back of an app.
func show_home(is_home: bool) -> void:
	_home.visible = is_home
	_app_back.visible = not is_home
	_bar.color = Color(0.0, 0.0, 0.0, 0.3) if is_home else Color(0.05, 0.055, 0.07)
	_back.disabled = is_home
	_back.focus_mode = Control.FOCUS_NONE if is_home else Control.FOCUS_ALL
	_back.queue_redraw()


## Reads the clock, the badges and which apps are installed again.
func refresh() -> void:
	var minutes := floori(DayNight.get_hour() * 60.0)
	var time := "%02d:%02d" % [floori(minutes / 60.0) % 24, minutes % 60]
	_status_time.text = time
	_home_time.text = time
	_home_date.text = DayNight.get_date_text()
	for app in _icons:
		_icons[app].visible = _icons[app].refresh()


## Gives the focus to the first icon, or to the icon of an app.
func focus_home(app: StringName = &"") -> void:
	if _icons.has(app) and _icons[app].visible:
		_icons[app].grab_focus()
		return
	for id in _icons:
		if _icons[id].visible:
			_icons[id].grab_focus()
			return
	_home_button.grab_focus()


func focus_back() -> void:
	_back.grab_focus()


func get_back_button() -> Button:
	return _back


func get_home_button() -> Button:
	return _home_button


func _build_body() -> void:
	var body := Panel.new()
	body.name = "Body"
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = BODY_COLOR
	box.set_corner_radius_all(44)
	box.corner_detail = 12
	box.border_color = EDGE_COLOR
	box.set_border_width_all(2)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	box.shadow_size = 22
	box.shadow_offset = Vector2(0.0, 8.0)
	body.add_theme_stylebox_override("panel", box)
	add_child(body)
	# The power button and the volume buttons on the sides.
	for side: Rect2 in [Rect2(size.x - 1.0, 170.0, 4.0, 64.0), Rect2(-3.0, 140.0, 4.0, 40.0), Rect2(-3.0, 192.0, 4.0, 40.0)]:
		var button := ColorRect.new()
		button.color = EDGE_COLOR
		button.position = side.position
		button.size = side.size
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.show_behind_parent = true
		add_child(button)


## The glass with the wallpaper. Everything on it is cut to its round corners.
func _build_glass() -> Control:
	var glass := Panel.new()
	glass.name = "Glass"
	glass.position = Vector2(FRAME, FRAME)
	glass.size = size - Vector2(FRAME, FRAME) * 2.0
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var box := StyleBoxFlat.new()
	box.bg_color = Color.BLACK
	box.set_corner_radius_all(32)
	box.corner_detail = 12
	glass.add_theme_stylebox_override("panel", box)
	add_child(glass)
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	colors.colors = PackedColorArray([Color(0.08, 0.15, 0.36), Color(0.16, 0.4, 0.6), Color(0.2, 0.5, 0.36)])
	var picture := GradientTexture2D.new()
	picture.gradient = colors
	picture.width = 64
	picture.height = 128
	picture.fill_from = Vector2(0.2, 0.0)
	picture.fill_to = Vector2(0.8, 1.0)
	var wallpaper := TextureRect.new()
	wallpaper.name = "Wallpaper"
	wallpaper.texture = picture
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_SCALE
	wallpaper.set_anchors_preset(Control.PRESET_FULL_RECT)
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(wallpaper)
	return glass


func _build_status(glass: Control) -> void:
	var status := ColorRect.new()
	status.name = "Status"
	status.color = Color(0.0, 0.0, 0.0, 0.3)
	status.size = Vector2(Phone.SCREEN_SIZE.x, STATUS_HEIGHT)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(status)
	_status_time = _add_label(status, 15, SOFT_WHITE)
	_status_time.name = "Time"
	_status_time.position = Vector2(22.0, 5.0)
	# The camera in the middle of the top edge.
	var camera := Panel.new()
	var lens := StyleBoxFlat.new()
	lens.bg_color = Color(0.0, 0.0, 0.0, 0.9)
	lens.set_corner_radius_all(8)
	camera.add_theme_stylebox_override("panel", lens)
	camera.size = Vector2(64.0, 16.0)
	camera.position = Vector2((status.size.x - camera.size.x) * 0.5, 7.0)
	camera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_child(camera)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.size = Vector2(64.0, STATUS_HEIGHT)
	_marks.position = Vector2(status.size.x - _marks.size.x - 20.0, 0.0)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	status.add_child(_marks)


## Four bars of signal and a battery.
func _draw_marks() -> void:
	for i in 4:
		var height := 4.0 + i * 3.0
		_marks.draw_rect(Rect2(4.0 + i * 5.0, 21.0 - height, 3.0, height), SOFT_WHITE if i < 3 else Color(1.0, 1.0, 1.0, 0.35))
	var battery := Rect2(32.0, 9.0, 24.0, 12.0)
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color.TRANSPARENT
	outline.border_color = SOFT_WHITE
	outline.set_border_width_all(1)
	outline.set_corner_radius_all(3)
	_marks.draw_style_box(outline, battery)
	_marks.draw_rect(Rect2(battery.end.x + 1.0, battery.position.y + 4.0, 2.0, 4.0), SOFT_WHITE)
	_marks.draw_rect(Rect2(battery.position + Vector2(2.0, 2.0), Vector2((battery.size.x - 4.0) * 0.8, battery.size.y - 4.0)), SOFT_WHITE)


func _build_screen(glass: Control) -> void:
	screen = Control.new()
	screen.name = "Screen"
	screen.position = Vector2(0.0, STATUS_HEIGHT)
	screen.custom_minimum_size = Phone.SCREEN_SIZE
	screen.size = Phone.SCREEN_SIZE
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(screen)
	_app_back = ColorRect.new()
	_app_back.name = "AppBack"
	_app_back.color = APP_BACK_COLOR
	_app_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_app_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_app_back)
	_home = Control.new()
	_home.name = "Home"
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_home)
	_home_time = _add_label(_home, 58, Color.WHITE)
	_home_time.name = "Time"
	_home_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_time.position = Vector2(0.0, 26.0)
	_home_time.size = Vector2(Phone.SCREEN_SIZE.x, 72.0)
	_home_date = _add_label(_home, 17, SOFT_WHITE)
	_home_date.name = "Date"
	_home_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_date.position = Vector2(0.0, 100.0)
	_home_date.size = Vector2(Phone.SCREEN_SIZE.x, 26.0)
	_grid = GridContainer.new()
	_grid.name = "Icons"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 12)
	var width := PhoneIcon.CELL.x * COLUMNS + 6.0 * (COLUMNS - 1)
	_grid.position = Vector2((Phone.SCREEN_SIZE.x - width) * 0.5, 176.0)
	_grid.size = Vector2(width, PhoneIcon.CELL.y)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.add_child(_grid)


func _build_bar(glass: Control) -> void:
	_bar = ColorRect.new()
	_bar.name = "Bar"
	_bar.position = Vector2(0.0, STATUS_HEIGHT + Phone.SCREEN_SIZE.y)
	_bar.size = Vector2(Phone.SCREEN_SIZE.x, BAR_HEIGHT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(_bar)
	_back = _add_bar_button("Back", "PHONE_BACK", Rect2(34.0, 5.0, 72.0, 34.0))
	_back.pressed.connect(func() -> void: back_pressed.emit())
	_back.draw.connect(_draw_back)
	_home_button = _add_bar_button("Home", "PHONE_HOME", Rect2((_bar.size.x - 116.0) * 0.5, 5.0, 116.0, 34.0))
	_home_button.pressed.connect(func() -> void: home_pressed.emit())
	_home_button.draw.connect(_draw_home)


func _add_bar_button(button_name: String, tip_key: String, place: Rect2) -> Button:
	var button := Button.new()
	button.name = button_name
	button.tooltip_text = tip_key
	button.position = place.position
	button.size = place.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1.0, 1.0, 1.0, 0.12)
	hover.set_corner_radius_all(17)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(1.0, 1.0, 1.0, 0.12)
	focus.border_color = Color.WHITE
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(17)
	for style: String in ["normal", "disabled"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for style: String in ["hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style, hover)
	button.add_theme_stylebox_override("focus", focus)
	_bar.add_child(button)
	return button


## An arrow to the left.
func _draw_back() -> void:
	var color := Color(1.0, 1.0, 1.0, 0.25) if _back.disabled else SOFT_WHITE
	var middle := _back.size * 0.5
	var points := PackedVector2Array([middle + Vector2(5.0, -8.0), middle + Vector2(-5.0, 0.0), middle + Vector2(5.0, 8.0)])
	_back.draw_polyline(points, color, 2.5, true)


## The bar of the home screen.
func _draw_home() -> void:
	var pill := StyleBoxFlat.new()
	pill.bg_color = SOFT_WHITE
	pill.set_corner_radius_all(3)
	_home_button.draw_style_box(pill, Rect2((_home_button.size.x - 84.0) * 0.5, _home_button.size.y * 0.5 - 2.5, 84.0, 5.0))


func _add_label(parent: Control, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
