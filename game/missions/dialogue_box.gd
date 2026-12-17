class_name DialogueBox
extends PanelContainer
## Subtitles with the name of the speaker. Lines go on by themselves, E skips.

signal line_shown(who: String, text: String)

const BASE_SECONDS: float = 1.6
const SECONDS_PER_CHARACTER: float = 0.055

var _lines: Array = []
var _on_done: Callable = Callable()
var _seconds_left: float = 0.0

@onready var _who: Label = %Who
@onready var _text: Label = %Text


func _ready() -> void:
	hide()


## Replaces the current dialogue. The callable runs after the last line.
func say(lines: Array, on_done: Callable) -> void:
	_lines = lines.duplicate()
	_on_done = on_done
	_next()


func clear() -> void:
	_lines.clear()
	_on_done = Callable()
	hide()


func _process(delta: float) -> void:
	if visible:
		_seconds_left -= delta
		if _seconds_left <= 0.0:
			_next()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_next()


func _next() -> void:
	if _lines.is_empty():
		var done := _on_done
		clear()
		if done.is_valid():
			done.call()
		return
	var line: Dictionary = _lines.pop_front()
	_who.text = str(line["who"])
	_text.text = str(line["text"])
	_seconds_left = BASE_SECONDS + _text.text.length() * SECONDS_PER_CHARACTER
	show()
	line_shown.emit(_who.text, _text.text)
