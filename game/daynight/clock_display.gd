class_name ClockDisplay
extends CanvasLayer
## The date and the time on screen, above the minimap.

@onready var _label: Label = %Clock


func _ready() -> void:
	EventBus.time_changed.connect(func(_hour: float) -> void: _show())
	_show()


func _show() -> void:
	_label.text = DayNight.get_clock_text()
