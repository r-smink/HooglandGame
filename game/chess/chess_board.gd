class_name ChessBoard
extends CanvasLayer
## A game of chess on screen against the computer. The hero plays white, from the bottom of the board.
## Mouse: click a piece and then a square. Keys and controller: the arrows move a cursor, accept picks and moves,
## cancel lets go of the piece. The board pauses the game while it is open.

## The game is over and the board is closed: WIN, LOSS, DRAW or GAVE_UP, seen from the hero.
signal finished(result: StringName)
## A move was played, by the hero or by the computer.
signal moved(move: int)

const WIN: StringName = &"win"
const LOSS: StringName = &"loss"
const DRAW: StringName = &"draw"
const GAVE_UP: StringName = &"gave_up"
const HERO: int = ChessPosition.WHITE
const BUTTON_UNDO: int = 0
const BUTTON_GIVE_UP: int = 1
const BUTTONS: int = 2
const PANEL := Color(0.05, 0.07, 0.07, 0.94)
const SHADE := Color(0, 0, 0, 0.45)
const LIGHT_SQUARE := Color(0.87, 0.83, 0.7)
const DARK_SQUARE := Color(0.44, 0.57, 0.41)
const LAST_MOVE := Color(0.96, 0.82, 0.25, 0.45)
const SELECTED := Color(0.98, 0.86, 0.3, 0.75)
const TARGET := Color(0.1, 0.12, 0.1, 0.38)
const CHECK := Color(0.9, 0.25, 0.2, 0.75)
const CURSOR := Color(1, 1, 1, 0.95)
const GREEN := Color(0.45, 0.85, 0.4)
const YELLOW := Color(0.95, 0.78, 0.3)
const RED := Color(0.92, 0.36, 0.3)
const DIM := Color(1, 1, 1, 0.7)
const WHITE_FILL := Color(0.97, 0.95, 0.89)
const WHITE_LINE := Color(0.13, 0.13, 0.15)
const BLACK_FILL := Color(0.17, 0.18, 0.21)
const BLACK_LINE := Color(0.92, 0.9, 0.82)
const BUTTON := Color(1, 1, 1, 0.12)
const PAD: float = 26.0
const TITLE_HEIGHT: float = 46.0
const LABEL_HEIGHT: float = 24.0
const GAP: float = 28.0
const SIDE_WIDTH: float = 330.0
const BUTTON_HEIGHT: float = 44.0
const MIN_SQUARE: float = 36.0
const MAX_SQUARE: float = 92.0
## Room above and below the panel.
const MARGIN: float = 60.0
const RESULT_KEYS: Dictionary[StringName, String] = {
	ChessGame.CHECKMATE: "CHESS_RESULT_MATE", ChessGame.STALEMATE: "CHESS_RESULT_STALEMATE",
	ChessGame.REPETITION: "CHESS_RESULT_REPETITION", ChessGame.FIFTY_MOVES: "CHESS_RESULT_FIFTY",
	ChessGame.MATERIAL: "CHESS_RESULT_MATERIAL", ChessGame.RESIGNED: "CHESS_RESULT_GAVE_UP"}
const TITLE_KEYS: Dictionary[StringName, String] = {
	WIN: "CHESS_WON", LOSS: "CHESS_LOST", DRAW: "CHESS_DRAW", GAVE_UP: "CHESS_GAVE_UP"}

var game: ChessGame = null
var computer := ChessComputer.new()
## False in a test: the tree keeps running while the board is open.
var pauses_game: bool = true
var rng := RandomNumberGenerator.new()

var _board: Control
var _font: Font
var _opponent: String = ""
var _hero: String = ""
var _comments: Dictionary = {}
var _settings: Dictionary = {}
var _selected: int = -1
var _targets: PackedInt32Array = []
var _cursor: int = 12
## The button that has the cursor, or -1 when the cursor is on the board.
var _button: int = -1
## The ways to promote the pawn that just reached the other side, while the hero chooses.
var _promotion: PackedInt32Array = []
var _promotion_choice: int = 0
var _is_thinking: bool = false
var _think_left: float = 0.0
var _comment: String = ""
var _comment_left: float = 0.0
var _undos_left: int = 0
var _is_give_up_armed: bool = false
var _has_said_losing: bool = false
## Set when the game is over and the result is on screen.
var _result: StringName = &""
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

static var _shapes: Dictionary[int, Array] = {}


func _init() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_board = Control.new()
	_board.name = "Board"
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_board)
	_board.gui_input.connect(_on_board_input)
	_board.visible = is_open()
	add_child(_board)


func _exit_tree() -> void:
	if is_open():
		_leave()


func is_open() -> bool:
	return game != null


func is_thinking() -> bool:
	return _is_thinking


## The result while it is on screen, empty during the game.
func get_result() -> StringName:
	return _result


func get_undos_left() -> int:
	return _undos_left


## The last thing the opponent said.
func get_comment() -> String:
	return _comment


## Starts a new game. `level` is how the computer plays, see ChessComputer.set_level(). `comments` are lists of
## lines by kind: opening, takes, loses_piece, check, in_check, losing, wins, loses, draw, undo. `settings` holds
## think_seconds [from, to], search_budget_msec, undos, comment_chance, comment_seconds and losing_balance.
func open(opponent_name: String, hero_name: String, level: Dictionary, comments: Dictionary = {},
		settings: Dictionary = {}) -> void:
	if is_open():
		return
	_opponent = opponent_name
	_hero = hero_name
	_comments = comments
	_settings = settings
	game = ChessGame.new()
	computer.rng = rng
	computer.set_level(level)
	_selected = -1
	_targets.clear()
	_promotion.clear()
	_cursor = 12
	_button = -1
	_is_thinking = false
	_is_give_up_armed = false
	_has_said_losing = false
	_result = &""
	_undos_left = int(settings.get("undos", 0))
	_comment = ""
	_say("opening")
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pauses_game and is_inside_tree():
		get_tree().paused = true
	if _board != null:
		_board.show()
		_board.queue_redraw()


## Closes the board. Tells the result when the game was over, and counts a game that was still going as given up.
func close() -> void:
	if not is_open():
		return
	var result := _result if not _result.is_empty() else GAVE_UP
	_leave()
	finished.emit(result)


## The hero picks the piece on a square, or moves the picked piece there.
func press_square(square: int) -> void:
	if not _can_hero_move() or not _promotion.is_empty():
		return
	_is_give_up_armed = false
	_cursor = square
	_button = -1
	if _selected >= 0:
		var found := PackedInt32Array()
		for move in _targets:
			if ChessPosition.get_to(move) == square:
				found.push_back(move)
		if found.size() == 1:
			_play_hero(found[0])
			return
		if found.size() > 1:
			_promotion = found
			_promotion_choice = 0
			return
	if game.position.squares[square] * HERO > 0 and square != _selected:
		_selected = square
		_targets = game.get_moves_from(square)
	else:
		_selected = -1
		_targets.clear()


## The hero chooses what the pawn becomes: ChessPosition.QUEEN, ROOK, BISHOP or KNIGHT.
func choose_promotion(kind: int) -> void:
	for move in _promotion:
		if ChessPosition.get_promotion(move) == kind:
			_promotion.clear()
			_play_hero(move)
			return


## Takes back the last move of the hero and the answer to it. Also after a mate, as long as the result is on screen.
func take_back() -> bool:
	if not is_open() or _is_thinking or _undos_left <= 0 or game.moves.size() < 2:
		return false
	if not _result.is_empty() and not (_result == LOSS and game.get_state() == ChessGame.CHECKMATE):
		return false
	game.undo()
	game.undo()
	_undos_left -= 1
	_result = &""
	_selected = -1
	_targets.clear()
	_promotion.clear()
	_is_give_up_armed = false
	_say("undo")
	return true


## The hero gives up. The result stays on screen until close().
func give_up() -> void:
	if not is_open() or not _result.is_empty():
		return
	game.resign(HERO)
	_is_thinking = false
	_end()


func _process(delta: float) -> void:
	if not is_open():
		return
	_comment_left = maxf(_comment_left - delta, 0.0)
	if _is_thinking:
		_think_left -= delta
		if computer.step(float(_settings.get("search_budget_msec", 4.0))) and _think_left <= 0.0:
			_play_computer(computer.get_move())
	_board.queue_redraw()


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if not is_open() or event is InputEventMouse:
		return
	var is_used := true
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("release_mouse"):
		_cancel()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_accept()
	elif event.is_action_pressed("ui_left", true):
		_move_cursor(-1, 0)
	elif event.is_action_pressed("ui_right", true):
		_move_cursor(1, 0)
	elif event.is_action_pressed("ui_up", true):
		_move_cursor(0, 1)
	elif event.is_action_pressed("ui_down", true):
		_move_cursor(0, -1)
	elif key != null and key.pressed and not key.echo and (key.physical_keycode == KEY_Z or key.physical_keycode == KEY_BACKSPACE):
		take_back()
	else:
		is_used = false
	# Nothing else may react to the keys while the board is open.
	if is_used or key != null or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


# --- Playing ---------------------------------------------------------------------------------

func _can_hero_move() -> bool:
	return is_open() and _result.is_empty() and not _is_thinking and game.position.side == HERO


func _play_hero(move: int) -> void:
	var captured := game.position.get_captured(move)
	if not game.play(move):
		return
	_selected = -1
	_targets.clear()
	moved.emit(move)
	if game.is_over():
		_end()
		return
	var balance := ChessComputer.get_balance(game.position) * HERO
	if not _has_said_losing and balance >= int(_settings.get("losing_balance", 500)):
		_has_said_losing = true
		_say("losing")
	elif captured != 0:
		_say("loses_piece", true)
	elif game.is_check():
		_say("in_check", true)
	computer.begin(game.position)
	_is_thinking = true
	var seconds: Array = _settings.get("think_seconds", [0.0, 0.0])
	_think_left = rng.randf_range(float(seconds[0]), float(seconds[1]))


func _play_computer(move: int) -> void:
	_is_thinking = false
	if move == -1:
		return
	var captured := game.position.get_captured(move)
	game.play(move)
	moved.emit(move)
	if game.is_over():
		_end()
	elif game.is_check():
		_say("check")
	elif captured != 0:
		_say("takes", true)


func _end() -> void:
	var winner := game.get_winner()
	if game.get_state() == ChessGame.RESIGNED:
		_result = GAVE_UP
	elif winner == 0:
		_result = DRAW
	else:
		_result = WIN if winner == HERO else LOSS
	_selected = -1
	_targets.clear()
	_promotion.clear()
	var kind: String = {WIN: "loses", LOSS: "wins", DRAW: "draw", GAVE_UP: "wins"}[_result]
	_say(kind)


## The opponent says a line of a kind. `is_chance` means: only now and then.
func _say(kind: String, is_chance: bool = false) -> void:
	var lines: Array = _comments.get(kind, [])
	if lines.is_empty() or (is_chance and rng.randf() >= float(_settings.get("comment_chance", 1.0))):
		return
	_comment = str(lines[rng.randi_range(0, lines.size() - 1)])
	_comment_left = float(_settings.get("comment_seconds", 6.0))


func _leave() -> void:
	game = null
	_is_thinking = false
	_result = &""
	if _board != null:
		_board.hide()
	Input.mouse_mode = _mouse_mode_before
	if pauses_game and is_inside_tree():
		get_tree().paused = false


# --- Input -----------------------------------------------------------------------------------

func _accept() -> void:
	if not _result.is_empty():
		close()
	elif not _promotion.is_empty():
		choose_promotion(ChessPosition.PROMOTIONS[_promotion_choice])
	elif _button >= 0:
		_press_button(_button)
	else:
		press_square(_cursor)


func _cancel() -> void:
	if not _result.is_empty():
		close()
	elif not _promotion.is_empty():
		_promotion.clear()
	elif _selected >= 0:
		_selected = -1
		_targets.clear()
	else:
		# Esc with nothing in hand asks to give up, a second time does it.
		_button = BUTTON_GIVE_UP
		_press_button(BUTTON_GIVE_UP)


func _press_button(button: int) -> void:
	if button == BUTTON_UNDO:
		take_back()
	elif _is_give_up_armed:
		give_up()
	elif _result.is_empty():
		_is_give_up_armed = true


## One step with the cursor. To the right of the board are the buttons.
func _move_cursor(file_step: int, rank_step: int) -> void:
	if not _result.is_empty():
		return
	if not _promotion.is_empty():
		_promotion_choice = posmod(_promotion_choice + file_step - rank_step, _promotion.size())
		return
	_is_give_up_armed = false
	if _button >= 0:
		if file_step < 0:
			_button = -1
		elif rank_step != 0:
			_button = posmod(_button - rank_step, BUTTONS)
		return
	var file := (_cursor & 7) + file_step
	var rank := clampi((_cursor >> 3) + rank_step, 0, 7)
	if file > 7:
		_button = BUTTON_UNDO
		return
	_cursor = rank * 8 + maxi(file, 0)


func _on_board_input(event: InputEvent) -> void:
	if not is_open():
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var over := _get_square_at(motion.position)
		if over >= 0 and _result.is_empty() and _promotion.is_empty():
			_cursor = over
			_button = -1
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	_board.accept_event()
	for button in BUTTONS:
		if _get_button_rect(button).has_point(click.position):
			_button = button
			_press_button(button)
			return
	if not _result.is_empty():
		close()
		return
	if not _promotion.is_empty():
		for index in _promotion.size():
			if _get_promotion_rect(index).has_point(click.position):
				choose_promotion(ChessPosition.PROMOTIONS[index])
				return
		_promotion.clear()
		return
	var square := _get_square_at(click.position)
	if square >= 0:
		press_square(square)


# --- Places on screen --------------------------------------------------------------------------

func _get_square_size() -> float:
	return clampf(floorf((_board.size.y - MARGIN * 2.0 - TITLE_HEIGHT - LABEL_HEIGHT - PAD * 2.0) / 8.0), MIN_SQUARE, MAX_SQUARE)


func _get_panel() -> Rect2:
	var square := _get_square_size()
	var size := Vector2(square * 8.0 + GAP + SIDE_WIDTH + PAD * 2.0, square * 8.0 + TITLE_HEIGHT + LABEL_HEIGHT + PAD * 2.0)
	return Rect2(((_board.size - size) * 0.5).floor(), size)


## The top left corner of the square a8.
func _get_origin() -> Vector2:
	return _get_panel().position + Vector2(PAD, PAD + TITLE_HEIGHT)


func _get_square_rect(square: int) -> Rect2:
	var size := _get_square_size()
	return Rect2(_get_origin() + Vector2(square & 7, 7 - (square >> 3)) * size, Vector2(size, size))


## The square under a point, or -1.
func _get_square_at(at: Vector2) -> int:
	var local := (at - _get_origin()) / _get_square_size()
	if local.x < 0.0 or local.y < 0.0 or local.x >= 8.0 or local.y >= 8.0:
		return -1
	return (7 - int(local.y)) * 8 + int(local.x)


func _get_side() -> Rect2:
	var size := _get_square_size()
	return Rect2(_get_origin() + Vector2(size * 8.0 + GAP, 0), Vector2(SIDE_WIDTH, size * 8.0))


func _get_button_rect(button: int) -> Rect2:
	var side := _get_side()
	var top := side.end.y - (BUTTONS - button) * (BUTTON_HEIGHT + 10.0) - 34.0
	return Rect2(side.position.x, top, side.size.x, BUTTON_HEIGHT)


## The four pieces to choose from, in the middle of the board.
func _get_promotion_rect(index: int) -> Rect2:
	var size := _get_square_size()
	return Rect2(_get_origin() + Vector2(2.0 + index, 3.5) * size, Vector2(size, size))


# --- Drawing ---------------------------------------------------------------------------------

func _draw_board() -> void:
	if not is_open():
		return
	_board.draw_rect(Rect2(Vector2.ZERO, _board.size), SHADE)
	var panel := _get_panel()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	_board.draw_style_box(style, panel)
	_text(panel.position + Vector2(PAD, PAD + 24.0), tr("CHESS_TITLE") % _opponent, 28, Color.WHITE)
	_draw_squares()
	_draw_side()
	if not _promotion.is_empty():
		_draw_promotion()
	if not _result.is_empty():
		_draw_result()


func _draw_squares() -> void:
	var size := _get_square_size()
	var last := game.get_last_move()
	var king := game.position.get_king(game.position.side) if game.is_check() else -1
	for square in 64:
		var rect := _get_square_rect(square)
		var is_dark := ((square & 7) + (square >> 3)) % 2 == 0
		_board.draw_rect(rect, DARK_SQUARE if is_dark else LIGHT_SQUARE)
		if last != -1 and (square == ChessPosition.get_from(last) or square == ChessPosition.get_to(last)):
			_board.draw_rect(rect, LAST_MOVE)
		if square == _selected:
			_board.draw_rect(rect, SELECTED)
		if square == king:
			_board.draw_rect(rect, CHECK)
		var piece := game.position.squares[square]
		if piece != 0:
			_draw_piece(rect.get_center(), size, piece)
	for move in _targets:
		var to := ChessPosition.get_to(move)
		var rect := _get_square_rect(to)
		if game.position.get_captured(move) != 0:
			_board.draw_arc(rect.get_center(), size * 0.43, 0.0, TAU, 32, TARGET, size * 0.08, true)
		else:
			_board.draw_circle(rect.get_center(), size * 0.16, TARGET)
	var origin := _get_origin()
	for index in 8:
		_text(origin + Vector2((index + 0.5) * size, size * 8.0 + 18.0), char(97 + index), 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		_text(origin + Vector2(-9.0, (7.5 - index) * size + 6.0), str(index + 1), 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if _button < 0 and _result.is_empty() and _promotion.is_empty():
		_board.draw_rect(_get_square_rect(_cursor).grow(-2.0), CURSOR, false, 4.0)


func _draw_side() -> void:
	var side := _get_side()
	var at := side.position
	var small := _get_square_size() * 0.42
	# The opponent at the top with what he took, the hero at the bottom.
	_text(at + Vector2(0, 20), _opponent, 24, Color.WHITE)
	_draw_row(at + Vector2(0, 34), small, game.get_lost_pieces(HERO))
	var line := tr("CHESS_THINKING") % _opponent if _is_thinking else ""
	_text(at + Vector2(0, 34.0 + small * 2.0 + 22.0), line, 18, YELLOW)
	if _comment_left > 0.0:
		var bubble := Rect2(at + Vector2(0, 34.0 + small * 2.0 + 36.0), Vector2(side.size.x, 96.0))
		var style := StyleBoxFlat.new()
		style.bg_color = BUTTON
		style.set_corner_radius_all(6)
		_board.draw_style_box(style, bubble)
		_board.draw_multiline_string(_font, bubble.position + Vector2(12, 28), _comment, HORIZONTAL_ALIGNMENT_LEFT,
				bubble.size.x - 24.0, 19, 3, Color.WHITE)
	var top := _get_button_rect(0).position.y
	_draw_row(Vector2(at.x, top - 16.0 - small * 2.0), small, game.get_lost_pieces(-HERO))
	_text(Vector2(at.x, top - 28.0 - small * 2.0), _hero, 24, Color.WHITE)
	var status := ""
	var color := GREEN
	if game.is_check() and _result.is_empty():
		status = tr("CHESS_CHECK")
		color = RED
	elif _can_hero_move():
		status = tr("CHESS_YOUR_TURN")
	_text(Vector2(side.end.x, top - 28.0 - small * 2.0), status, 20, color, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_button(BUTTON_UNDO, tr("CHESS_UNDO") % _undos_left, _undos_left > 0 and game.moves.size() >= 2 and not _is_thinking)
	_draw_button(BUTTON_GIVE_UP, tr("CHESS_GIVE_UP_SURE" if _is_give_up_armed else "CHESS_GIVE_UP"), _result.is_empty())
	_board.draw_multiline_string(_font, Vector2(at.x, side.end.y - 24.0), tr("CHESS_HELP"), HORIZONTAL_ALIGNMENT_LEFT, side.size.x,
			15, 2, DIM)


## Small pieces in two rows of eight.
func _draw_row(at: Vector2, size: float, pieces: PackedInt32Array) -> void:
	for index in pieces.size():
		@warning_ignore("integer_division")
		var place := Vector2(index % 8, index / 8)
		_draw_piece(at + (place + Vector2(0.5, 0.5)) * size, size, pieces[index])


func _draw_button(button: int, text: String, is_usable: bool) -> void:
	var rect := _get_button_rect(button)
	var style := StyleBoxFlat.new()
	style.bg_color = BUTTON
	style.set_corner_radius_all(6)
	if _button == button:
		style.border_color = CURSOR
		style.set_border_width_all(3)
	_board.draw_style_box(style, rect)
	var color := Color.WHITE if is_usable else Color(1, 1, 1, 0.35)
	if button == BUTTON_GIVE_UP and _is_give_up_armed:
		color = RED
	_text(rect.get_center() + Vector2(0, 7), text, 20, color, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_promotion() -> void:
	var size := _get_square_size()
	var first := _get_promotion_rect(0)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	_board.draw_style_box(style, Rect2(first.position - Vector2(14, 44), Vector2(size * _promotion.size() + 28.0, size + 58.0)))
	_text(first.position + Vector2(size * _promotion.size() * 0.5, -14.0), tr("CHESS_PROMOTE"), 20, Color.WHITE,
			HORIZONTAL_ALIGNMENT_CENTER)
	for index in _promotion.size():
		var rect := _get_promotion_rect(index)
		_board.draw_rect(rect, LIGHT_SQUARE if index % 2 == 0 else DARK_SQUARE)
		_draw_piece(rect.get_center(), size, ChessPosition.PROMOTIONS[index] * HERO)
		if index == _promotion_choice:
			_board.draw_rect(rect.grow(-2.0), CURSOR, false, 4.0)


func _draw_result() -> void:
	var size := _get_square_size()
	var center := _get_origin() + Vector2(4, 4) * size
	var box := Rect2(center - Vector2(size * 3.4, 74.0), Vector2(size * 6.8, 148.0))
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(8)
	_board.draw_style_box(style, box)
	var color: Color = {WIN: GREEN, LOSS: RED, DRAW: YELLOW, GAVE_UP: YELLOW}[_result]
	_text(center + Vector2(0, -28), tr(TITLE_KEYS[_result]), 34, color, HORIZONTAL_ALIGNMENT_CENTER)
	_text(center + Vector2(0, 8), tr(RESULT_KEYS[game.get_state()]), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var can_undo := _result == LOSS and game.get_state() == ChessGame.CHECKMATE and _undos_left > 0
	_text(center + Vector2(0, 48), tr("CHESS_CONTINUE_OR_UNDO" if can_undo else "CHESS_CONTINUE"), 17, DIM,
			HORIZONTAL_ALIGNMENT_CENTER)


## A piece as a simple figure: first the outline of every part, then the parts themselves.
func _draw_piece(center: Vector2, size: float, piece: int) -> void:
	if _shapes.is_empty():
		_build_shapes()
	var fill := WHITE_FILL if piece > 0 else BLACK_FILL
	var line := WHITE_LINE if piece > 0 else BLACK_LINE
	var parts: Array = _shapes[absi(piece)]
	var width := maxf(size * 0.07, 2.0)
	for part: Variant in parts:
		if part is Vector3:
			var circle: Vector3 = part
			_board.draw_circle(center + Vector2(circle.x, circle.y) * size, circle.z * size + width * 0.5, line)
		else:
			var points := _place(part, center, size)
			points.push_back(points[0])
			_board.draw_polyline(points, line, width, true)
			_board.draw_circle(points[0], width * 0.5, line)
	for part: Variant in parts:
		if part is Vector3:
			var circle: Vector3 = part
			_board.draw_circle(center + Vector2(circle.x, circle.y) * size, circle.z * size, fill)
		else:
			_board.draw_colored_polygon(_place(part, center, size), fill)
	match absi(piece):
		ChessPosition.BISHOP:
			_board.draw_line(center + Vector2(-0.07, -0.2) * size, center + Vector2(0.07, -0.08) * size, line, width * 0.6, true)
		ChessPosition.KNIGHT:
			_board.draw_circle(center + Vector2(-0.03, -0.2) * size, size * 0.03, line)
		ChessPosition.ROOK:
			_board.draw_line(center + Vector2(-0.19, -0.16) * size, center + Vector2(0.19, -0.16) * size, line, width * 0.5, true)
		ChessPosition.QUEEN, ChessPosition.KING:
			_board.draw_line(center + Vector2(-0.19, 0.18) * size, center + Vector2(0.19, 0.18) * size, line, width * 0.5, true)


func _place(points: PackedVector2Array, center: Vector2, size: float) -> PackedVector2Array:
	var placed := PackedVector2Array()
	for point in points:
		placed.push_back(center + point * size)
	return placed


## The parts of every piece in a square of 1 by 1 around the middle, y down: polygons, and circles as (x, y, radius).
static func _build_shapes() -> void:
	var foot := PackedVector2Array([Vector2(-0.3, 0.3), Vector2(0.3, 0.3), Vector2(0.3, 0.4), Vector2(-0.3, 0.4)])
	_shapes[ChessPosition.PAWN] = [
		PackedVector2Array([Vector2(-0.09, -0.04), Vector2(0.09, -0.04), Vector2(0.21, 0.3), Vector2(-0.21, 0.3)]),
		Vector3(0, -0.15, 0.14), foot]
	_shapes[ChessPosition.ROOK] = [
		PackedVector2Array([Vector2(-0.19, -0.2), Vector2(0.19, -0.2), Vector2(0.19, 0.3), Vector2(-0.19, 0.3)]),
		PackedVector2Array([Vector2(-0.27, -0.38), Vector2(-0.14, -0.38), Vector2(-0.14, -0.3), Vector2(-0.065, -0.3),
				Vector2(-0.065, -0.38), Vector2(0.065, -0.38), Vector2(0.065, -0.3), Vector2(0.14, -0.3), Vector2(0.14, -0.38),
				Vector2(0.27, -0.38), Vector2(0.27, -0.16), Vector2(-0.27, -0.16)]),
		foot]
	_shapes[ChessPosition.KNIGHT] = [
		PackedVector2Array([Vector2(-0.2, 0.3), Vector2(-0.15, 0.08), Vector2(-0.02, -0.08), Vector2(-0.18, -0.02),
				Vector2(-0.29, -0.1), Vector2(-0.1, -0.33), Vector2(-0.06, -0.43), Vector2(0.03, -0.36), Vector2(0.18, -0.24),
				Vector2(0.26, 0.02), Vector2(0.24, 0.3)]),
		foot]
	_shapes[ChessPosition.BISHOP] = [
		PackedVector2Array([Vector2(-0.07, 0.02), Vector2(0.07, 0.02), Vector2(0.2, 0.3), Vector2(-0.2, 0.3)]),
		PackedVector2Array([Vector2(0, -0.36), Vector2(0.12, -0.24), Vector2(0.16, -0.12), Vector2(0.1, 0.02), Vector2(-0.1, 0.02),
				Vector2(-0.16, -0.12), Vector2(-0.12, -0.24)]),
		Vector3(0, -0.39, 0.05), foot]
	_shapes[ChessPosition.QUEEN] = [
		PackedVector2Array([Vector2(-0.3, -0.24), Vector2(-0.17, -0.02), Vector2(-0.15, -0.32), Vector2(-0.05, -0.04),
				Vector2(0, -0.36), Vector2(0.05, -0.04), Vector2(0.15, -0.32), Vector2(0.17, -0.02), Vector2(0.3, -0.24),
				Vector2(0.2, 0.3), Vector2(-0.2, 0.3)]),
		Vector3(-0.3, -0.27, 0.045), Vector3(-0.15, -0.35, 0.045), Vector3(0, -0.39, 0.045), Vector3(0.15, -0.35, 0.045),
		Vector3(0.3, -0.27, 0.045), foot]
	_shapes[ChessPosition.KING] = [
		PackedVector2Array([Vector2(-0.035, -0.45), Vector2(0.035, -0.45), Vector2(0.035, -0.37), Vector2(0.11, -0.37),
				Vector2(0.11, -0.3), Vector2(0.035, -0.3), Vector2(0.035, -0.2), Vector2(-0.035, -0.2), Vector2(-0.035, -0.3),
				Vector2(-0.11, -0.3), Vector2(-0.11, -0.37), Vector2(-0.035, -0.37)]),
		PackedVector2Array([Vector2(-0.14, -0.2), Vector2(0.14, -0.2), Vector2(0.27, -0.06), Vector2(0.19, 0.3), Vector2(-0.19, 0.3),
				Vector2(-0.27, -0.06)]),
		foot]


func _text(at: Vector2, text: String, size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if text.is_empty():
		return
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var shift := 0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (width if align == HORIZONTAL_ALIGNMENT_RIGHT else width * 0.5)
	_board.draw_string(_font, at - Vector2(shift, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
