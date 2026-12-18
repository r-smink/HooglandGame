class_name ChessComputer
extends RefCounted
## The computer that plays chess: it looks one or two half moves ahead with a simple score for pieces and places,
## and makes a mistake now and then so a casual player can win. The search is cut in pieces, one move of the
## computer per piece, so it can be spread over frames: begin(), step() until it returns true, get_move().

const MATE_SCORE: int = 100000
## A score from here on means mate.
const MATE_LIMIT: int = 90000
const NO_SCORE: int = 1000000
## Worth of a pawn, knight, bishop, rook, queen and king, by the number of the piece.
const WORTH: PackedInt32Array = [0, 100, 320, 330, 500, 900, 0]
const CENTER_BONUS: int = 10
const QUEEN_CENTER_BONUS: int = 3
const PAWN_STEP_BONUS: int = 6
const PAWN_CENTER_BONUS: int = 14
const KING_HOME_BONUS: int = 24
## With less than this on the board, besides pawns and kings, the king may walk to the middle.
const ENDGAME_WORTH: int = 2600

## How many half moves it looks ahead, 1 or more.
var depth: int = 2
## Chance per move to play a move that is a bit worse than the best one, at most `mistake_margin` worse.
var mistake_chance: float = 0.0
var mistake_margin: int = 120
## Chance per move to play just any move.
var blunder_chance: float = 0.0
var rng := RandomNumberGenerator.new()

var _position: ChessPosition = null
var _moves: PackedInt32Array = []
var _scores: PackedInt32Array = []
var _move: int = -1
var _is_endgame: bool = false

static var _tables: Array[PackedInt32Array] = []


## Sets how it plays: {"depth": 2, "mistake_chance": 0.3, "mistake_margin": 120, "blunder_chance": 0.1}.
func set_level(level: Dictionary) -> void:
	depth = maxi(int(level.get("depth", depth)), 1)
	mistake_chance = float(level.get("mistake_chance", mistake_chance))
	mistake_margin = int(level.get("mistake_margin", mistake_margin))
	blunder_chance = float(level.get("blunder_chance", blunder_chance))


## Starts thinking about a move for the side to move. The position itself is not touched.
func begin(position: ChessPosition) -> void:
	_position = position.copy()
	_moves = _position.get_legal_moves()
	_scores.clear()
	_move = -1
	_is_endgame = _get_piece_worth(_position) < ENDGAME_WORTH


## Thinks on for about this many milliseconds, at least one move further. Returns true when the move is known.
func step(budget_msec: float) -> bool:
	if _position == null:
		return true
	var until := Time.get_ticks_usec() + int(budget_msec * 1000.0)
	while _scores.size() < _moves.size():
		_position.make(_moves[_scores.size()])
		_scores.push_back(-_search(depth - 1, -NO_SCORE, NO_SCORE))
		_position.undo()
		if Time.get_ticks_usec() >= until:
			break
	if _scores.size() < _moves.size():
		return false
	if _move == -1:
		_move = _pick()
	return true


func is_done() -> bool:
	return _position == null or _scores.size() >= _moves.size()


## The move it chose, or -1 when it is not done or there is no legal move.
func get_move() -> int:
	return _move


## Thinks until it is done and returns the move, or -1 when there is no legal move.
func choose(position: ChessPosition) -> int:
	begin(position)
	while not step(1000.0):
		pass
	return _move


## The score of a position for white, in hundredths of a pawn.
static func evaluate(position: ChessPosition, is_endgame: bool = false) -> int:
	if _tables.is_empty():
		_build_tables()
	var score := 0
	for square in 64:
		var piece := position.squares[square]
		if piece == 0:
			continue
		if piece > 0:
			score += WORTH[piece] + _get_place(piece, square, is_endgame)
		else:
			# The table is for white: black looks at the board from the other side.
			score -= WORTH[-piece] + _get_place(-piece, square ^ 56, is_endgame)
	return score


## White minus black in pieces only, in hundredths of a pawn.
static func get_balance(position: ChessPosition) -> int:
	var score := 0
	for piece in position.squares:
		score += WORTH[piece] if piece > 0 else -WORTH[-piece]
	return score


static func _get_place(kind: int, square: int, is_endgame: bool) -> int:
	if kind == ChessPosition.KING and is_endgame:
		return _tables[ChessPosition.KNIGHT][square]
	return _tables[kind][square]


## What a piece is worth extra on each square, for white.
static func _build_tables() -> void:
	_tables.resize(7)
	for kind in 7:
		var table := PackedInt32Array()
		table.resize(64)
		for square in 64:
			var file := square & 7
			var rank := square >> 3
			# 0 on the edge, 3 on the four squares in the middle.
			var center := mini(mini(file, 7 - file), mini(rank, 7 - rank))
			match kind:
				ChessPosition.PAWN:
					table[square] = (rank - 1) * PAWN_STEP_BONUS + (PAWN_CENTER_BONUS if center == 3 else 0)
				ChessPosition.KNIGHT, ChessPosition.BISHOP:
					table[square] = center * CENTER_BONUS
				ChessPosition.QUEEN:
					table[square] = center * QUEEN_CENTER_BONUS
				ChessPosition.KING:
					# At home behind the pawns, best in a corner.
					table[square] = (KING_HOME_BONUS if rank == 0 else -rank * CENTER_BONUS) + (CENTER_BONUS if file < 3 or file > 5 else 0)
		_tables[kind] = table


static func _get_piece_worth(position: ChessPosition) -> int:
	var worth := 0
	for piece in position.squares:
		if absi(piece) != ChessPosition.PAWN:
			worth += WORTH[absi(piece)]
	return worth


## The best score that the side to move can reach, seen from that side.
func _search(left: int, alpha: int, beta: int) -> int:
	if left <= 0:
		# A mate on the last move must not be missed.
		if _position.is_in_check() and not _position.has_legal_move():
			return -MATE_SCORE
		return evaluate(_position, _is_endgame) * _position.side
	var mover := _position.side
	var best := -NO_SCORE
	for move in _position.get_pseudo_moves():
		_position.make(move)
		if _position.is_attacked(_position.get_king(mover), -mover):
			_position.undo()
			continue
		var score := -_search(left - 1, -beta, -alpha)
		_position.undo()
		if score > best:
			best = score
			if score > alpha:
				alpha = score
				if alpha >= beta:
					break
	if best == -NO_SCORE:
		# No legal move: mate, sooner is worse, or stalemate.
		return -MATE_SCORE - left if _position.is_in_check() else 0
	return best


func _pick() -> int:
	if _moves.is_empty():
		return -1
	var best := 0
	for index in _moves.size():
		if _scores[index] > _scores[best]:
			best = index
	# A mate is never missed.
	if _scores[best] >= MATE_LIMIT:
		return _moves[best]
	if rng.randf() < blunder_chance:
		return _moves[rng.randi_range(0, _moves.size() - 1)]
	var near := PackedInt32Array()
	var equal := PackedInt32Array()
	for index in _moves.size():
		if _scores[index] == _scores[best]:
			equal.push_back(_moves[index])
		elif _scores[index] >= _scores[best] - mistake_margin:
			near.push_back(_moves[index])
	if not near.is_empty() and rng.randf() < mistake_chance:
		return near[rng.randi_range(0, near.size() - 1)]
	return equal[rng.randi_range(0, equal.size() - 1)]
