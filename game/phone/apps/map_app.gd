extends PhoneApp
## The map of the village on the phone. The hero moves and zooms it, puts a waypoint on a spot or on a place from
## the list, removes it again and switches the route of Navigation on or off.
##
## Mouse: drag to move, wheel to zoom, click for a waypoint, click on the waypoint to remove it.
## Keys and stick, with the map in focus: arrows or stick move, accept puts the waypoint below the cross, plus and
## minus or the shoulder buttons zoom. The buttons below do the rest.

const GOAL: StringName = &"goal"
const BAR_COLOR := Color(0.04, 0.05, 0.06, 0.88)
const FOCUS_COLOR := Color(1.0, 0.8, 0.25)
const TEXT_SIZE: int = 14
const SMALL_SIZE: int = 11
## Seconds between two drawings of the map while nothing is moved.
const REDRAW_INTERVAL: float = 0.1
## A click this close to the waypoint, in pixels, removes it.
const WAYPOINT_REACH: float = 13.0

var _view: MapView = null
var _status: Label = null
var _navigation_button: Button = null
var _clear_button: Button = null
var _places_button: Button = null
var _list_panel: PanelContainer = null
var _list: VBoxContainer = null
var _legend: Control = null
var _since_redraw: float = 0.0
var _dots: Dictionary[Color, ImageTexture] = {}


func get_id() -> StringName:
	return &"map"


func get_title() -> String:
	return tr("PHONE_MAP_TITLE")


func get_color() -> Color:
	return Color(0.2, 0.62, 0.38)


func setup(owner_phone: Phone) -> void:
	super(owner_phone)
	BlipStore.listen()
	_build()


func opened() -> void:
	_view.load_picture()
	_view.player = phone.parts.player if phone != null and phone.parts != null else null
	_view.navigation = get_navigation()
	if _view.navigation != null:
		_view.route_color = _view.navigation.settings.route_color
		_view.waypoint_color = _view.navigation.settings.waypoint_color
	_view.places = MapPlaces.get_places(GameState.hero)
	_show_list(false)
	var hero := _get_hero_position()
	if hero.is_finite():
		_view.center_on(hero)
	_view.zoom_by(1.0)
	_view.grab_focus.call_deferred()
	_refresh()


func go_back() -> bool:
	if _list_panel.visible:
		_show_list(false)
		_view.grab_focus()
		return true
	return false


## Puts the waypoint on a spot in the world and switches the route on.
func set_waypoint(at: Vector3) -> void:
	Navigation.set_on(true)
	PhoneState.set_waypoint(at)
	_after_change()


func clear_waypoint() -> void:
	PhoneState.clear_waypoint()
	_after_change()


func is_navigating() -> bool:
	return Navigation.is_on()


## Shows or hides the route to the waypoint. The waypoint itself stays.
func set_navigating(is_wanted: bool) -> void:
	Navigation.set_on(is_wanted)
	_after_change()


## The places of the list: the home of the hero, the goal of the running mission when there is one, and the fixed
## places. {"id": StringName, "kind": StringName, "name": String, "at": Vector3}.
func get_places() -> Array[Dictionary]:
	var places := MapPlaces.get_places(GameState.hero)
	if BlipStore.has_blip(GOAL):
		var at := BlipStore.get_position(GOAL)
		places.insert(mini(1, places.size()), {"id": GOAL, "kind": GOAL, "name": tr("PHONE_MAP_PLACE_GOAL"),
				"at": Vector3(at.x, 0.0, at.z)})
	return places


## Puts the waypoint on a place of get_places(). Returns false for an unknown place.
func pick_place(id: StringName) -> bool:
	for place in get_places():
		if place["id"] == id:
			set_waypoint(place["at"])
			_view.center_on(place["at"])
			return true
	return false


## Position in the world to pixels on the screen of the app.
func world_to_map(at: Vector3) -> Vector2:
	return _view.position + _view.world_to_map(at)


## Pixels on the screen of the app to a position on the ground.
func map_to_world(pixel: Vector2) -> Vector3:
	return _view.map_to_world(pixel - _view.position)


func get_view() -> MapView:
	return _view


func get_navigation() -> Navigation:
	if phone != null and phone.parts != null:
		var part := phone.parts.get_part("navigation") as Navigation
		if part != null:
			return part
	return Navigation.find(self)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_since_redraw += delta
	if _since_redraw >= REDRAW_INTERVAL:
		_since_redraw = 0.0
		_view.queue_redraw()
		_refresh()


func _on_spot_picked(at: Vector3) -> void:
	var pixel := _view.world_to_map(at)
	var waypoint := PhoneState.get_waypoint()
	if waypoint.is_finite() and _view.world_to_map(waypoint).distance_to(pixel) <= WAYPOINT_REACH:
		clear_waypoint()
		return
	var place := _view.get_place_at(pixel)
	set_waypoint(place["at"] if not place.is_empty() else at)


func _after_change() -> void:
	var navigation := get_navigation()
	if navigation != null:
		navigation.update(0.0)
	_view.queue_redraw()
	_refresh()


func _refresh() -> void:
	var waypoint := PhoneState.get_waypoint()
	var is_on := Navigation.is_on()
	_clear_button.disabled = not waypoint.is_finite()
	_navigation_button.text = tr("PHONE_MAP_NAV_ON") if is_on else tr("PHONE_MAP_NAV_OFF")
	if not waypoint.is_finite():
		_status.text = tr("PHONE_MAP_HINT")
		return
	var navigation := get_navigation()
	var hero := _get_hero_position()
	var meters := Vector2(hero.x - waypoint.x, hero.z - waypoint.z).length() if hero.is_finite() else 0.0
	if navigation != null and is_on and navigation.has_route():
		_status.text = tr("PHONE_MAP_ROUTE") % Navigation.format_distance(navigation.get_distance())
	elif hero.is_finite():
		_status.text = tr("PHONE_MAP_STRAIGHT") % Navigation.format_distance(meters)
	else:
		_status.text = tr("PHONE_MAP_WAYPOINT")


func _get_hero_position() -> Vector3:
	var player := _view.player
	return player.global_position if is_instance_valid(player) and player.is_inside_tree() else Vector3.INF


func _show_list(is_shown: bool) -> void:
	_list_panel.visible = is_shown
	if not is_shown:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var first: Button = null
	for place in get_places():
		var color := BlipStore.get_color(GOAL) if place["kind"] == GOAL else MapPlaces.get_kind_color(place["kind"])
		var button := _create_button(place["name"])
		button.icon = _get_dot(color)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_on_place_pressed.bind(place["id"]))
		_list.add_child(button)
		if first == null:
			first = button
	if first != null:
		first.grab_focus.call_deferred()


func _on_place_pressed(id: StringName) -> void:
	pick_place(id)
	_show_list(false)
	_view.grab_focus()


func _on_center_pressed() -> void:
	var hero := _get_hero_position()
	if hero.is_finite():
		_view.center_on(hero)


func _build() -> void:
	clip_contents = true
	_view = MapView.new()
	_view.name = "View"
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.spot_picked.connect(_on_spot_picked)
	add_child(_view)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 6.0
	top.offset_right = -6.0
	top.offset_top = 6.0
	top.add_theme_constant_override(&"separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_places_button = _create_button(tr("PHONE_MAP_PLACES"))
	_places_button.pressed.connect(func() -> void: _show_list(not _list_panel.visible))
	top.add_child(_places_button)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var center := _create_button(tr("PHONE_MAP_CENTER"))
	center.pressed.connect(_on_center_pressed)
	top.add_child(center)
	var out := _create_button("-")
	out.custom_minimum_size.x = 34.0
	out.pressed.connect(func() -> void: _view.zoom_by(1.0 / MapView.ZOOM_STEP))
	top.add_child(out)
	var into := _create_button("+")
	into.custom_minimum_size.x = 34.0
	into.pressed.connect(func() -> void: _view.zoom_by(MapView.ZOOM_STEP))
	top.add_child(into)

	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.add_theme_stylebox_override(&"panel", _create_box(BAR_COLOR, Color(0, 0, 0, 0), 8.0))
	add_child(bar)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 5)
	bar.add_child(rows)
	_status = Label.new()
	_status.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	rows.add_child(buttons)
	_navigation_button = _create_button("")
	_navigation_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_navigation_button.pressed.connect(func() -> void: set_navigating(not Navigation.is_on()))
	buttons.add_child(_navigation_button)
	_clear_button = _create_button(tr("PHONE_MAP_CLEAR"))
	_clear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_button.pressed.connect(clear_waypoint)
	buttons.add_child(_clear_button)
	_legend = Control.new()
	_legend.custom_minimum_size.y = 34.0
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend.draw.connect(_draw_legend)
	rows.add_child(_legend)

	_list_panel = PanelContainer.new()
	_list_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_list_panel.offset_left = 6.0
	_list_panel.offset_right = -6.0
	_list_panel.offset_top = 46.0
	_list_panel.offset_bottom = -130.0
	_list_panel.add_theme_stylebox_override(&"panel", _create_box(Color(BAR_COLOR, 0.96), Color(1, 1, 1, 0.25), 6.0))
	_list_panel.hide()
	add_child(_list_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_list_panel.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 3)
	scroll.add_child(_list)


## A dot and a name per kind of place, in two rows.
func _draw_legend() -> void:
	var font := get_theme_default_font()
	var kinds := MapPlaces.get_kinds()
	@warning_ignore("integer_division")
	var columns := maxi((kinds.size() + 1) / 2, 1)
	var width := _legend.size.x / columns
	for i in kinds.size():
		@warning_ignore("integer_division")
		var at := Vector2((i % columns) * width + 6.0, (i / columns) * 17.0 + 8.0)
		_legend.draw_circle(at, 4.5, MapPlaces.get_kind_color(kinds[i]))
		_legend.draw_string(font, at + Vector2(9, 4), MapPlaces.get_kind_name(kinds[i]), HORIZONTAL_ALIGNMENT_LEFT,
				width - 16.0, SMALL_SIZE, Color(1, 1, 1, 0.85))


func _create_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	button.add_theme_stylebox_override(&"normal", _create_box(BAR_COLOR, Color(1, 1, 1, 0.2), 5.0))
	button.add_theme_stylebox_override(&"hover", _create_box(Color(0.12, 0.14, 0.17, 0.95), Color(1, 1, 1, 0.4), 5.0))
	button.add_theme_stylebox_override(&"pressed", _create_box(Color(0.16, 0.19, 0.22, 0.95), FOCUS_COLOR, 5.0))
	button.add_theme_stylebox_override(&"disabled", _create_box(Color(BAR_COLOR, 0.5), Color(1, 1, 1, 0.08), 5.0))
	button.add_theme_stylebox_override(&"focus", _create_box(Color(0, 0, 0, 0), FOCUS_COLOR, 5.0))
	return button


func _create_box(fill: Color, border: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1 if border.a > 0.0 else 0)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(margin)
	return box


## A small round picture for in front of a place in the list.
func _get_dot(color: Color) -> ImageTexture:
	if not _dots.has(color):
		var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		for x in 12:
			for y in 12:
				var distance := Vector2(x - 5.5, y - 5.5).length()
				image.set_pixel(x, y, Color(color, clampf(5.5 - distance, 0.0, 1.0)))
		_dots[color] = ImageTexture.create_from_image(image)
	return _dots[color]
