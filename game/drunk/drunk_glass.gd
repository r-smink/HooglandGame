class_name DrunkGlass
extends Control
## A small beer glass that is as full as the player.

const GLASS_COLOR := Color(0.9, 0.95, 1.0, 0.85)
const BEER_COLOR := Color(0.95, 0.72, 0.18)
const FOAM_COLOR := Color(1.0, 0.98, 0.9)

## 0.0 to 1.0.
var amount: float = 0.0:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		queue_redraw()


func _draw() -> void:
	var top := 0.12 * size.y
	var inner := Rect2(size.x * 0.18, top, size.x * 0.64, size.y - top - 3.0)
	var height := inner.size.y * amount
	draw_rect(Rect2(inner.position.x, inner.end.y - height, inner.size.x, height), BEER_COLOR)
	if amount > 0.02:
		draw_rect(Rect2(inner.position.x, inner.end.y - height - 3.0, inner.size.x, 4.0), FOAM_COLOR)
	draw_rect(inner.grow(1.5), GLASS_COLOR, false, 3.0)
