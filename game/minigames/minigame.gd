class_name Minigame
extends Control
## Base of a small game that is shown over the world, such as fitting a scooter part or checking wristbands.
## A game lives in res://minigames/games/<id>.gd, extends this class and needs no scene: it builds or draws itself.
## It gets `begin(params)` once, plays, and calls `end(won)` exactly once. The host takes it away after that.
## Escape (ui_cancel) ends it as lost, the host handles that.

signal finished(won: bool)

## Folder of the games. The id of a game is its file name without ".gd".
const GAMES_DIR: String = "res://minigames/games/"

## Seconds the game had, for tests and the result text.
var elapsed: float = 0.0
var is_over: bool = false
var params: Dictionary = {}


static func get_path_for(id: StringName) -> String:
	return GAMES_DIR + str(id) + ".gd"


static func exists(id: StringName) -> bool:
	return ResourceLoader.exists(get_path_for(id))


## A new game by id, or null when there is none.
static func create(id: StringName) -> Minigame:
	if not exists(id):
		return null
	var game := (load(get_path_for(id)) as GDScript).new() as Minigame
	game.name = str(id).to_pascal_case()
	return game


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Called once by the host before the game enters the tree. params come from the mission step ("params").
func begin(game_params: Dictionary) -> void:
	params = game_params


func _process(delta: float) -> void:
	if is_over:
		return
	elapsed += delta
	update_game(delta)
	queue_redraw()


## Override: one frame of the game.
func update_game(_delta: float) -> void:
	pass


## Ends the game. Only the first call counts.
func end(won: bool) -> void:
	if is_over:
		return
	is_over = true
	finished.emit(won)


## A number from params, or the default.
func get_number(key: String, default: float) -> float:
	return float(params.get(key, default))
