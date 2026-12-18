extends Minigame
## Tune the scooter: turn the idle screw with left and right and keep the needle of the rev counter in the green band,
## while that band slowly drifts. The needle follows the screw with a little shake. Win after enough seconds in the
## green, lose when the time is up. The helper (Colin, or Roy) comments on how it sounds.
## params: "helper" (name shown with the comments), "seconds" (45), "hold" (seconds in the green to win, 8),
## "band" (width of the green, 0.2), "drift" (turns of the band per second, 0.06), "turn_speed" (screw per second,
## 0.5), "wobble" (shake of the needle, 0.04), "seed".

const ARC_RADIUS: float = 160.0
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const DIAL_COLOR := Color(0.3, 0.3, 0.33)
const BAND_COLOR := Color(0.25, 0.8, 0.35)
const NEEDLE_COLOR := Color(1.0, 0.95, 0.85)
const TIME_COLOR := Color(0.85, 0.45, 0.2)
const TEXT_COLOR := Color(1, 1, 1)
## How fast the needle follows the screw.
const FOLLOW: float = 6.0

## 0.0 to 1.0.
var screw: float = 0.25
var needle: float = 0.25
var band_center: float = 0.5
var time_left: float = 0.0
## Seconds the needle spent in the green.
var held: float = 0.0

var _phase: float = 0.0
var _clock: float = 0.0
var _random := RandomNumberGenerator.new()


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	_phase = _random.randf_range(0.0, TAU)
	time_left = get_number("seconds", 45.0)
	band_center = _get_band_center()


func update_game(delta: float) -> void:
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction != 0.0:
		turn(direction, delta)
	simulate(delta)


## Turns the screw: direction -1 (left, lower) to 1 (right, higher).
func turn(direction: float, delta: float) -> void:
	if not is_over:
		screw = clampf(screw + direction * get_number("turn_speed", 0.5) * delta, 0.0, 1.0)


## Time passes: the band drifts, the needle follows the screw, the time in the green counts.
func simulate(delta: float) -> void:
	if is_over:
		return
	_clock += delta
	band_center = _get_band_center()
	var shake := get_number("wobble", 0.04) * sin(_clock * 11.0 + _phase) * sin(_clock * 3.7)
	needle = lerpf(needle, clampf(screw + shake, 0.0, 1.0), 1.0 - exp(-FOLLOW * delta))
	if is_in_band():
		held += delta
		if held >= get_number("hold", 8.0):
			end(true)
			return
	time_left -= delta
	if time_left <= 0.0:
		end(false)


func get_band_size() -> float:
	return clampf(get_number("band", 0.2), 0.05, 0.8)


func is_in_band() -> bool:
	return absf(needle - band_center) <= get_band_size() * 0.5


## What the helper says now: a key in the translations.
func get_comment_key() -> String:
	if is_in_band():
		return "SCOOTER_TUNE_GOOD"
	return "SCOOTER_TUNE_HIGH" if needle > band_center else "SCOOTER_TUNE_LOW"


## The band swings slowly between a quarter and three quarters of the dial.
func _get_band_center() -> float:
	return 0.5 + 0.25 * sin(_clock * get_number("drift", 0.06) * TAU + _phase)


func _to_angle(share: float) -> float:
	return PI + share * PI


func _draw() -> void:
	var center := size / 2.0 + Vector2(0, 60)
	draw_rect(Rect2(center - Vector2(280, 300), Vector2(560, 440)), BACK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-270, -265), tr("SCOOTER_TUNE_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, 540, 20,
			TEXT_COLOR)
	draw_arc(center, ARC_RADIUS, _to_angle(0.0), _to_angle(1.0), 48, DIAL_COLOR, 22.0)
	var half := get_band_size() * 0.5
	draw_arc(center, ARC_RADIUS, _to_angle(maxf(band_center - half, 0.0)), _to_angle(minf(band_center + half, 1.0)), 24,
			BAND_COLOR, 22.0)
	draw_line(center, center + Vector2.from_angle(_to_angle(needle)) * (ARC_RADIUS + 12.0), NEEDLE_COLOR, 5.0)
	draw_circle(center, 12.0, NEEDLE_COLOR)
	var share := clampf(held / maxf(get_number("hold", 8.0), 0.1), 0.0, 1.0)
	draw_rect(Rect2(center + Vector2(-220, 30), Vector2(440 * share, 12)), BAND_COLOR)
	var comment := "%s: %s" % [str(params.get("helper", "Colin")), tr(get_comment_key())]
	draw_string(font, center + Vector2(-270, 80), comment, HORIZONTAL_ALIGNMENT_CENTER, 540, 18, TEXT_COLOR)
	var status := tr("SCOOTER_TUNE_STATUS") % [maxi(ceili(time_left), 0), floori(held), int(get_number("hold", 8.0))]
	draw_string(font, center + Vector2(-270, 120), status, HORIZONTAL_ALIGNMENT_CENTER, 540, 18, TIME_COLOR)
