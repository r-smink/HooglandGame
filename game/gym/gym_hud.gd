class_name GymHud
extends CanvasLayer
## Shows the game of a training session beside the hero, and the result after it.

const PANEL := Color(0.05, 0.07, 0.07, 0.88)
const TRACK := Color(1, 1, 1, 0.14)
const GREEN := Color(0.45, 0.85, 0.4)
const YELLOW := Color(0.95, 0.78, 0.3)
const RED := Color(0.92, 0.36, 0.3)
const SIZE := Vector2(560, 178)
const BOTTOM: float = 240.0
const SIDE: float = 150.0
const FEEDBACK_SECONDS: float = 0.7
const TITLES: Dictionary[StringName, String] = {
	GymGame.TREADMILL: "GYM_TREADMILL", GymGame.BIKE: "GYM_BIKE", GymGame.BENCH: "GYM_BENCH", GymGame.BAG: "GYM_BAG"}
const HELP: Dictionary[StringName, String] = {
	GymGame.TREADMILL: "GYM_HELP_TREADMILL", GymGame.BIKE: "GYM_HELP_BIKE", GymGame.BENCH: "GYM_HELP_BENCH",
	GymGame.BAG: "GYM_HELP_BAG"}
const COUNTS: Dictionary[StringName, String] = {
	GymGame.TREADMILL: "GYM_COUNT_STEPS", GymGame.BIKE: "GYM_COUNT_TURNS", GymGame.BENCH: "GYM_COUNT_REPS",
	GymGame.BAG: "GYM_COUNT_HITS"}
const FEEDBACK: Dictionary[StringName, String] = {
	GymGame.PERFECT: "GYM_PERFECT", GymGame.GOOD: "GYM_GOOD", GymGame.MISS: "GYM_MISS"}

var game: GymGame = null
## A line during the session about what makes it go faster, for example a friend who helps. Empty for none.
var note: String = ""

var _board: Control
var _font: Font
var _result: PackedStringArray = []
var _result_progress: float = 0.0
var _result_left: float = 0.0


func _init() -> void:
	layer = 4


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_board = Control.new()
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	_board.hide()
	add_child(_board)


func _process(delta: float) -> void:
	_result_left = maxf(_result_left - delta, 0.0)
	_board.visible = game != null or _result_left > 0.0
	if _board.visible:
		_board.queue_redraw()


## Title, a line about how it went, the experience and the way to the next level. `help` tells who made it go faster.
func show_result(title: String, rating: String, gain: String, progress: float, seconds: float, help: String = "") -> void:
	_result = [title, rating, gain, help]
	_result_progress = progress
	_result_left = seconds


func is_showing_result() -> bool:
	return _result_left > 0.0


func _draw_board() -> void:
	if game == null and _result.is_empty():
		return
	var screen := _board.size
	# To the right of the hero, who trains in the middle of the screen.
	var corner := Vector2(minf(screen.x * 0.5 + SIDE, screen.x - SIZE.x - 20.0), screen.y - BOTTOM - SIZE.y)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	_board.draw_style_box(style, Rect2(corner, SIZE))
	if game == null:
		_draw_result(corner)
		return
	_text(corner + Vector2(22, 36), tr(TITLES[game.kind]), 26, Color.WHITE)
	_text(corner + Vector2(SIZE.x - 22, 36), "0:%02d" % ceili(game.get_time_left()), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(corner + Vector2(22, 62), tr(HELP[game.kind]), 18, Color(1, 1, 1, 0.8))
	var track := Rect2(corner + Vector2(22, 84), Vector2(SIZE.x - 44, 34))
	match game.kind:
		GymGame.TREADMILL:
			_draw_treadmill(track)
		GymGame.BIKE:
			_draw_bike(track)
		GymGame.BENCH:
			_draw_bench(track)
		GymGame.BAG:
			_draw_bag(track)
	_text(corner + Vector2(22, 152), tr(COUNTS[game.kind]) % game.count, 18, Color(1, 1, 1, 0.8))
	if game.feedback_age < FEEDBACK_SECONDS and FEEDBACK.has(game.feedback):
		var color: Color = {GymGame.PERFECT: GREEN, GymGame.GOOD: YELLOW, GymGame.MISS: RED}[game.feedback]
		color.a = 1.0 - game.feedback_age / FEEDBACK_SECONDS
		_text(corner + Vector2(SIZE.x * 0.5, 154), tr(FEEDBACK[game.feedback]), 24, color, HORIZONTAL_ALIGNMENT_CENTER)
	_text(corner + Vector2(SIZE.x - 22, 152), note, 18, GREEN, HORIZONTAL_ALIGNMENT_RIGHT)
	# The time that is left, as a thin line at the bottom.
	_board.draw_rect(Rect2(corner + Vector2(0, SIZE.y - 5), Vector2(SIZE.x * (1.0 - game.get_share()), 5)), YELLOW)


func _draw_result(corner: Vector2) -> void:
	_text(corner + Vector2(SIZE.x * 0.5, 44), _result[0], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text(corner + Vector2(SIZE.x * 0.5, 80), _result[1], 22, YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	_text(corner + Vector2(SIZE.x * 0.5, 112), _result[2], 20, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	var track := Rect2(corner + Vector2(60, 134), Vector2(SIZE.x - 120, 14))
	_board.draw_rect(track, TRACK)
	_board.draw_rect(Rect2(track.position, Vector2(track.size.x * _result_progress, track.size.y)), GREEN)
	_text(corner + Vector2(SIZE.x * 0.5, 169), _result[3], 17, GREEN, HORIZONTAL_ALIGNMENT_CENTER)


## Steps come in from the right, the green zone on the left is the moment to press.
func _draw_treadmill(track: Rect2) -> void:
	_board.draw_rect(track, TRACK)
	var target := track.position.x + 70.0
	var per_second := 190.0
	var good := game.data.good_window * per_second
	var perfect := game.data.perfect_window * per_second
	_board.draw_rect(Rect2(target - good, track.position.y, good * 2.0, track.size.y), Color(YELLOW, 0.35))
	_board.draw_rect(Rect2(target - perfect, track.position.y, perfect * 2.0, track.size.y), Color(GREEN, 0.7))
	var at := game.beat_at
	for i in 6:
		var x := target + (at - game.elapsed) * per_second
		if x > track.end.x - 8.0:
			break
		if x > track.position.x + 8.0:
			_board.draw_circle(Vector2(x, track.get_center().y), 11.0 if i == 0 else 8.0, Color.WHITE)
		at += game.get_beat_seconds()


## The needle must stay in the green band, which slowly moves.
func _draw_bike(track: Rect2) -> void:
	_board.draw_rect(track, TRACK)
	var width := game.data.band_width * track.size.x
	_board.draw_rect(Rect2(track.position.x + game.band_center * track.size.x - width * 0.5, track.position.y, width,
			track.size.y), Color(GREEN, 0.7))
	var x := track.position.x + clampf(game.speed, 0.0, 1.0) * track.size.x
	_board.draw_rect(Rect2(x - 4.0, track.position.y - 5.0, 8.0, track.size.y + 10.0), Color.WHITE)


## The bar fills while the button is held. Let go in the green part.
func _draw_bench(track: Rect2) -> void:
	_board.draw_rect(track, TRACK)
	var from := game.data.lift_zone * track.size.x
	_board.draw_rect(Rect2(track.position.x + from, track.position.y, track.size.x - from, track.size.y), Color(GREEN, 0.45))
	var color := Color.WHITE if not game.is_lowering else Color(1, 1, 1, 0.45)
	_board.draw_rect(Rect2(track.position, Vector2(track.size.x * game.lift, track.size.y)).grow(-5.0), color)


## Two pads. The one that lights up must be hit.
func _draw_bag(track: Rect2) -> void:
	for side: int in [-1, 1]:
		var pad := Rect2(track.position.x + (0.0 if side < 0 else track.size.x * 0.52), track.position.y,
				track.size.x * 0.48, track.size.y)
		var is_lit := game.cue == side
		_board.draw_rect(pad, Color(GREEN, 0.4 + 0.6 * game.cue_left / game.data.cue_window) if is_lit else TRACK)
		_text(pad.get_center() + Vector2(0, 7), tr("GYM_LEFT" if side < 0 else "GYM_RIGHT"), 20,
				Color.BLACK if is_lit else Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER)


func _text(at: Vector2, text: String, size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var shift := 0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (width if align == HORIZONTAL_ALIGNMENT_RIGHT else width * 0.5)
	_board.draw_string(_font, at - Vector2(shift, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
