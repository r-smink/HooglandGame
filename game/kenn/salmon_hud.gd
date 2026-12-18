class_name SalmonHud
extends CanvasLayer
## Shows the game of smoking salmon beside the hero, and the result after it.

const PANEL := Color(0.05, 0.07, 0.07, 0.88)
const TRACK := Color(1, 1, 1, 0.14)
const GREEN := Color(0.45, 0.85, 0.4)
const YELLOW := Color(0.95, 0.78, 0.3)
const RED := Color(0.92, 0.36, 0.3)
const BLUE := Color(0.45, 0.7, 0.95)
const SIZE := Vector2(560, 196)
const BOTTOM: float = 240.0
const SIDE: float = 150.0
const FEEDBACK: Dictionary[StringName, String] = {
	SalmonGame.GOOD: "SALMON_HEAT_GOOD", SalmonGame.HOT: "SALMON_HEAT_HOT", SalmonGame.COLD: "SALMON_HEAT_COLD"}
const FEEDBACK_COLORS: Dictionary[StringName, Color] = {
	SalmonGame.GOOD: GREEN, SalmonGame.HOT: RED, SalmonGame.COLD: BLUE}

var game: SalmonGame = null

var _board: Control
var _font: Font
var _result: PackedStringArray = []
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


## Title, what it did for the hero and how many good evenings there are.
func show_result(title: String, effect: String, count: String, seconds: float) -> void:
	_result = [title, effect, count]
	_result_left = seconds


func is_showing_result() -> bool:
	return _result_left > 0.0


func _draw_board() -> void:
	if game == null and _result.is_empty():
		return
	var screen := _board.size
	# To the right of the hero, who stands in the middle of the screen.
	var corner := Vector2(minf(screen.x * 0.5 + SIDE, screen.x - SIZE.x - 20.0), screen.y - BOTTOM - SIZE.y)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	_board.draw_style_box(style, Rect2(corner, SIZE))
	if game == null:
		_draw_result(corner)
		return
	_text(corner + Vector2(22, 36), tr("SALMON_TITLE"), 26, Color.WHITE)
	_text(corner + Vector2(SIZE.x - 22, 36), "0:%02d" % ceili(game.get_time_left()), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(corner + Vector2(22, 62), tr("SALMON_HELP"), 18, Color(1, 1, 1, 0.8))
	_draw_heat(Rect2(corner + Vector2(22, 84), Vector2(SIZE.x - 44, 34)))
	_text(corner + Vector2(22, 146), tr(FEEDBACK[game.feedback]), 20, FEEDBACK_COLORS[game.feedback])
	if game.gust != 0.0:
		_text(corner + Vector2(SIZE.x - 22, 146), tr("SALMON_WIND_UP" if game.gust > 0.0 else "SALMON_WIND_DOWN"), 18, YELLOW,
				HORIZONTAL_ALIGNMENT_RIGHT)
	elif game.is_flap_open:
		_text(corner + Vector2(SIZE.x - 22, 146), tr("SALMON_FLAP_OPEN"), 18, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	_text(corner + Vector2(22, 174), _get_turn_text(), 20, YELLOW if game.is_turn_time() else Color(1, 1, 1, 0.8))
	_draw_time(Rect2(corner + Vector2(0, SIZE.y - 7), Vector2(SIZE.x, 7)))


func _get_turn_text() -> String:
	if game.is_turned:
		return tr("SALMON_TURN_DONE")
	if game.is_turn_time():
		return tr("SALMON_TURN_NOW")
	if game.is_turn_near():
		return tr("SALMON_TURN_SOON") % ceili(game.get_turn_wait() - float(game.numbers.get("turn_window", 0.0)))
	return tr("SALMON_TURN_MISSED" if game.has_missed_turn() else "SALMON_TURN_WAIT")


## The gauge: cold on the left, hot on the right, the needle must stay in the green band.
func _draw_heat(track: Rect2) -> void:
	_board.draw_rect(track, TRACK)
	var low := game.get_band_low() * track.size.x
	var high := game.get_band_high() * track.size.x
	_board.draw_rect(Rect2(track.position, Vector2(low, track.size.y)), Color(BLUE, 0.25))
	_board.draw_rect(Rect2(track.position.x + low, track.position.y, high - low, track.size.y), Color(GREEN, 0.7))
	_board.draw_rect(Rect2(track.position.x + high, track.position.y, track.size.x - high, track.size.y), Color(RED, 0.3))
	# Wood that still has to catch fire, as a thin line from the needle.
	var x := track.position.x + clampf(game.heat, 0.0, 1.0) * track.size.x
	var coming := minf(game.fuel * track.size.x, track.end.x - x)
	_board.draw_rect(Rect2(x, track.end.y + 3.0, coming, 4.0), YELLOW)
	_board.draw_rect(Rect2(x - 4.0, track.position.y - 5.0, 8.0, track.size.y + 10.0), Color.WHITE)


## The time as a line at the bottom, with the moment to turn the fillets on it.
func _draw_time(line: Rect2) -> void:
	var window := float(game.numbers.get("turn_window", 0.0)) / game.get_seconds() * line.size.x
	var moment := game.get_turn_moment() / game.get_seconds() * line.size.x
	_board.draw_rect(Rect2(line.position, Vector2(line.size.x * game.get_share(), line.size.y)), Color(1, 1, 1, 0.55))
	_board.draw_rect(Rect2(line.position.x + moment - window, line.position.y, window * 2.0, line.size.y),
			Color(GREEN if not game.is_turned else TRACK, 0.9 if not game.is_turned else 0.3))


func _draw_result(corner: Vector2) -> void:
	_text(corner + Vector2(SIZE.x * 0.5, 54), _result[0], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text(corner + Vector2(SIZE.x * 0.5, 100), _result[1], 20, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_text(corner + Vector2(SIZE.x * 0.5, 142), _result[2], 22, YELLOW, HORIZONTAL_ALIGNMENT_CENTER)


func _text(at: Vector2, text: String, size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var shift := 0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (width if align == HORIZONTAL_ALIGNMENT_RIGHT else width * 0.5)
	_board.draw_string(_font, at - Vector2(shift, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
