extends GutTest
## The side quest with Rick: the message halfway, the game of chess, the apps for the winner.

const RICK: StringName = &"rick"
const ESMEE: StringName = &"esmee"

var _root: Node3D
var _player: Player
var _homes: HomeManager
var _people: PeopleManager
var _missions: Missions
var _quest: RickChess
## Every line that was on screen: [who, text].
var _shown: Array[Array] = []
var _events: Array[Array] = []
var _blips: Array[Vector3] = []


func before_each() -> void:
	GameState.reset()
	DayNight.set_hour(10.0)
	_shown.clear()
	_events.clear()
	_blips.clear()
	_root = Node3D.new()
	add_child_autofree(_root)
	var camera: FollowCamera = load("res://player/follow_camera.tscn").instantiate()
	_root.add_child(camera)
	_player = load("res://player/player.tscn").instantiate()
	_player.camera = camera
	_root.add_child(_player)
	camera.follow_player(_player)
	_homes = load("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	_root.add_child(_homes)
	# Without a player nobody is put in the world, the names and lines are all that is needed.
	_people = load("res://people/people_manager.tscn").instantiate()
	_root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = _player
	_missions.homes = _homes
	_missions.people = _people
	_root.add_child(_missions)
	_missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void: _shown.append([who, text]))
	_quest = RickChess.new()
	_quest.player = _player
	_quest.missions = _missions
	_quest.people = _people
	_quest.homes = _homes
	_root.add_child(_quest)
	_quest.board.pauses_game = false
	EventBus.game_event.connect(_on_game_event)
	EventBus.blip_changed.connect(_on_blip_changed)
	var ground := StaticBody3D.new()
	ground.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(3, 39.5, 5)
	_root.add_child(ground)
	_player.global_position = Vector3(3, 40.02, 5)
	await wait_physics_frames(3)


func after_each() -> void:
	EventBus.game_event.disconnect(_on_game_event)
	EventBus.blip_changed.disconnect(_on_blip_changed)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func after_all() -> void:
	GameState.reset()


func _on_game_event(event: StringName, data: Dictionary) -> void:
	_events.append([event, data])


func _on_blip_changed(id: StringName, at: Vector3, _color: Color) -> void:
	if id == RickChess.BLIP:
		_blips.append(at)


## Finishes this share of all missions, rounded up.
func _finish_missions(share: float) -> void:
	var ids := MissionBook.load_all().by_id.keys()
	for index in ceili(ids.size() * share):
		GameState.finished_missions[ids[index]] = true


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


## After a game the first talk is for a mission of his that waits, if there is one. The second is for chess again.
func _talk_for_game() -> bool:
	return _quest.try_talk(RICK) or _quest.try_talk(RICK)


func _count_events(event: StringName) -> int:
	return _events.filter(func(entry: Array) -> bool: return entry[0] == event).size()


func test_the_data_is_complete() -> void:
	var data := RickChess.load_data()
	assert_eq(float(data["invite_share"]), preload("res://garage/garage_data.tres").unlock_share, "The same halfway as at Roy's")
	assert_gt((data["levels"] as Array).size(), 1)
	for id: String in ["rick", "esmee"]:
		var own: Dictionary = data["opponents"][id]
		assert_false(str(own["invite"]).is_empty())
		for kind: String in ["start", "again", "win", "loss", "draw", "gave_up", "fun_start", "fun_win", "fun_loss",
				"fun_draw", "fun_gave_up"]:
			assert_false((own[kind] as Array).is_empty(), "%s has lines for %s" % [id, kind])
			for line: Dictionary in own[kind]:
				assert_true(str(line["who"]) in [id, "boone"], "%s %s" % [id, kind])
		for kind: String in ["opening", "takes", "loses_piece", "check", "in_check", "losing", "wins", "loses", "draw", "undo"]:
			assert_false((own["comments"][kind] as Array).is_empty(), "%s comments on %s" % [id, kind])
	var text := JSON.stringify(data)
	assert_false(text.contains("\u2013") or text.contains("\u2014"), "No long dashes")
	# Esmee talks to a hero who is Rick: his names would be swapped for those of Henk.
	var esmee := JSON.stringify(data["opponents"]["esmee"])
	assert_false(esmee.contains("Rick") or esmee.contains("Pagga"))


func test_every_key_has_a_dutch_text() -> void:
	var keys: Array[String] = ["CHESS_TITLE", "CHESS_YOUR_TURN", "CHESS_THINKING", "CHESS_CHECK", "CHESS_UNDO", "CHESS_GIVE_UP",
			"CHESS_GIVE_UP_SURE", "CHESS_PROMOTE", "CHESS_HELP", "CHESS_CONTINUE", "CHESS_CONTINUE_OR_UNDO", "CHESS_APPS",
			"CHESS_REWARD"]
	keys.append_array(ChessBoard.RESULT_KEYS.values())
	keys.append_array(ChessBoard.TITLE_KEYS.values())
	for key in keys:
		assert_ne(tr(key), key, key)


func test_no_message_before_halfway() -> void:
	assert_false(_quest.check_invite())
	_finish_missions(0.3)
	assert_gt(_quest.get_missions_left(), 0)
	assert_false(_quest.check_invite())
	assert_false(RickChess.is_invited())
	assert_false(PhoneState.has_message(RickChess.INVITE_TAG))
	assert_false(_quest.try_talk(RICK), "Nothing to play for yet")
	assert_false(_missions.is_talking())


func test_one_message_at_halfway() -> void:
	_finish_missions(0.5)
	assert_eq(_quest.get_missions_left(), 0)
	EventBus.mission_finished.emit(&"some_mission")
	await wait_process_frames(2)
	assert_true(RickChess.is_invited())
	assert_true(PhoneState.has_message(RickChess.INVITE_TAG))
	var thread := PhoneState.get_thread(RICK)
	assert_eq(thread.size(), 1)
	assert_string_contains(str(thread[0]["text"]), "schaken")
	assert_eq(_count_events(PhoneState.EVENT_MESSAGE), 1)
	EventBus.mission_finished.emit(&"another_mission")
	await wait_process_frames(2)
	assert_false(_quest.check_invite())
	assert_eq(PhoneState.get_thread(RICK).size(), 1, "Only once")
	assert_true(_blips[-1].is_finite(), "A blip on his door")
	assert_almost_eq(_blips[-1].distance_to(_homes.get_entrance(&"smink_koop")), 0.0, 0.01)


func test_talking_to_rick_starts_the_game() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	watch_signals(_quest)
	EventBus.person_talked.emit(RICK)
	assert_true(_missions.is_talking())
	assert_eq(_shown[0][0], "Pagga")
	assert_false(_quest.is_playing(), "First the talk")
	_skip_talk()
	assert_true(_quest.is_playing())
	assert_signal_emit_count(_quest, "game_started", 1)
	assert_false(_quest.try_talk(RICK), "Not during the game")
	assert_eq(_quest.board.computer.depth, int(_quest.data["levels"][0]["depth"]))
	_quest.board.give_up()
	_quest.board.close()
	assert_false(_quest.is_playing())
	assert_signal_emitted_with_parameters(_quest, "game_ended", [ChessBoard.GAVE_UP])
	assert_true(_missions.is_talking(), "He says something about it")
	_skip_talk()
	# The second time he greets with other words.
	_shown.clear()
	assert_true(_talk_for_game())
	assert_eq(_shown[0][1], str(_quest.data["opponents"]["rick"]["again"][0]["text"]))


func test_not_while_a_mission_runs() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	var mission: Dictionary = _missions.book.by_id.values()[-1]
	_missions.start_mission(mission)
	_skip_talk()
	assert_not_null(_missions.run)
	assert_false(_quest.try_talk(RICK))
	assert_false(_quest.is_playing())


func test_winning_gives_the_apps() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	var euros := GameState.get_euros()
	var hour := DayNight.get_hour()
	_quest.finish_game(ChessBoard.WIN)
	assert_true(PhoneState.has_app(RickChess.APP))
	assert_true(PhoneState.has_app(&"rick"))
	assert_true(GameState.has_flag(&"rick_chess_won"))
	assert_true(RickChess.is_won())
	assert_eq(_count_events(&"chess_won"), 1)
	assert_eq(_count_events(PhoneState.EVENT_APP), 1)
	assert_almost_eq(GameState.get_euros(), euros + float(_quest.data["reward_euros"]), 0.001)
	assert_gt(DayNight.get_hour(), hour, "The clock moved on")
	assert_eq(_quest.get_level_index(), 0)
	assert_false(_blips[-1].is_finite(), "The blip is gone")
	assert_true(_missions.is_talking())
	_skip_talk()
	assert_string_contains(_shown[1][1], "telefoon")
	assert_eq(_shown.size(), (_quest.data["opponents"]["rick"]["win"] as Array).size())
	# A second win gives nothing new.
	_quest.finish_game(ChessBoard.WIN)
	assert_eq(_count_events(PhoneState.EVENT_APP), 1)
	assert_almost_eq(GameState.get_euros(), euros + float(_quest.data["reward_euros"]), 0.001)


func test_losing_gives_nothing_and_makes_him_weaker() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	var levels: Array = _quest.data["levels"]
	var results: Array[StringName] = [ChessBoard.LOSS, ChessBoard.DRAW, ChessBoard.GAVE_UP]
	for index in results.size():
		_quest.finish_game(results[index])
		_skip_talk()
		assert_eq(_quest.get_level_index(), mini(index + 1, levels.size() - 1), String(results[index]))
	assert_false(PhoneState.has_app(RickChess.APP))
	assert_false(RickChess.is_won())
	assert_eq(_count_events(&"chess_won"), 0)
	assert_eq(_count_events(RickChess.EVENT_PLAYED), 3)
	assert_true(_blips[-1].is_finite(), "The blip stays")
	for index in levels.size() + 2:
		_quest.finish_game(ChessBoard.LOSS)
		_skip_talk()
	assert_eq(_quest.get_level_index(), levels.size() - 1, "Not weaker than the last level")
	assert_eq(_quest.get_level(), levels[-1])
	var first: Dictionary = levels[0]
	var last: Dictionary = levels[-1]
	assert_true(float(last["blunder_chance"]) > float(first["blunder_chance"]) and int(last["depth"]) <= int(first["depth"]))
	# The hero can try again at once.
	assert_true(_talk_for_game())


func test_after_the_quest_he_plays_for_fun() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	_quest.finish_game(ChessBoard.LOSS)
	_skip_talk()
	_quest.finish_game(ChessBoard.WIN)
	_skip_talk()
	assert_eq(_quest.get_level_index(), 1)
	assert_false(_quest.try_talk(RICK), "The first talk is for his missions and his chatter")
	assert_true(_quest.try_talk(RICK), "Twice in a row is a game")
	assert_eq(_shown[-1][1], str(_quest.data["opponents"]["rick"]["fun_start"][0]["text"]))
	_skip_talk()
	assert_true(_quest.is_playing())
	_quest.board.give_up()
	_quest.board.close()
	assert_eq(_shown[-1][1], str(_quest.data["opponents"]["rick"]["fun_gave_up"][0]["text"]))
	_skip_talk()
	assert_eq(_quest.get_level_index(), 2)
	# Somebody who keeps winning for fun gets a stronger opponent again.
	_quest.finish_game(ChessBoard.WIN)
	_skip_talk()
	assert_eq(_quest.get_level_index(), 1)
	assert_eq(_count_events(PhoneState.EVENT_APP), 1)


func test_somebody_else_is_left_alone() -> void:
	_finish_missions(0.5)
	_quest.check_invite()
	assert_false(_quest.try_talk(ESMEE))
	assert_false(_quest.try_talk(&"jurn"))


func test_esmee_plays_when_the_hero_is_rick() -> void:
	GameState.hero = RICK
	assert_eq(RickChess.get_opponent(), ESMEE)
	_finish_missions(0.5)
	assert_true(_quest.check_invite())
	assert_eq(PhoneState.get_thread(ESMEE).size(), 1)
	assert_eq(PhoneState.get_thread(RICK).size(), 0)
	assert_false(_quest.try_talk(RICK), "That is Henk at the door of the house")
	assert_true(_quest.try_talk(ESMEE))
	assert_eq(_shown[0][0], "Esmee")
	_skip_talk()
	assert_true(_quest.is_playing())
	_quest.board.close()
	_skip_talk()
	_quest.finish_game(ChessBoard.WIN)
	assert_true(PhoneState.has_app(RickChess.APP))
	assert_eq(_shown[-1][0], "Esmee")
