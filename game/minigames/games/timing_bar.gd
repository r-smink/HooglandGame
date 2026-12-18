extends Minigame
## A marker runs back and forth over a bar. Press E (interact) or space (jump) while it is in the green zone.
## params: "title" (text above), "hits" (3), "misses" (3 allowed), "speed" (bar widths per second, 0.9),
## "zone" (share of the bar that is green, 0.18), "speed_up" (added speed per hit, 0.15).

const BAR_SIZE := Vector2(620, 46)
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const BAR_COLOR := Color(0.3, 0.3, 0.33)
const ZONE_COLOR := Color(0.25, 0.8, 0.35)
const MARK_COLOR := Color(1.0, 0.95, 0.85)
const TEXT_COLOR := Color(1, 1, 1)

## 0.0 to 1.0 over the bar.
var marker: float = 0.0
var direction: float = 1.0
var hits: int = 0
var misses: int = 0
var zone_start: float = 0.4

var _random := RandomNumberGenerator.new()


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	_move_zone()


func get_zone_size() -> float:
	return clampf(get_number("zone", 0.18), 0.05, 0.9)


func get_speed() -> float:
	return get_number("speed", 0.9) + get_number("speed_up", 0.15) * hits


func is_in_zone() -> bool:
	return marker >= zone_start and marker <= zone_start + get_zone_size()


func update_game(delta: float) -> void:
	marker += direction * get_speed() * delta
	if marker > 1.0:
		marker = 2.0 - marker
		direction = -1.0
	elif marker < 0.0:
		marker = -marker
		direction = 1.0
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
		press()


## One press: a hit in the zone, else a miss.
func press() -> void:
	if is_over:
		return
	if is_in_zone():
		hits += 1
		if hits >= int(get_number("hits", 3)):
			end(true)
			return
		_move_zone()
	else:
		misses += 1
		if misses > int(get_number("misses", 3)):
			end(false)


func _move_zone() -> void:
	zone_start = _random.randf_range(0.05, 0.95 - get_zone_size())


func _draw() -> void:
	var center := size / 2.0
	var bar := Rect2(center - BAR_SIZE / 2.0, BAR_SIZE)
	draw_rect(bar.grow(70), BACK_COLOR)
	draw_rect(bar, BAR_COLOR)
	draw_rect(Rect2(bar.position + Vector2(bar.size.x * zone_start, 0), Vector2(bar.size.x * get_zone_size(), bar.size.y)),
			ZONE_COLOR)
	var x := bar.position.x + bar.size.x * marker
	draw_rect(Rect2(Vector2(x - 4, bar.position.y - 10), Vector2(8, bar.size.y + 20)), MARK_COLOR)
	var font := get_theme_default_font()
	var title := tr(str(params.get("title", "MINIGAME_TIMING_TITLE")))
	draw_string(font, Vector2(bar.position.x, bar.position.y - 30), title, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 26,
			TEXT_COLOR)
	var status := tr("MINIGAME_TIMING_STATUS") % [hits, int(get_number("hits", 3)), misses, int(get_number("misses", 3))]
	draw_string(font, Vector2(bar.position.x, bar.end.y + 44), status, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 18,
			TEXT_COLOR)
