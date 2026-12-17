extends Node
## Entry point of the game. Starts the level and shows the title for a moment.

const TITLE_SECONDS: float = 1.5

@onready var _title_card: Control = %TitleCard
@onready var _title: Label = %Title
@onready var _version: Label = %Version
@onready var _player: Player = %Player
@onready var _camera: FollowCamera = %FollowCamera
@onready var _vehicle: RaycastVehicle = %Hatchback


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
	_version.text = tr("MAIN_VERSION") % ProjectSettings.get_setting("application/config/version")
	_camera.follow_player(_player)

	var options := LaunchOptions.from_args(OS.get_cmdline_user_args())
	if options.is_automated():
		_title_card.hide()
		var run := AutomatedRun.new()
		run.options = options
		run.player = _player
		run.vehicle = _vehicle
		add_child(run)
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween()
	tween.tween_interval(TITLE_SECONDS)
	tween.tween_property(_title_card, "modulate:a", 0.0, 0.5)
	tween.tween_callback(_title_card.hide)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
