class_name MissionHud
extends CanvasLayer
## Goal, timer, dialogue, messages and the list of available missions.

const MESSAGE_SECONDS: float = 4.0
const RESULT_SECONDS: float = 4.0

var _message_left: float = 0.0
var _result_left: float = 0.0

@onready var dialogue: DialogueBox = %Dialogue
@onready var _goal: Label = %Goal
@onready var _timer: Label = %Timer
@onready var _work: ProgressBar = %Work
@onready var _message: Label = %Message
@onready var _result: Control = %Result
@onready var _result_title: Label = %ResultTitle
@onready var _result_text: Label = %ResultText
@onready var _log: Control = %Log
@onready var _log_text: Label = %LogText


func _ready() -> void:
	hide_goal()
	_message.hide()
	_result.hide()
	_log.hide()
	_work.hide()
	EventBus.message_requested.connect(_on_message_requested)


func _process(delta: float) -> void:
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_result_left -= delta
	_result.visible = _result_left > 0.0


func show_goal(run: MissionRun, text: String, distance: float) -> void:
	_goal.visible = not text.is_empty()
	_goal.text = text
	if is_finite(distance) and distance > 15.0:
		_goal.text += "  -  %d m" % roundi(distance)
	var seconds := minf(run.mission_seconds, run.race_seconds)
	_timer.visible = is_finite(seconds)
	if is_finite(seconds):
		var left := maxi(ceili(seconds), 0)
		_timer.text = "%d:%02d" % [floori(left / 60.0), left % 60]
		_timer.modulate = Color(1.0, 0.35, 0.3) if left <= 10 else Color.WHITE


func hide_goal() -> void:
	_goal.hide()
	_timer.hide()


func show_work(ratio: float) -> void:
	_work.visible = ratio > 0.0
	_work.value = ratio


func show_title(title: String) -> void:
	show_result(title, "")


func show_result(title: String, text: String) -> void:
	_result_title.text = title
	_result_text.text = text
	_result_text.visible = not text.is_empty()
	_result_left = RESULT_SECONDS
	_result.show()


func toggle_log(lines: PackedStringArray) -> void:
	_log.visible = not _log.visible
	_log_text.text = "\n\n".join(lines) if not lines.is_empty() else tr("NO_MISSIONS")


func _on_message_requested(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS
