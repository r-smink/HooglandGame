class_name Hud
extends CanvasLayer
## Minimal HUD for M1: prompt, speed, stamina and a list of controls.

## The list of controls hides itself after this time. H shows it again.
const HELP_SECONDS: float = 20.0

var _vehicle: RaycastVehicle = null

@onready var _prompt: Label = %Prompt
@onready var _speed: Label = %Speed
@onready var _stamina: ProgressBar = %Stamina
@onready var _help: Label = %Help
@onready var _minimap: Minimap = %Minimap
@onready var _location: LocationLabel = %LocationLabel


func _ready() -> void:
	_prompt.hide()
	_speed.hide()
	get_tree().create_timer(HELP_SECONDS).timeout.connect(_help.hide)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.player_entered_vehicle.connect(_on_vehicle_entered)
	EventBus.player_exited_vehicle.connect(_on_vehicle_exited)


func setup_map(texture: Texture2D, bounds: Rect2, streets: StreetIndex) -> void:
	_minimap.setup(texture, bounds)
	_location.setup(streets)


## Shows the position of the player or the vehicle on the map.
func follow(target: Node3D, camera: Node3D) -> void:
	_minimap.set_target(target, camera)
	_location.set_target(target)


func _process(_delta: float) -> void:
	if _vehicle != null:
		_speed.text = tr("HUD_SPEED") % roundi(_vehicle.get_speed_kmh())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		_help.visible = not _help.visible


func _on_prompt_changed(prompt_key: String) -> void:
	_prompt.visible = not prompt_key.is_empty()
	_prompt.text = prompt_key


func _on_stamina_changed(ratio: float) -> void:
	_stamina.value = ratio
	_stamina.visible = ratio < 1.0


func _on_vehicle_entered(vehicle: RaycastVehicle) -> void:
	_vehicle = vehicle
	_speed.show()


func _on_vehicle_exited(_left_vehicle: RaycastVehicle) -> void:
	_vehicle = null
	_speed.hide()
