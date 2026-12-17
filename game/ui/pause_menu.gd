class_name PauseMenu
extends CanvasLayer
## Esc pauses the game: go on, start again or quit.

signal new_game_requested
signal quit_requested

var _is_sure: bool = false

@onready var _resume: Button = %Resume
@onready var _new_game: Button = %NewGame
@onready var _quit: Button = %Quit


func _ready() -> void:
	hide()
	_resume.pressed.connect(close)
	_new_game.pressed.connect(_on_new_game_pressed)
	_quit.pressed.connect(func() -> void: quit_requested.emit())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()


func open() -> void:
	_is_sure = false
	_new_game.text = "MENU_NEW_GAME"
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_new_game_pressed() -> void:
	if not _is_sure:
		_is_sure = true
		_new_game.text = "MENU_NEW_GAME_SURE"
		return
	get_tree().paused = false
	new_game_requested.emit()
