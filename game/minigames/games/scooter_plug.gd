extends "res://minigames/games/timing_bar.gd"
## Turn the spark plug tight: an arrow turns over a dial, press E (or space) while it is in the green. Too loose is a
## miss and may be tried again, too tight (the red part right after the green) breaks the plug and loses at once.
## The timing bar does the work; this game adds the red part and draws a dial.
## params as the timing bar, and "tight" (share of the dial that is too tight, 0.12).

const DIAL_RADIUS: float = 150.0
const TIGHT_COLOR := Color(0.85, 0.2, 0.15)
const DIAL_COLOR := Color(0.3, 0.3, 0.33)

## True after the plug was turned too tight.
var is_broken: bool = false


func get_tight_size() -> float:
	return clampf(get_number("tight", 0.12), 0.02, 0.4)


func is_too_tight() -> bool:
	var end_of_zone := zone_start + get_zone_size()
	return marker > end_of_zone and marker <= end_of_zone + get_tight_size()


## One press: in the green is a hit, in the red breaks the plug, elsewhere is a miss.
func press() -> void:
	if is_over:
		return
	if is_too_tight():
		is_broken = true
		end(false)
		return
	super.press()


## The green and the red part both fit on the dial.
func _move_zone() -> void:
	zone_start = _random.randf_range(0.05, 0.95 - get_zone_size() - get_tight_size())


func _draw() -> void:
	var center := size / 2.0
	draw_rect(Rect2(center - Vector2(260, 230), Vector2(520, 460)), BACK_COLOR)
	_draw_arc_part(center, 0.0, 1.0, DIAL_COLOR)
	_draw_arc_part(center, zone_start, zone_start + get_zone_size(), ZONE_COLOR)
	_draw_arc_part(center, zone_start + get_zone_size(), zone_start + get_zone_size() + get_tight_size(), TIGHT_COLOR)
	var angle := _to_angle(marker)
	var tip := center + Vector2.from_angle(angle) * (DIAL_RADIUS + 10.0)
	draw_line(center, tip, MARK_COLOR, 6.0)
	draw_circle(center, 14.0, MARK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-240, -200), tr(str(params.get("title", "SCOOTER_PLUG_TITLE"))),
			HORIZONTAL_ALIGNMENT_CENTER, 480, 20, TEXT_COLOR)
	var status := tr("MINIGAME_TIMING_STATUS") % [hits, int(get_number("hits", 3)), misses, int(get_number("misses", 3))]
	draw_string(font, center + Vector2(-240, 210), status, HORIZONTAL_ALIGNMENT_CENTER, 480, 18, TEXT_COLOR)


## The dial runs clockwise from the left, over the top, to the right.
func _to_angle(share: float) -> float:
	return PI + share * PI


func _draw_arc_part(center: Vector2, from: float, to: float, color: Color) -> void:
	draw_arc(center, DIAL_RADIUS, _to_angle(from), _to_angle(to), 48, color, 22.0)
