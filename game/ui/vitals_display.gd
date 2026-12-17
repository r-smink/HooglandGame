class_name VitalsDisplay
extends Control
## Health and stamina below the minimap. Flashes when the player is hurt.

const LOW_HEALTH: float = 0.3
const LOW_STRENGTH: float = 0.38
const FLASH_STRENGTH: float = 0.85
const FLASH_SECONDS: float = 0.6
## Tiny losses do not flash.
const FLASH_FROM: float = 0.005
const STAMINA_COLOR: Color = Color(0.95, 0.78, 0.3)
const TIRED_COLOR: Color = Color(0.62, 0.52, 0.32)

@export var edge: ColorRect

var _ratio: float = 1.0
var _flash: float = 0.0
var _time: float = 0.0

@onready var _health: ProgressBar = %HealthBar
@onready var _stamina: ProgressBar = %StaminaBar
@onready var _stamina_fill: StyleBoxFlat = _stamina.get_theme_stylebox("fill")
@onready var _edge_material: ShaderMaterial = edge.material


func _ready() -> void:
	edge.hide()
	EventBus.health_changed.connect(_on_health_changed)
	EventBus.stamina_changed.connect(_on_stamina_changed)


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)
	_health.modulate = Color.WHITE.lerp(Color(2.2, 2.2, 2.2), _flash)
	var strength := maxf(_flash * FLASH_STRENGTH, _get_low_strength())
	edge.visible = strength > 0.001
	_edge_material.set_shader_parameter("strength", strength)


## The edge grows with less health and beats slowly.
func _get_low_strength() -> float:
	if _ratio >= LOW_HEALTH:
		return 0.0
	return LOW_STRENGTH * (1.0 - _ratio / LOW_HEALTH * 0.6) * (0.85 + 0.15 * sin(_time * 4.0))


func _on_health_changed(ratio: float) -> void:
	if ratio < _ratio - FLASH_FROM:
		_flash = 1.0
	_ratio = ratio
	_health.value = ratio


func _on_stamina_changed(ratio: float) -> void:
	# Dull from empty until sprinting works again.
	if ratio <= 0.0:
		_stamina_fill.bg_color = TIRED_COLOR
	elif ratio >= 0.25:
		_stamina_fill.bg_color = STAMINA_COLOR
	_stamina.value = ratio
