extends GutTest
## Chess: the rules, the end of a game, the computer and the board on screen.

const KIWIPETE: String = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1"
const CASTLES: String = "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"
const MATE_IN_ONE_WHITE: String = "6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1"
const MATE_IN_ONE_BLACK: String = "1k5r/8/8/8/8/8/PPP5/1K6 b - - 0 1"
const PROMOTION: String = "8/P6k/8/8/8/8/8/K7 w - - 0 1"


## A move of a game by the names of its squares, "e2e4". Returns -1 when it is not legal.
func _find(game: ChessGame, text: String, promotion: int = 0) -> int:
	for move in game.get_legal_moves():
		if ChessPosition.get_from(move) == ChessPosition.get_square(text.substr(0, 2)) \
				and ChessPosition.get_to(move) == ChessPosition.get_square(text.substr(2, 2)) \
				and ChessPosition.get_promotion(move) == promotion:
			return move
	return -1


func _play(game: ChessGame, moves: String) -> void:
	for text in moves.split(" ", false):
		assert_true(game.play(_find(game, text)), "%s is legal" % text)


# --- Rules -----------------------------------------------------------------------------------

func test_perft_from_the_start() -> void:
	var position := ChessPosition.from_fen()
	assert_eq(position.perft(1), 20)
	assert_eq(position.perft(2), 400)
	assert_eq(position.perft(3), 8902)


func test_perft_of_kiwipete() -> void:
	var position := ChessPosition.from_fen(KIWIPETE)
	assert_eq(position.perft(1), 48)
	assert_eq(position.perft(2), 2039)


func test_square_names() -> void:
	assert_eq(ChessPosition.get_square("a1"), 0)
	assert_eq(ChessPosition.get_square("e2"), 12)
	assert_eq(ChessPosition.get_square("h8"), 63)
	assert_eq(ChessPosition.get_square("z9"), -1)
	assert_eq(ChessPosition.get_square_name(28), "e4")


func test_a_move_can_be_taken_back() -> void:
	var position := ChessPosition.from_fen(KIWIPETE)
	var squares := position.squares.duplicate()
	var key := position.get_key()
	for move in position.get_legal_moves():
		position.make(move)
		position.undo()
		assert_eq(position.squares, squares)
		assert_eq(position.get_key(), key)
	assert_eq(position.get_king(ChessPosition.WHITE), ChessPosition.get_square("e1"))
	assert_eq(position.fullmove, 1)


func test_checkmate() -> void:
	var game := ChessGame.new()
	_play(game, "f2f3 e7e5 g2g4 d8h4")
	assert_eq(game.get_state(), ChessGame.CHECKMATE)
	assert_true(game.is_over())
	assert_eq(game.get_winner(), ChessPosition.BLACK)
	assert_true(game.get_legal_moves().is_empty())
	assert_false(game.play(0), "No move after the end")
	# Taking the mate back lets the game go on.
	assert_true(game.undo())
	assert_eq(game.get_state(), ChessGame.PLAYING)


func test_check_must_be_answered() -> void:
	var game := ChessGame.new()
	_play(game, "e2e4 f7f6 d1h5")
	assert_true(game.is_check())
	assert_eq(game.get_state(), ChessGame.PLAYING)
	assert_eq(game.get_legal_moves().size(), 1, "Only the pawn can step in between")
	assert_ne(_find(game, "g7g6"), -1)


func test_stalemate() -> void:
	var game := ChessGame.new("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
	assert_eq(game.get_state(), ChessGame.STALEMATE)
	assert_eq(game.get_winner(), 0)
	assert_false(game.is_check())


func test_castling_moves_the_rook() -> void:
	var game := ChessGame.new(CASTLES)
	_play(game, "e1g1 e8c8")
	var squares := game.position.squares
	assert_eq(squares[ChessPosition.get_square("g1")], ChessPosition.KING)
	assert_eq(squares[ChessPosition.get_square("f1")], ChessPosition.ROOK)
	assert_eq(squares[ChessPosition.get_square("h1")], 0)
	assert_eq(squares[ChessPosition.get_square("c8")], -ChessPosition.KING)
	assert_eq(squares[ChessPosition.get_square("d8")], -ChessPosition.ROOK)
	assert_eq(squares[ChessPosition.get_square("a8")], 0)
	assert_eq(game.position.castling, 0)


func test_castling_right_is_lost_after_a_rook_move() -> void:
	var game := ChessGame.new(CASTLES)
	_play(game, "h1h2 a8a7 h2h1 a7a8")
	assert_eq(_find(game, "e1g1"), -1, "The rook on h1 has moved")
	assert_ne(_find(game, "e1c1"), -1, "The other side is still fine")
	_play(game, "a1b1")
	assert_eq(_find(game, "e8c8"), -1, "The rook on a8 has moved")
	assert_ne(_find(game, "e8g8"), -1)


func test_castling_right_is_lost_after_a_king_move() -> void:
	var game := ChessGame.new(CASTLES)
	_play(game, "e1e2 e8e7 e2e1 e7e8")
	assert_eq(_find(game, "e1g1"), -1)
	assert_eq(_find(game, "e1c1"), -1)
	assert_eq(_find(game, "e8g8"), -1)
	assert_eq(_find(game, "e8c8"), -1)
	assert_eq(game.position.castling, 0)


func test_castling_right_is_lost_when_the_rook_is_taken() -> void:
	var game := ChessGame.new("r3k2r/8/8/8/8/8/6b1/R3K2R b KQkq - 0 1")
	_play(game, "g2h1")
	assert_eq(_find(game, "e1g1"), -1)
	assert_ne(_find(game, "e1c1"), -1)


func test_no_castling_out_of_or_through_check() -> void:
	var through := ChessGame.new("r3k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1")
	assert_eq(_find(through, "e1g1"), -1, "f1 is attacked")
	assert_ne(_find(through, "e1c1"), -1)
	var out_of := ChessGame.new("r3k2r/8/8/8/8/4r3/8/R3K2R w KQkq - 0 1")
	assert_eq(_find(out_of, "e1g1"), -1)
	assert_eq(_find(out_of, "e1c1"), -1)
	var blocked := ChessGame.new("r3k2r/8/8/8/8/8/8/RN2K1NR w KQkq - 0 1")
	assert_eq(_find(blocked, "e1g1"), -1)
	assert_eq(_find(blocked, "e1c1"), -1)


func test_en_passant() -> void:
	var game := ChessGame.new()
	_play(game, "e2e4 a7a6 e4e5 d7d5")
	var move := _find(game, "e5d6")
	assert_ne(move, -1)
	assert_eq(ChessPosition.get_flag(move), ChessPosition.FLAG_EN_PASSANT)
	assert_true(game.play(move))
	assert_eq(game.position.squares[ChessPosition.get_square("d5")], 0, "The pawn that jumped is gone")
	assert_eq(game.position.squares[ChessPosition.get_square("d6")], ChessPosition.PAWN)
	assert_eq(game.get_lost_pieces(ChessPosition.BLACK), PackedInt32Array([-ChessPosition.PAWN]))
	game.undo()
	assert_eq(game.position.squares[ChessPosition.get_square("d5")], -ChessPosition.PAWN)
	assert_eq(game.position.squares[ChessPosition.get_square("e5")], ChessPosition.PAWN)


func test_en_passant_only_right_after_the_jump() -> void:
	var game := ChessGame.new()
	_play(game, "e2e4 a7a6 e4e5 d7d5 h2h3 h7h6")
	assert_eq(_find(game, "e5d6"), -1)


func test_promotion() -> void:
	var game := ChessGame.new(PROMOTION)
	assert_eq(game.get_moves_from(ChessPosition.get_square("a7")).size(), 4, "Queen, rook, bishop or knight")
	assert_true(game.play(_find(game, "a7a8", ChessPosition.QUEEN)))
	assert_eq(game.position.squares[ChessPosition.get_square("a8")], ChessPosition.QUEEN)
	assert_eq(game.position.squares[ChessPosition.get_square("a7")], 0)
	game.undo()
	assert_eq(game.position.squares[ChessPosition.get_square("a7")], ChessPosition.PAWN)
	assert_true(game.play(_find(game, "a7a8", ChessPosition.KNIGHT)))
	assert_eq(game.position.squares[ChessPosition.get_square("a8")], ChessPosition.KNIGHT)


func test_draw_by_repetition() -> void:
	var game := ChessGame.new()
	_play(game, "g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1")
	assert_eq(game.get_state(), ChessGame.PLAYING)
	_play(game, "f6g8")
	assert_eq(game.get_state(), ChessGame.REPETITION)
	assert_eq(game.get_winner(), 0)


func test_draw_by_fifty_moves() -> void:
	var game := ChessGame.new("8/8/8/8/8/k7/8/K6R w - - 99 80")
	assert_eq(game.get_state(), ChessGame.PLAYING)
	_play(game, "h1h2")
	assert_eq(game.get_state(), ChessGame.FIFTY_MOVES)


func test_draw_without_pieces() -> void:
	assert_eq(ChessGame.new("8/8/8/8/8/k7/8/K7 w - - 0 1").get_state(), ChessGame.MATERIAL)
	assert_eq(ChessGame.new("8/8/8/8/8/k7/8/K5N1 w - - 0 1").get_state(), ChessGame.MATERIAL)
	assert_eq(ChessGame.new("8/8/8/8/8/k7/7P/K7 w - - 0 1").get_state(), ChessGame.PLAYING)


func test_giving_up() -> void:
	var game := ChessGame.new()
	game.resign(ChessPosition.WHITE)
	assert_eq(game.get_state(), ChessGame.RESIGNED)
	assert_eq(game.get_winner(), ChessPosition.BLACK)


# --- Computer --------------------------------------------------------------------------------

func test_computer_always_plays_a_legal_move() -> void:
	var game := ChessGame.new()
	var computer := ChessComputer.new()
	computer.rng.seed = 7
	computer.set_level({"depth": 1, "mistake_chance": 0.5, "mistake_margin": 300, "blunder_chance": 0.3})
	var count := 0
	while not game.is_over() and count < 60:
		# Now and then it looks further ahead.
		computer.depth = 2 if count % 12 == 0 else 1
		var move := computer.choose(game.position)
		assert_true(game.get_legal_moves().has(move), "Move %d is legal" % count)
		if not game.play(move):
			break
		count += 1
	assert_gt(count, 10)


func test_computer_finds_mate_in_one() -> void:
	for depth: int in [1, 2]:
		var computer := ChessComputer.new()
		# Also somebody who plays badly does not miss a mate.
		computer.set_level({"depth": depth, "mistake_chance": 1.0, "blunder_chance": 1.0})
		var white := ChessGame.new(MATE_IN_ONE_WHITE)
		assert_true(white.play(computer.choose(white.position)))
		assert_eq(white.get_state(), ChessGame.CHECKMATE, "White at depth %d" % depth)
		var black := ChessGame.new(MATE_IN_ONE_BLACK)
		assert_true(black.play(computer.choose(black.position)))
		assert_eq(black.get_state(), ChessGame.CHECKMATE, "Black at depth %d" % depth)
		assert_eq(black.get_winner(), ChessPosition.BLACK)


func test_computer_takes_a_free_queen() -> void:
	var computer := ChessComputer.new()
	computer.set_level({"depth": 2, "mistake_chance": 0.0, "blunder_chance": 0.0})
	var game := ChessGame.new("4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 1")
	assert_eq(computer.choose(game.position), _find(game, "e4d5"))


func test_computer_has_no_move_when_the_game_is_over() -> void:
	var computer := ChessComputer.new()
	assert_eq(computer.choose(ChessPosition.from_fen("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")), -1)


func test_computer_thinks_in_steps() -> void:
	var game := ChessGame.new()
	var computer := ChessComputer.new()
	computer.set_level({"depth": 2})
	computer.begin(game.position)
	assert_false(computer.is_done())
	assert_eq(computer.get_move(), -1)
	var steps := 0
	while not computer.step(0.0):
		steps += 1
	assert_eq(steps, 19, "One of the 20 moves per step")
	assert_true(computer.is_done())
	assert_true(game.get_legal_moves().has(computer.get_move()))
	assert_eq(game.position.get_key(), ChessGame.new().position.get_key(), "The position of the game is not touched")


func test_score_counts_the_pieces() -> void:
	assert_eq(ChessComputer.evaluate(ChessPosition.from_fen()), 0)
	assert_eq(ChessComputer.get_balance(ChessPosition.from_fen("4k3/8/8/8/8/8/8/Q3K3 w - - 0 1")), 900)
	assert_lt(ChessComputer.evaluate(ChessPosition.from_fen("r3k3/8/8/8/8/8/8/4K3 w - - 0 1")), -400)


# --- Board -----------------------------------------------------------------------------------

func _open_board(fen: String = "") -> ChessBoard:
	var board := ChessBoard.new()
	board.pauses_game = false
	board.rng.seed = 3
	add_child_autofree(board)
	board.open("Rick", "Boone", {"depth": 1}, {"opening": ["Kom maar op!"], "undo": ["Doe maar over."]},
			{"think_seconds": [0.0, 0.0], "undos": 2, "search_budget_msec": 50.0})
	if not fen.is_empty():
		board.game = ChessGame.new(fen)
	return board


func test_board_plays_a_move_and_the_computer_answers() -> void:
	var board := _open_board()
	watch_signals(board)
	assert_true(board.is_open())
	assert_eq(board.get_comment(), "Kom maar op!")
	board.press_square(ChessPosition.get_square("e2"))
	board.press_square(ChessPosition.get_square("e4"))
	assert_eq(board.game.moves.size(), 1)
	assert_true(board.is_thinking())
	board.press_square(ChessPosition.get_square("d2"))
	assert_eq(board.game.moves.size(), 1, "Not while the other side thinks")
	await wait_until(func() -> bool: return not board.is_thinking(), 5.0)
	assert_eq(board.game.moves.size(), 2)
	assert_eq(board.game.position.side, ChessPosition.WHITE)
	assert_signal_emit_count(board, "moved", 2)


func test_board_refuses_a_move_that_is_not_legal() -> void:
	var board := _open_board()
	board.press_square(ChessPosition.get_square("e2"))
	board.press_square(ChessPosition.get_square("e5"))
	assert_eq(board.game.moves.size(), 0)
	board.press_square(ChessPosition.get_square("e7"))
	assert_eq(board.game.moves.size(), 0, "Not a piece of the hero")


func test_board_takes_a_move_pair_back() -> void:
	var board := _open_board()
	assert_false(board.take_back(), "Nothing to take back")
	board.press_square(ChessPosition.get_square("e2"))
	board.press_square(ChessPosition.get_square("e4"))
	assert_false(board.take_back(), "Not while the other side thinks")
	await wait_until(func() -> bool: return not board.is_thinking(), 5.0)
	assert_true(board.take_back())
	assert_eq(board.game.moves.size(), 0)
	assert_eq(board.get_undos_left(), 1)
	assert_eq(board.get_comment(), "Doe maar over.")
	assert_eq(board.game.position.get_key(), ChessGame.new().position.get_key())


func test_board_lets_the_hero_choose_a_piece() -> void:
	var board := _open_board(PROMOTION)
	board.press_square(ChessPosition.get_square("a7"))
	board.press_square(ChessPosition.get_square("a8"))
	assert_eq(board.game.moves.size(), 0, "First the choice")
	board.choose_promotion(ChessPosition.ROOK)
	assert_eq(board.game.moves.size(), 1)
	assert_eq(board.game.position.squares[ChessPosition.get_square("a8")], ChessPosition.ROOK)


func test_board_tells_a_win() -> void:
	var board := _open_board(MATE_IN_ONE_WHITE)
	watch_signals(board)
	board.press_square(ChessPosition.get_square("a1"))
	board.press_square(ChessPosition.get_square("a8"))
	assert_eq(board.get_result(), ChessBoard.WIN)
	assert_false(board.is_thinking())
	assert_true(board.is_open(), "The result stays on screen")
	board.close()
	assert_false(board.is_open())
	assert_signal_emitted_with_parameters(board, "finished", [ChessBoard.WIN])


func test_board_tells_a_loss_and_a_mate_can_be_taken_back() -> void:
	# After the pawn move, black mates with the rook on h1.
	var board := _open_board("1k5r/8/8/8/8/8/PPP3P1/1K6 w - - 0 1")
	board.computer.set_level({"depth": 2})
	board.press_square(ChessPosition.get_square("g2"))
	board.press_square(ChessPosition.get_square("g3"))
	await wait_until(func() -> bool: return not board.is_thinking(), 5.0)
	assert_eq(board.get_result(), ChessBoard.LOSS)
	assert_true(board.take_back())
	assert_eq(board.get_result(), &"")
	assert_eq(board.game.moves.size(), 0)


func test_board_giving_up() -> void:
	var board := _open_board()
	watch_signals(board)
	board.give_up()
	assert_eq(board.get_result(), ChessBoard.GAVE_UP)
	board.close()
	assert_signal_emitted_with_parameters(board, "finished", [ChessBoard.GAVE_UP])


func test_closing_a_running_game_counts_as_giving_up() -> void:
	var board := _open_board()
	watch_signals(board)
	board.close()
	assert_signal_emitted_with_parameters(board, "finished", [ChessBoard.GAVE_UP])


func test_board_draws_every_piece() -> void:
	var board := _open_board(KIWIPETE)
	await wait_process_frames(3)
	assert_true(board.is_open())
	pass_test("Drawn without errors")
