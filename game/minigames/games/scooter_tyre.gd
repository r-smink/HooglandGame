extends Minigame
## Pump up the front tyre: every press of E (interact) pumps a stroke, the tyre loses a little air all the time.
## Space (jump) says it is done: between the two marks wins, above the upper mark is too hard and loses, below the
## lower mark is still too soft and goes on. Pumping up to the burst mark pops the tyre and loses.
## params: "start" (0.3), "low" (0.62), "high" (0.74), "burst" (0.9), "stroke" (0.04 per press, a little random),
## "leak" (per second, 0.01), "seed". Pressures are shares of the gauge.

const GAUGE_SIZE := Vector2(60, 340)
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const GAUGE_COLOR := Color(0.3, 0.3, 0.33)
const AIR_COLOR := Color(0.35, 0.65, 0.95)
const MARK_COLOR := Color(0.25, 0.8, 0.35)
const BURST_COLOR := Color(0.85, 0.2, 0.15)
const TEXT_COLOR := Color(1, 1, 1)

var pressure: float = 0.0
var strokes: int = 0
var is_burst: bool = false
## Done was pressed while the tyre was still too soft.
var was_too_soft: bool = false

var _random := RandomNumberGenerator.new()


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	pressure = get_number("start", 0.3)


func update_game(delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		pump()
	if Input.is_action_just_pressed("jump"):
		finish()
	simulate(delta)


func simulate(delta: float) -> void:
	if not is_over:
		pressure = maxf(pressure - get_number("leak", 0.01) * delta, 0.0)


## One stroke of the pump.
func pump() -> void:
	if is_over:
		return
	strokes += 1
	was_too_soft = false
	pressure += get_number("stroke", 0.04) * _random.randf_range(0.8, 1.2)
	if pressure >= get_number("burst", 0.9):
		is_burst = true
		end(false)


func is_between_marks() -> bool:
	return pressure >= get_number("low", 0.62) and pressure <= get_number("high", 0.74)


## The player says the tyre is ready.
func finish() -> void:
	if is_over:
		return
	if is_between_marks():
		end(true)
	elif pressure > get_number("high", 0.74):
		end(false)
	else:
		was_too_soft = true


func _draw() -> void:
	var center := size / 2.0
	draw_rect(Rect2(center - Vector2(260, 240), Vector2(520, 480)), BACK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-250, -205), tr("SCOOTER_TYRE_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, 500, 20,
			TEXT_COLOR)
	var gauge := Rect2(center - GAUGE_SIZE / 2.0 + Vector2(0, 20), GAUGE_SIZE)
	draw_rect(gauge, GAUGE_COLOR)
	var fill := clampf(pressure, 0.0, 1.0) * gauge.size.y
	draw_rect(Rect2(Vector2(gauge.position.x, gauge.end.y - fill), Vector2(gauge.size.x, fill)), AIR_COLOR)
	for mark: Array in [["low", 0.62, MARK_COLOR], ["high", 0.74, MARK_COLOR], ["burst", 0.9, BURST_COLOR]]:
		var y := gauge.end.y - get_number(str(mark[0]), float(mark[1])) * gauge.size.y
		draw_line(Vector2(gauge.position.x - 24, y), Vector2(gauge.end.x + 24, y), mark[2] as Color, 4.0)
	if was_too_soft:
		draw_string(font, center + Vector2(-250, 215), tr("SCOOTER_TYRE_SOFT"), HORIZONTAL_ALIGNMENT_CENTER, 500, 18,
				TEXT_COLOR)
