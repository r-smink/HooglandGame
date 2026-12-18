class_name ChessPosition
extends RefCounted
## A chess position and the rules: every legal move, check, castling, en passant and promotion.
## A square is rank * 8 + file, a1 is 0 and h8 is 63. White pieces are positive, black pieces negative.
## A move is one number: from, to, the piece of a promotion and a flag, see create_move().

const PAWN: int = 1
const KNIGHT: int = 2
const BISHOP: int = 3
const ROOK: int = 4
const QUEEN: int = 5
const KING: int = 6
const WHITE: int = 1
const BLACK: int = -1
const CASTLE_WHITE_KING: int = 1
const CASTLE_WHITE_QUEEN: int = 2
const CASTLE_BLACK_KING: int = 4
const CASTLE_BLACK_QUEEN: int = 8
const FLAG_NONE: int = 0
const FLAG_EN_PASSANT: int = 1
const FLAG_CASTLE: int = 2
const FLAG_DOUBLE: int = 3
const START_FEN: String = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const FEN_PIECES: String = "PNBRQK"
const PROMOTIONS: PackedInt32Array = [QUEEN, ROOK, BISHOP, KNIGHT]
## File and rank steps.
const KNIGHT_STEPS: PackedInt32Array = [1, 2, 2, 1, 2, -1, 1, -2, -1, -2, -2, -1, -2, 1, -1, 2]
const STRAIGHT_STEPS: PackedInt32Array = [1, 0, -1, 0, 0, 1, 0, -1]
const DIAGONAL_STEPS: PackedInt32Array = [1, 1, 1, -1, -1, 1, -1, -1]
const ALL_STEPS: PackedInt32Array = [1, 0, -1, 0, 0, 1, 0, -1, 1, 1, 1, -1, -1, 1, -1, -1]
## What is kept per move to take it back.
const UNDO_SIZE: int = 5

var squares: PackedInt32Array = []
## Who is to move: WHITE or BLACK.
var side: int = WHITE
## The castling rights that are left, as bits.
var castling: int = 0
## The square a pawn just jumped over, or -1.
var en_passant: int = -1
## Half moves since the last capture or pawn move, for the rule of 50 moves.
var halfmove: int = 0
var fullmove: int = 1

var _white_king: int = -1
var _black_king: int = -1
var _undo: PackedInt32Array = []


static func create_move(from: int, to: int, promotion: int = 0, flag: int = FLAG_NONE) -> int:
	return from | (to << 6) | (promotion << 12) | (flag << 15)


static func get_from(move: int) -> int:
	return move & 63


static func get_to(move: int) -> int:
	return (move >> 6) & 63


## The kind of piece a pawn becomes, or 0.
static func get_promotion(move: int) -> int:
	return (move >> 12) & 7


static func get_flag(move: int) -> int:
	return (move >> 15) & 3


## "e2" gives 12. Returns -1 for something else.
static func get_square(square_name: String) -> int:
	if square_name.length() != 2:
		return -1
	var file := square_name.unicode_at(0) - 97
	var rank := square_name.unicode_at(1) - 49
	return rank * 8 + file if file >= 0 and file < 8 and rank >= 0 and rank < 8 else -1


static func get_square_name(square: int) -> String:
	return char(97 + (square & 7)) + char(49 + (square >> 3))


static func from_fen(fen: String = START_FEN) -> ChessPosition:
	var position := ChessPosition.new()
	position.set_fen(fen)
	return position


func _init() -> void:
	squares.resize(64)


func set_fen(fen: String) -> void:
	var parts := fen.split(" ", false)
	squares.fill(0)
	_undo.clear()
	_white_king = -1
	_black_king = -1
	var rank := 7
	var file := 0
	for letter in parts[0]:
		if letter == "/":
			rank -= 1
			file = 0
		elif letter.is_valid_int():
			file += int(letter)
		else:
			var kind := FEN_PIECES.find(letter.to_upper()) + 1
			var piece := kind if letter == letter.to_upper() else -kind
			squares[rank * 8 + file] = piece
			if piece == KING:
				_white_king = rank * 8 + file
			elif piece == -KING:
				_black_king = rank * 8 + file
			file += 1
	side = BLACK if parts.size() > 1 and parts[1] == "b" else WHITE
	castling = 0
	var rights := parts[2] if parts.size() > 2 else "-"
	for index in 4:
		if rights.contains("KQkq"[index]):
			castling |= 1 << index
	en_passant = get_square(parts[3]) if parts.size() > 3 else -1
	halfmove = int(parts[4]) if parts.size() > 4 else 0
	fullmove = int(parts[5]) if parts.size() > 5 else 1


## A copy that can be played on without changing this one. Moves made before cannot be taken back in the copy.
func copy() -> ChessPosition:
	var other := ChessPosition.new()
	other.squares = squares.duplicate()
	other.side = side
	other.castling = castling
	other.en_passant = en_passant
	other.halfmove = halfmove
	other.fullmove = fullmove
	other._white_king = _white_king
	other._black_king = _black_king
	return other


## The same number for the same position with the same rights, to see a position come back.
func get_key() -> int:
	return hash([squares, side, castling, en_passant])


func get_king(of_side: int) -> int:
	return _white_king if of_side == WHITE else _black_king


func is_in_check() -> bool:
	return is_attacked(get_king(side), -side)


## Plays a move without checking it. It must come from get_legal_moves() or get_pseudo_moves().
func make(move: int) -> void:
	var from := move & 63
	var to := (move >> 6) & 63
	var promotion := (move >> 12) & 7
	var flag := (move >> 15) & 3
	var piece := squares[from]
	var captured := squares[to]
	_undo.push_back(move)
	_undo.push_back(captured)
	_undo.push_back(castling)
	_undo.push_back(en_passant)
	_undo.push_back(halfmove)
	squares[from] = 0
	squares[to] = piece if promotion == 0 else promotion * side
	if flag == FLAG_EN_PASSANT:
		squares[to - 8 * side] = 0
	elif flag == FLAG_CASTLE:
		if to > from:
			squares[to - 1] = squares[to + 1]
			squares[to + 1] = 0
		else:
			squares[to + 1] = squares[to - 2]
			squares[to - 2] = 0
	en_passant = (from + to) >> 1 if flag == FLAG_DOUBLE else -1
	if piece == KING:
		_white_king = to
	elif piece == -KING:
		_black_king = to
	castling &= _get_rights_left(from) & _get_rights_left(to)
	halfmove = 0 if absi(piece) == PAWN or captured != 0 else halfmove + 1
	if side == BLACK:
		fullmove += 1
	side = -side


## Takes back the last move that was made on this position.
func undo() -> void:
	var at := _undo.size() - UNDO_SIZE
	var move := _undo[at]
	var captured := _undo[at + 1]
	castling = _undo[at + 2]
	en_passant = _undo[at + 3]
	halfmove = _undo[at + 4]
	_undo.resize(at)
	side = -side
	if side == BLACK:
		fullmove -= 1
	var from := move & 63
	var to := (move >> 6) & 63
	var flag := (move >> 15) & 3
	var piece := squares[to]
	if (move >> 12) & 7 != 0:
		piece = PAWN * side
	squares[from] = piece
	squares[to] = captured
	if flag == FLAG_EN_PASSANT:
		squares[to - 8 * side] = -PAWN * side
	elif flag == FLAG_CASTLE:
		if to > from:
			squares[to + 1] = squares[to - 1]
			squares[to - 1] = 0
		else:
			squares[to - 2] = squares[to + 1]
			squares[to + 1] = 0
	if piece == KING:
		_white_king = from
	elif piece == -KING:
		_black_king = from


## True when a piece of `by` could capture on this square.
func is_attacked(square: int, by: int) -> bool:
	var file := square & 7
	var rank := square >> 3
	var pawn_rank := rank - by
	if pawn_rank >= 0 and pawn_rank < 8:
		if file > 0 and squares[pawn_rank * 8 + file - 1] == PAWN * by:
			return true
		if file < 7 and squares[pawn_rank * 8 + file + 1] == PAWN * by:
			return true
	for index in 8:
		var f := file + KNIGHT_STEPS[index * 2]
		var r := rank + KNIGHT_STEPS[index * 2 + 1]
		if f >= 0 and f < 8 and r >= 0 and r < 8 and squares[r * 8 + f] == KNIGHT * by:
			return true
	for index in 8:
		var step_file := ALL_STEPS[index * 2]
		var step_rank := ALL_STEPS[index * 2 + 1]
		var f := file + step_file
		var r := rank + step_rank
		var distance := 1
		while f >= 0 and f < 8 and r >= 0 and r < 8:
			var piece := squares[r * 8 + f] * by
			if piece != 0:
				if piece == QUEEN or piece == (ROOK if index < 4 else BISHOP) or (piece == KING and distance == 1):
					return true
				break
			f += step_file
			r += step_rank
			distance += 1
	return false


## Every move of the side to move by the way the pieces go. The own king may be left in check.
func get_pseudo_moves() -> PackedInt32Array:
	var moves := PackedInt32Array()
	for square in 64:
		var piece := squares[square] * side
		if piece <= 0:
			continue
		var file := square & 7
		var rank := square >> 3
		match piece:
			PAWN:
				_add_pawn_moves(moves, square, file, rank)
			KNIGHT:
				_add_steps(moves, square, file, rank, KNIGHT_STEPS)
			BISHOP:
				_add_slides(moves, square, file, rank, DIAGONAL_STEPS)
			ROOK:
				_add_slides(moves, square, file, rank, STRAIGHT_STEPS)
			QUEEN:
				_add_slides(moves, square, file, rank, ALL_STEPS)
			KING:
				_add_steps(moves, square, file, rank, ALL_STEPS)
				_add_castling(moves, square)
	return moves


func get_legal_moves() -> PackedInt32Array:
	var moves := PackedInt32Array()
	var mover := side
	for move in get_pseudo_moves():
		make(move)
		if not is_attacked(get_king(mover), -mover):
			moves.push_back(move)
		undo()
	return moves


func has_legal_move() -> bool:
	var mover := side
	for move in get_pseudo_moves():
		make(move)
		var is_legal := not is_attacked(get_king(mover), -mover)
		undo()
		if is_legal:
			return true
	return false


## How many ways there are to play this many half moves. The known numbers prove the rules.
func perft(depth: int) -> int:
	if depth <= 0:
		return 1
	var moves := get_legal_moves()
	if depth == 1:
		return moves.size()
	var count := 0
	for move in moves:
		make(move)
		count += perft(depth - 1)
		undo()
	return count


## The piece that a move takes off the board, as it stands before the move. 0 for none.
func get_captured(move: int) -> int:
	if get_flag(move) == FLAG_EN_PASSANT:
		return -PAWN * side
	return squares[get_to(move)]


## The rights that stay when something leaves or reaches this square: a king or rook that moves, a rook that is taken.
func _get_rights_left(square: int) -> int:
	match square:
		0:
			return 15 & ~CASTLE_WHITE_QUEEN
		4:
			return 15 & ~(CASTLE_WHITE_KING | CASTLE_WHITE_QUEEN)
		7:
			return 15 & ~CASTLE_WHITE_KING
		56:
			return 15 & ~CASTLE_BLACK_QUEEN
		60:
			return 15 & ~(CASTLE_BLACK_KING | CASTLE_BLACK_QUEEN)
		63:
			return 15 & ~CASTLE_BLACK_KING
	return 15


func _add_pawn_moves(moves: PackedInt32Array, square: int, file: int, rank: int) -> void:
	var next_rank := rank + side
	if next_rank < 0 or next_rank > 7:
		return
	var is_promotion := next_rank == (7 if side == WHITE else 0)
	var ahead := next_rank * 8 + file
	if squares[ahead] == 0:
		_add_pawn_move(moves, square, ahead, is_promotion, FLAG_NONE)
		if rank == (1 if side == WHITE else 6) and squares[ahead + 8 * side] == 0:
			moves.push_back(create_move(square, ahead + 8 * side, 0, FLAG_DOUBLE))
	for step: int in [-1, 1]:
		var f := file + step
		if f < 0 or f > 7:
			continue
		var to := next_rank * 8 + f
		if squares[to] * side < 0:
			_add_pawn_move(moves, square, to, is_promotion, FLAG_NONE)
		elif to == en_passant:
			moves.push_back(create_move(square, to, 0, FLAG_EN_PASSANT))


func _add_pawn_move(moves: PackedInt32Array, from: int, to: int, is_promotion: bool, flag: int) -> void:
	if not is_promotion:
		moves.push_back(create_move(from, to, 0, flag))
		return
	for kind in PROMOTIONS:
		moves.push_back(create_move(from, to, kind, flag))


func _add_steps(moves: PackedInt32Array, square: int, file: int, rank: int, steps: PackedInt32Array) -> void:
	for index in steps.size() >> 1:
		var f := file + steps[index * 2]
		var r := rank + steps[index * 2 + 1]
		if f >= 0 and f < 8 and r >= 0 and r < 8 and squares[r * 8 + f] * side <= 0:
			moves.push_back(create_move(square, r * 8 + f))


func _add_slides(moves: PackedInt32Array, square: int, file: int, rank: int, steps: PackedInt32Array) -> void:
	for index in steps.size() >> 1:
		var step_file := steps[index * 2]
		var step_rank := steps[index * 2 + 1]
		var f := file + step_file
		var r := rank + step_rank
		while f >= 0 and f < 8 and r >= 0 and r < 8:
			var target := squares[r * 8 + f] * side
			if target <= 0:
				moves.push_back(create_move(square, r * 8 + f))
			if target != 0:
				break
			f += step_file
			r += step_rank


## The king may not be in check, pass an attacked square or land on one, and the squares in between are empty.
func _add_castling(moves: PackedInt32Array, square: int) -> void:
	var home := 4 if side == WHITE else 60
	var king_side := CASTLE_WHITE_KING if side == WHITE else CASTLE_BLACK_KING
	var queen_side := CASTLE_WHITE_QUEEN if side == WHITE else CASTLE_BLACK_QUEEN
	if square != home or castling & (king_side | queen_side) == 0 or is_attacked(home, -side):
		return
	var rook := ROOK * side
	if castling & king_side != 0 and squares[home + 3] == rook and squares[home + 1] == 0 and squares[home + 2] == 0 \
			and not is_attacked(home + 1, -side) and not is_attacked(home + 2, -side):
		moves.push_back(create_move(home, home + 2, 0, FLAG_CASTLE))
	if castling & queen_side != 0 and squares[home - 4] == rook and squares[home - 1] == 0 and squares[home - 2] == 0 \
			and squares[home - 3] == 0 and not is_attacked(home - 1, -side) and not is_attacked(home - 2, -side):
		moves.push_back(create_move(home, home - 2, 0, FLAG_CASTLE))
