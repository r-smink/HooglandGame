class_name FuelGauge
extends Control
## Fuel level above the speedometer, visible while driving. Red when the tank is almost empty.

const LOW_RATIO: float = 0.15
const LOW_COLOR: Color = Color(0.95, 0.2, 0.15)
const COLOR: Color = Color(0.95, 0.78, 0.3)

var _vehicle: RaycastVehicle = null

@onready var _text: Label = %Text
@onready var _bar: ProgressBar = %Bar
@onready var _fill: StyleBoxFlat = _bar.get_theme_stylebox("fill")


func _ready() -> void:
	# An instanced Control can lose its anchors in the exported game.
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -328.0
	offset_top = -230.0
	offset_right = -48.0
	offset_bottom = -178.0
	hide()
	EventBus.player_entered_vehicle.connect(_on_vehicle_entered)
	EventBus.player_exited_vehicle.connect(_on_vehicle_exited)


func _on_vehicle_entered(vehicle: RaycastVehicle) -> void:
	if vehicle.data.fuel_capacity <= 0.0:
		return
	_vehicle = vehicle
	_vehicle.fuel_changed.connect(_update)
	_update()
	show()


func _on_vehicle_exited(_left_vehicle: RaycastVehicle) -> void:
	if _vehicle != null:
		_vehicle.fuel_changed.disconnect(_update)
	_vehicle = null
	hide()


func _update() -> void:
	var ratio := _vehicle.get_fuel_ratio()
	_bar.value = ratio
	_text.text = "%s  %s" % [
		tr("FUEL_" + String(_vehicle.data.fuel_type).to_upper()), DutchFormat.liters(_vehicle.fuel_liters)]
	var color := LOW_COLOR if ratio < LOW_RATIO else COLOR
	_fill.bg_color = color
	_text.add_theme_color_override("font_color", color if ratio < LOW_RATIO else Color.WHITE)
