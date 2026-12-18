class_name WantedStars
extends Control
## Three stars for the wanted level. They blink while Robert has lost sight of the player.

const GOLD := Color(1.0, 0.82, 0.2)
const EMPTY := Color(0.0, 0.0, 0.0, 0.35)
const EDGE := Color(0.0, 0.0, 0.0, 0.8)
const STAR_SIZE: float = 38.0
const GAP: float = 6.0
const BLINK_RATE: float = 2.5
const FADE_SECONDS: float = 1.2

var level: int = 0:
	set(value):
		if value == 0 and level > 0:
			_faded = level
			_fade = 1.0
		level = value
		queue_redraw()
var is_blinking: bool = false

var _time: float = 0.0
## Stars that just went away, and how much is left of them.
var _faded: int = 0
var _fade: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	_fade = maxf(_fade - delta / FADE_SECONDS, 0.0)
	visible = level > 0 or _fade > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var shown := level if level > 0 else _faded
	var glow := 1.0 if level > 0 else _fade
	if level > 0 and is_blinking:
		glow = 0.35 + 0.65 * absf(sin(_time * BLINK_RATE * PI))
	for i in WantedLevel.MAX_LEVEL:
		# The first star is the one on the right, next to the money.
		var center := Vector2(size.x - STAR_SIZE * 0.5 - i * (STAR_SIZE + GAP), size.y * 0.5)
		var points := get_star(center, STAR_SIZE * 0.5)
		var color := Color(GOLD, glow) if i < shown else Color(EMPTY, EMPTY.a * minf(glow * 2.0, 1.0))
		draw_colored_polygon(points, color)
		points.append(points[0])
		draw_polyline(points, Color(EDGE, EDGE.a * glow), 2.5, true)


static func get_star(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var reach := radius if i % 2 == 0 else radius * 0.42
		points.append(center + Vector2.UP.rotated(TAU * i / 10.0) * reach)
	return points
