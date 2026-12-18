class_name RickChess
extends Node
## The side quest with Rick and his chess board. Halfway through the missions he sends a message: come by, I have
## something for your phone, but first a game. Who beats him gets his apps (PhoneState app "rick"). Who loses can
## try again at once, and he plays a bit weaker every time. After the quest he is always up for a game for fun.
## When the hero is Rick himself, Esmee has the board and the apps.

signal game_started
## WIN, LOSS, DRAW or GAVE_UP of ChessBoard, seen from the hero.
signal game_ended(result: StringName)

const GROUP: StringName = &"rick_chess"
const DATA_PATH: String = "res://chess/data/rick_chess.json"
## GameState.extra[KEY] is {"invited": true, "level": 1, "games": 3, "wins": 1}.
const KEY: String = "rick_chess"
const APP: StringName = &"rick"
const FLAG: StringName = &"rick_chess_won"
const INVITE_TAG: String = "rick_chess_invite"
## Sent through EventBus.game_event. The hero won a game: {"opponent", "first"}. `first` is the win of the quest.
const EVENT_WON: StringName = &"chess_won"
## A game is over: {"opponent", "result"}.
const EVENT_PLAYED: StringName = &"chess_played"
const BLIP: StringName = &"rick_chess"
const RICK: StringName = &"rick"
## Who has the board when the hero is Rick: she lives in the same house.
const STAND_IN: StringName = &"esmee"
const BLIP_SECONDS: float = 1.0
const MINUTES_PER_DAY: float = 1440.0

## Any of these can be null in a test.
var player: Player = null
var missions: Missions = null
var people: PeopleManager = null
var homes: HomeManager = null
var data: Dictionary = load_data()
var board: ChessBoard = null

var _book: MissionBook = null
var _is_fun_game: bool = false
## After a game that was not won, the next talk is for a mission that waits, if there is one.
var _is_mission_next: bool = false
var _last_talk_msec: int = -1
var _blip_left: float = 0.0


static func load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("Not a chess file: " + DATA_PATH)
	return {}


## The quest in the tree of a node, or null when there is none.
static func find(from: Node) -> RickChess:
	return from.get_tree().get_first_node_in_group(GROUP) as RickChess if from.is_inside_tree() else null


## Who sends the message and plays against the hero.
static func get_opponent() -> StringName:
	return STAND_IN if Cast.get_hero() == RICK else RICK


static func is_invited() -> bool:
	return _get_state().get("invited") == true or PhoneState.has_message(INVITE_TAG)


## True when the hero has beaten the opponent and has the apps.
static func is_won() -> bool:
	return GameState.has_flag(FLAG)


## Called once, before the quest enters the tree.
func setup(parts: GameParts) -> void:
	player = parts.player
	missions = parts.missions
	people = parts.people
	homes = parts.homes


func _ready() -> void:
	add_to_group(GROUP)
	board = ChessBoard.new()
	board.name = "Board"
	board.finished.connect(finish_game)
	add_child(board)
	if missions != null:
		missions.talk_handlers.append(try_talk)
	EventBus.mission_finished.connect(_on_mission_finished)
	check_invite.call_deferred()


func _exit_tree() -> void:
	if missions != null:
		missions.talk_handlers.erase(try_talk)
	EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)


func _process(delta: float) -> void:
	_blip_left -= delta
	if _blip_left <= 0.0:
		_blip_left = BLIP_SECONDS
		_update_blip()


## Missions that still have to be finished before the message comes: the same count as for the bay at Roy's.
func get_missions_left() -> int:
	if _book == null:
		_book = MissionBook.load_all()
	var done := 0
	for id in _book.by_id:
		if GameState.is_finished(id):
			done += 1
	return maxi(ceili(_book.by_id.size() * float(data.get("invite_share", 0.5))) - done, 0)


## Sends the message when it is time and it was not sent before. Returns true when it was sent now.
func check_invite() -> bool:
	if is_won() or is_invited() or get_missions_left() > 0:
		return false
	_get_state()["invited"] = true
	PhoneState.receive(get_opponent(), _get_text(str(_get_lines_of("invite"))), INVITE_TAG)
	_update_blip()
	return true


## How weak the opponent plays: 0 is the first game, a higher number is weaker.
func get_level_index() -> int:
	var levels: Array = data.get("levels", [])
	return clampi(int(_get_state().get("level", 0)), 0, maxi(levels.size() - 1, 0))


## The way the opponent plays now, see ChessComputer.set_level().
func get_level() -> Dictionary:
	var levels: Array = data.get("levels", [])
	return levels[get_level_index()] if not levels.is_empty() else {}


func is_playing() -> bool:
	return board != null and board.is_open()


## The hero talks to somebody. Returns true when that started a game of chess, false when the talk is for somebody
## else: a mission, or the usual chatter. Until the quest is won the game comes first. After it the opponent plays
## for fun with a hero who talks to him or her twice in a row.
func try_talk(person: StringName) -> bool:
	if person != get_opponent() or is_playing() or not (is_invited() or is_won()):
		return false
	if missions != null and (missions.run != null or missions.is_talking()):
		return false
	if player != null and (player.is_driving() or not player.can_act()):
		return false
	if not is_won():
		if _is_mission_next and _has_mission(person):
			_is_mission_next = false
			return false
		return _start(false)
	var now := Time.get_ticks_msec()
	var is_again := _last_talk_msec >= 0 and now - _last_talk_msec <= float(data.get("again_seconds", 25.0)) * 1000.0
	_last_talk_msec = now
	if not is_again:
		return false
	_last_talk_msec = -1
	return _start(true)


## Puts the board on screen. The talk before it is done by try_talk().
func start_game() -> void:
	if is_playing():
		return
	var opponent := get_opponent()
	var comments: Dictionary = {}
	var pools: Dictionary = _get_lines_of("comments", {})
	for kind: String in pools:
		var lines: Array = []
		for line: Variant in pools[kind]:
			lines.append(_get_text(str(line)))
		comments[kind] = lines
	board.open(_get_name(opponent), _get_name(Cast.BOONE), get_level(), comments, data)
	game_started.emit()


## A game is over. Called by the board. A first win gives the apps, anything else makes the opponent a bit weaker.
func finish_game(result: StringName) -> void:
	var state := _get_state()
	var opponent := get_opponent()
	var is_first := not is_won()
	var is_fun := _is_fun_game
	_is_fun_game = false
	state["games"] = int(state.get("games", 0)) + 1
	DayNight.advance(float(data.get("clock_minutes", 0.0)) * DayNight.SETTINGS.day_minutes * 60.0 / MINUTES_PER_DAY)
	EventBus.game_event.emit(EVENT_PLAYED, {"opponent": String(opponent), "result": String(result)})
	var then := Callable()
	if result == ChessBoard.WIN:
		state["wins"] = int(state.get("wins", 0)) + 1
		if is_first:
			# At once, not after the talk: a talk can be cut short.
			GameState.set_flag(FLAG)
			PhoneState.install_app(APP)
			GameState.earn(float(data.get("reward_euros", 0.0)), tr("CHESS_REWARD"))
			then = func() -> void: EventBus.message_requested.emit(tr("CHESS_APPS"))
		else:
			# For fun he tries a bit harder against somebody who keeps winning.
			state["level"] = maxi(get_level_index() - 1, 0)
		EventBus.game_event.emit(EVENT_WON, {"opponent": String(opponent), "first": is_first})
	else:
		state["level"] = get_level_index() + 1
		_is_mission_next = true
	_update_blip()
	_say(_get_lines_of(("fun_" if is_fun else "") + String(result), []), then)
	game_ended.emit(result)


func _start(is_fun: bool) -> bool:
	var kind := "fun_start" if is_fun else ("again" if int(_get_state().get("games", 0)) > 0 else "start")
	if not _say(_get_lines_of(kind, []), start_game):
		return false
	_is_fun_game = is_fun
	return true


## Returns false when the lines could not start.
func _say(lines: Array, then: Callable = Callable()) -> bool:
	if missions != null and not lines.is_empty():
		return missions.say_lines(lines, then)
	if then.is_valid():
		# Without subtitles there is nothing to wait for.
		then.call()
	return true


## A part of the data of who plays against the hero.
func _get_lines_of(part: String, default: Variant = "") -> Variant:
	var opponents: Dictionary = data.get("opponents", {})
	var own: Dictionary = opponents.get(String(get_opponent()), {})
	return own.get(part, default)


## A text with the names of who plays which role.
func _get_text(text: String) -> String:
	return missions.get_text(text) if missions != null and missions.people != null else text


func _get_name(role: StringName) -> String:
	var shown := people.get_display_name(role) if people != null else ""
	return shown if not shown.is_empty() else String(role).capitalize()


func _has_mission(person: StringName) -> bool:
	if missions == null or missions.book == null:
		return false
	for mission in missions.book.get_available():
		if StringName(str(mission["start"].get("person", ""))) == person:
			return true
	return false


## A blip on the door of the opponent from the message until the win.
func _update_blip() -> void:
	var at := Vector3.INF
	if is_invited() and not is_won():
		var household := StringName(str(data.get("household", "")))
		at = homes.get_entrance(household) if homes != null else WorldPoints.resolve("door_" + String(household)).origin
	EventBus.blip_changed.emit(BLIP, at, Color(str(data.get("blip_color", "ffffff"))))


func _on_mission_finished(_id: StringName) -> void:
	check_invite.call_deferred()


static func _get_state() -> Dictionary:
	if not GameState.extra.get(KEY) is Dictionary:
		GameState.extra[KEY] = {}
	return GameState.extra[KEY]
