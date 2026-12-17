extends CanvasLayer
## Performance numbers, toggled with F3.

const UPDATE_INTERVAL: float = 0.25

var _elapsed: float = 0.0

@onready var _label: Label = %Label


func _ready() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug_overlay"):
		visible = not visible
		_elapsed = UPDATE_INTERVAL


func _process(delta: float) -> void:
	_elapsed += delta
	if not visible or _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = 0.0
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	_label.text = tr("DEBUG_OVERLAY") % [
		fps,
		1000.0 / maxf(fps, 1.0),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	]
