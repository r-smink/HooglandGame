class_name AirgunCrosshair
extends Control
## Four lines and a dot, a ring that fills while loading, or a red stop sign.

const LINE := Color(1, 1, 1, 0.95)
const EDGE := Color(0, 0, 0, 0.55)
const TARGET := Color(1.0, 0.8, 0.25)
const STOP := Color(0.86, 0.12, 0.1)
const STOP_RADIUS: float = 24.0

var is_blocked: bool = false
var is_on_target: bool = false
## 1 when the rifle is loaded.
var loaded: float = 1.0


func show_state(blocked: bool, on_target: bool, ratio: float) -> void:
	if blocked == is_blocked and on_target == is_on_target and is_equal_approx(ratio, loaded):
		return
	is_blocked = blocked
	is_on_target = on_target
	loaded = ratio
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	if is_blocked:
		_draw_stop(middle)
		return
	_draw_cross(middle, EDGE, 5.0)
	_draw_cross(middle, TARGET if is_on_target else LINE, 2.5)
	if loaded < 1.0:
		draw_arc(middle, 28.0, -PI / 2.0, -PI / 2.0 + TAU * loaded, 32, LINE, 3.0, true)


func _draw_cross(middle: Vector2, color: Color, width: float) -> void:
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(middle + direction * 9.0, middle + direction * 20.0, color, width, true)
	draw_circle(middle, width * 0.75, color)


func _draw_stop(middle: Vector2) -> void:
	_draw_octagon(middle, STOP_RADIUS + 3.0, Color.WHITE)
	_draw_octagon(middle, STOP_RADIUS, STOP)
	draw_rect(Rect2(middle - Vector2(14, 4), Vector2(28, 8)), Color.WHITE)


func _draw_octagon(middle: Vector2, radius: float, color: Color) -> void:
	var corners := PackedVector2Array()
	for i in 8:
		corners.append(middle + Vector2.from_angle(PI / 8.0 + i * PI / 4.0) * radius)
	draw_colored_polygon(corners, color)
