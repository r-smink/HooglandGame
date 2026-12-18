class_name MinigameHost
extends Node
## Opens small games over the world. A mission step with a field "minigame" gets one at its spot: the player walks
## to `at`, presses E, plays, and a win sends `EventBus.game_event("minigame_won", {"game": id})`. Pair it with an
## event step, for example:
## {"type": "event", "event": "minigame_won", "match": {"game": "scooter_plug"}, "minigame": "scooter_plug",
##  "at": "hero_scooter", "radius": 3, "params": {...}, "text": "Draai de bougie vast"}
## A lost game sends "minigame_lost" and may be tried again at once. Other systems call play() directly.

const GROUP: StringName = &"minigame_host"
const WON_EVENT: StringName = &"minigame_won"
const LOST_EVENT: StringName = &"minigame_lost"
const DEFAULT_RADIUS: float = 3.0
const PROMPT_KEY: String = "PROMPT_MINIGAME"
## Above the HUD, below the phone.
const LAYER: int = 40

var player: Player = null
var missions: Missions = null

var _layer: CanvasLayer = null
var _game: Minigame = null
var _game_id: StringName = &""
var _on_done: Callable = Callable()
var _player_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
var _is_prompting: bool = false


static func find(from: Node) -> MinigameHost:
	return from.get_tree().get_first_node_in_group(GROUP) as MinigameHost if from.is_inside_tree() else null


func setup(parts: GameParts) -> void:
	player = parts.player
	missions = parts.missions


func _ready() -> void:
	add_to_group(GROUP)
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	add_child(_layer)
	EventBus.mission_failed.connect(func(_id: StringName, _reason: String) -> void: close())


func is_playing() -> bool:
	return _game != null


## The id of the game that is open, empty when none.
func get_game_id() -> StringName:
	return _game_id


## Opens a game. on_done gets `won: bool`. Returns false when a game is already open or the id is unknown.
func play(id: StringName, params: Dictionary = {}, on_done: Callable = Callable()) -> bool:
	if _game != null:
		return false
	var game := Minigame.create(id)
	if game == null:
		return false
	_set_prompt(false)
	_game = game
	_game_id = id
	_on_done = on_done
	game.begin(params)
	game.finished.connect(_on_finished)
	_layer.add_child(game)
	if player != null:
		_player_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
	return true


## Takes the open game away without a result.
func close() -> void:
	if _game == null:
		return
	_game.queue_free()
	_game = null
	_game_id = &""
	_on_done = Callable()
	_release_player()


func _process(_delta: float) -> void:
	if _game != null:
		return
	var step := _get_minigame_step()
	var is_near := not step.is_empty() and _is_near(step)
	_set_prompt(is_near)
	if is_near and Input.is_action_just_pressed("interact"):
		play(StringName(str(step["minigame"])), step.get("params", {}))


func _unhandled_input(event: InputEvent) -> void:
	if _game != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_game.end(false)


## The running step when it wants a game, else empty.
func _get_minigame_step() -> Dictionary:
	if missions == null or missions.run == null or missions.is_talking():
		return {}
	var step := missions.run.get_step()
	return step if step.has("minigame") and step.has("at") else {}


func _is_near(step: Dictionary) -> bool:
	if player == null or player.is_driving() or not player.can_act():
		return false
	var at := WorldPoints.resolve(step["at"]).origin
	var flat := Vector2(player.global_position.x - at.x, player.global_position.z - at.z)
	return flat.length() <= float(step.get("radius", DEFAULT_RADIUS)) \
			and absf(player.global_position.y - at.y) < Missions.HEIGHT_TOLERANCE * 2.0


func _set_prompt(is_on: bool) -> void:
	if is_on == _is_prompting:
		return
	_is_prompting = is_on
	EventBus.interaction_prompt_changed.emit(PROMPT_KEY if is_on else "")


func _on_finished(won: bool) -> void:
	var id := _game_id
	var done := _on_done
	close()
	EventBus.game_event.emit(WON_EVENT if won else LOST_EVENT, {"game": str(id)})
	if not won:
		EventBus.message_requested.emit(tr("MINIGAME_AGAIN"))
	if done.is_valid():
		done.call(won)


func _release_player() -> void:
	if is_instance_valid(player) and player.process_mode == Node.PROCESS_MODE_DISABLED:
		player.process_mode = _player_mode
