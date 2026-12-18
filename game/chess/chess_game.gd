class_name ChessGame
extends RefCounted
## One game of chess: the moves that were played, taking moves back, and how the game ended.

const PLAYING: StringName = &"playing"
const CHECKMATE: StringName = &"checkmate"
const STALEMATE: StringName = &"stalemate"
## The same position for the third time.
const REPETITION: StringName = &"repetition"
## 50 moves of both sides without a capture or a pawn move.
const FIFTY_MOVES: StringName = &"fifty_moves"
## Nobody has enough pieces left to give mate.
const MATERIAL: StringName = &"material"
const RESIGNED: StringName = &"resigned"
const FIFTY_MOVES_HALFMOVES: int = 100
const REPEATS_FOR_DRAW: int = 3

var position: ChessPosition = null
## Every move that was played, oldest first.
var moves: PackedInt32Array = []
## The piece that each move took off the board, 0 for none.
var taken: PackedInt32Array = []

var _keys: PackedInt64Array = []
var _legal: PackedInt32Array = []
var _state: StringName = PLAYING
var _resigned: int = 0


func _init(fen: String = ChessPosition.START_FEN) -> void:
	position = ChessPosition.from_fen(fen)
	_keys.push_back(position.get_key())
	_update()


func get_state() -> StringName:
	return _state


func is_over() -> bool:
	return _state != PLAYING


## ChessPosition.WHITE or BLACK, or 0 for a draw or a game that is still going.
func get_winner() -> int:
	if _state == CHECKMATE:
		return -position.side
	if _state == RESIGNED:
		return -_resigned
	return 0


func get_legal_moves() -> PackedInt32Array:
	return _legal


## The legal moves of the piece on a square.
func get_moves_from(square: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for move in _legal:
		if ChessPosition.get_from(move) == square:
			found.push_back(move)
	return found


func is_check() -> bool:
	return position.is_in_check()


## The last move, or -1 before the first one.
func get_last_move() -> int:
	return moves[-1] if not moves.is_empty() else -1


## The pieces of a side that were taken, in the order in which they left the board.
func get_lost_pieces(side: int) -> PackedInt32Array:
	var lost := PackedInt32Array()
	for piece in taken:
		if piece * side > 0:
			lost.push_back(piece)
	return lost


## Plays a legal move. Returns false, and changes nothing, for any other move or when the game is over.
func play(move: int) -> bool:
	if is_over() or not _legal.has(move):
		return false
	taken.push_back(position.get_captured(move))
	position.make(move)
	moves.push_back(move)
	_keys.push_back(position.get_key())
	_update()
	return true


## Takes back the last move, also a move that ended the game. Returns false when there is none.
func undo() -> bool:
	if moves.is_empty():
		return false
	position.undo()
	moves.remove_at(moves.size() - 1)
	taken.remove_at(taken.size() - 1)
	_keys.remove_at(_keys.size() - 1)
	_resigned = 0
	_update()
	return true


## A side gives up.
func resign(side: int) -> void:
	if not is_over():
		_resigned = side
		_state = RESIGNED


func _update() -> void:
	_legal = position.get_legal_moves()
	if _resigned != 0:
		_state = RESIGNED
	elif _legal.is_empty():
		_state = CHECKMATE if position.is_in_check() else STALEMATE
	elif position.halfmove >= FIFTY_MOVES_HALFMOVES:
		_state = FIFTY_MOVES
	elif _keys.count(_keys[-1]) >= REPEATS_FOR_DRAW:
		_state = REPETITION
	elif _is_bare():
		_state = MATERIAL
	else:
		_state = PLAYING


## Two kings, with at most one knight or bishop.
func _is_bare() -> bool:
	var minors := 0
	for piece in position.squares:
		var kind := absi(piece)
		if kind == ChessPosition.PAWN or kind == ChessPosition.ROOK or kind == ChessPosition.QUEEN:
			return false
		if kind == ChessPosition.KNIGHT or kind == ChessPosition.BISHOP:
			minors += 1
	return minors <= 1
