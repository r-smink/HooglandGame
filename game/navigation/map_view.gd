class_name MapView
extends Control
## The whole map of the village, north up, that can be moved and zoomed. Draws the picture of the minimap, the
## route, the fixed places, the marks of BlipStore, the waypoint and the hero. Used by the map app of the phone.

## The hero clicked a spot, or pressed accept with the cross on it.
signal spot_picked(at: Vector3)

const GENERATED: String = "res://world/generated"
## Pixels per meter when zoomed in completely.
const MAX_ZOOM: float = 2.5
const START_ZOOM: float = 0.45
const ZOOM_STEP: float = 1.3
## Names of places show from this many pixels per meter.
const LABEL_ZOOM: float = 0.3
const LABEL_SIZE: int = 12
## Pixels per second with the keys or the stick.
const PAN_SPEED: float = 260.0
## A press that moves less than this many pixels is a click.
const CLICK_ROOM: float = 6.0
const OUTSIDE_COLOR := Color(0.1, 0.13, 0.12)
const DARK := Color(0.03, 0.03, 0.03)
const HERO_COLOR := Color(1.0, 0.8, 0.25)

## The middle of the view in the world (x, z) and the pixels per meter.
var center: Vector2 = Vector2.ZERO
var zoom: float = START_ZOOM
## The area of the map picture in meters.
var bounds: Rect2 = Rect2(-2500, -2000, 5000, 4200)
var texture: Texture2D = null
## From MapPlaces: {"id", "kind", "name", "at"}.
var places: Array[Dictionary] = []
var player: Player = null
var navigation: Navigation = null
var route_color: Color = Color(0.25, 0.75, 1.0)
var waypoint_color: Color = Color(0.3, 0.8, 1.0)

var _press: Vector2 = Vector2.INF
var _is_dragging: bool = false


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	var info := WorldInfo.load_from(GENERATED.path_join("world.json"))
	if info != null:
		bounds = info.minimap_bounds


## Loads the picture of the map, once. It is large, so only when the map is looked at.
func load_picture() -> void:
	var path := GENERATED.path_join("minimap.png")
	if texture == null and ResourceLoader.exists(path):
		texture = load(path)


## Position in the world to pixels in this view.
func world_to_map(at: Vector3) -> Vector2:
	return size * 0.5 + (Vector2(at.x, at.z) - center) * zoom


## Pixels in this view to a position on the ground.
func map_to_world(pixel: Vector2) -> Vector3:
	var flat := center + (pixel - size * 0.5) / zoom
	return Vector3(flat.x, 0.0, flat.y)


## The lowest zoom shows the whole map.
func get_min_zoom() -> float:
	return minf(size.x / bounds.size.x, size.y / bounds.size.y)


func center_on(at: Vector3) -> void:
	center = Vector2(at.x, at.z).clamp(bounds.position, bounds.end)
	queue_redraw()


## Zooms in (factor above 1) or out, around a pixel of the view that stays where it is.
func zoom_by(factor: float, around: Vector2 = Vector2.INF) -> void:
	var pixel := around if around.is_finite() else size * 0.5
	var spot := map_to_world(pixel)
	zoom = clampf(zoom * factor, get_min_zoom(), MAX_ZOOM)
	center = (Vector2(spot.x, spot.z) - (pixel - size * 0.5) / zoom).clamp(bounds.position, bounds.end)
	queue_redraw()


func pan(pixels: Vector2) -> void:
	center = (center + pixels / zoom).clamp(bounds.position, bounds.end)
	queue_redraw()


## The place whose dot is at a pixel, or an empty dictionary.
func get_place_at(pixel: Vector2, reach: float = 12.0) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := reach
	for place in places:
		var distance := world_to_map(place["at"]).distance_to(pixel)
		if distance <= best_distance:
			best_distance = distance
			best = place
	return best


func _process(delta: float) -> void:
	if not has_focus() or not is_visible_in_tree():
		return
	var move := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	if not move.is_zero_approx():
		pan(move * PAN_SPEED * delta)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button != null:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			zoom_by(ZOOM_STEP, button.position)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			zoom_by(1.0 / ZOOM_STEP, button.position)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press = button.position
				_is_dragging = false
				grab_focus()
			else:
				if _press.is_finite() and not _is_dragging:
					spot_picked.emit(map_to_world(button.position))
				_press = Vector2.INF
		else:
			return
		accept_event()
	elif motion != null:
		if _press.is_finite() and motion.button_mask & MOUSE_BUTTON_MASK_LEFT != 0:
			if _is_dragging or motion.position.distance_to(_press) > CLICK_ROOM:
				_is_dragging = true
				pan(-motion.relative)
			accept_event()
	elif event.is_action_pressed(&"ui_accept"):
		spot_picked.emit(map_to_world(size * 0.5))
		accept_event()
	elif event.is_action(&"ui_left") or event.is_action(&"ui_right") or event.is_action(&"ui_up") \
			or event.is_action(&"ui_down"):
		# The map moves in _process. Without this the focus would jump to a button.
		accept_event()
	elif _is_zoom_event(event, true):
		zoom_by(ZOOM_STEP)
		accept_event()
	elif _is_zoom_event(event, false):
		zoom_by(1.0 / ZOOM_STEP)
		accept_event()


static func _is_zoom_event(event: InputEvent, is_in: bool) -> bool:
	var key := event as InputEventKey
	if key != null and key.pressed:
		if is_in:
			return key.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_PAGEUP]
		return key.keycode in [KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN]
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed:
		return pad.button_index == (JOY_BUTTON_RIGHT_SHOULDER if is_in else JOY_BUTTON_LEFT_SHOULDER)
	return false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), OUTSIDE_COLOR)
	_draw_picture()
	_draw_route()
	var font := get_theme_default_font()
	for place in places:
		var at := world_to_map(place["at"])
		if not _is_in_view(at, 60.0):
			continue
		_draw_dot(at, 5.0, MapPlaces.get_kind_color(place["kind"]))
		if zoom >= LABEL_ZOOM:
			var text: String = place["name"]
			draw_string_outline(font, at + Vector2(9, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, 4, DARK)
			draw_string(font, at + Vector2(9, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE)
	var positions := BlipStore.get_positions()
	for id in positions:
		var at := world_to_map(positions[id])
		if id != Navigation.BLIP and _is_in_view(at, 10.0):
			_draw_dot(at, 6.5 if id == &"goal" else 4.5, BlipStore.get_color(id))
	var waypoint := PhoneState.get_waypoint()
	if waypoint.is_finite():
		var at := world_to_map(waypoint)
		draw_circle(at, 11.0, DARK, false, 5.0)
		draw_circle(at, 11.0, waypoint_color, false, 3.0)
		_draw_dot(at, 4.0, waypoint_color)
	_draw_hero()
	if has_focus():
		var middle := size * 0.5
		for arm: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(middle + arm * 5.0, middle + arm * 12.0, Color(1, 1, 1, 0.8), 2.0)


func _draw_picture() -> void:
	if texture == null:
		return
	var view := Rect2(center - size * 0.5 / zoom, size / zoom).intersection(bounds)
	if view.size.x <= 0.0 or view.size.y <= 0.0:
		return
	var texel := texture.get_size() / bounds.size
	var source := Rect2((view.position - bounds.position) * texel, view.size * texel)
	var corner := world_to_map(Vector3(view.position.x, 0.0, view.position.y))
	draw_texture_rect_region(texture, Rect2(corner, view.size * zoom), source)


func _draw_route() -> void:
	if navigation == null:
		return
	var route := navigation.get_route()
	if route.size() < 2:
		return
	var line := PackedVector2Array()
	line.resize(route.size())
	for i in route.size():
		line[i] = world_to_map(route[i])
	draw_polyline(line, Color(DARK, 0.8), 6.0)
	draw_polyline(line, route_color, 3.5)


func _draw_hero() -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var heading: Node3D = player
	if player.is_driving():
		heading = player.vehicle
	elif player.has_node("%Visual"):
		heading = player.get_node("%Visual")
	var at := world_to_map(player.global_position)
	# Positive yaw turns left, on a map with north up that is against the clock.
	var angle := -heading.global_rotation.y
	draw_set_transform(at, angle, Vector2.ONE * 1.3)
	draw_colored_polygon(Minimap.ARROW, DARK)
	draw_set_transform(at, angle)
	draw_colored_polygon(Minimap.ARROW, HERO_COLOR)
	draw_set_transform(Vector2.ZERO)


func _draw_dot(at: Vector2, radius: float, color: Color) -> void:
	draw_circle(at, radius + 2.0, DARK)
	draw_circle(at, radius, color)


func _is_in_view(pixel: Vector2, margin: float) -> bool:
	return Rect2(Vector2.ZERO, size).grow(margin).has_point(pixel)
