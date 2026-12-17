extends Node
## Entry point of the game. Loads the world behind the title card and places the player.

const GENERATED: String = "res://world/generated"
const FADE_SECONDS: float = 0.5
## Below this height something fell out of the world.
const FALL_LIMIT: float = -8.0

## Replaces the generated world in tests.
@export var test_level: PackedScene = null

var _is_travelling: bool = false
var _last_place: Transform3D = Transform3D.IDENTITY

@onready var _title_card: Control = %TitleCard
@onready var _title: Label = %Title
@onready var _version: Label = %Version
@onready var _loading: Label = %Loading
@onready var _player: Player = %Player
@onready var _camera: FollowCamera = %FollowCamera
@onready var _vehicle: RaycastVehicle = %Hatchback
@onready var _world: GameWorld = %World
@onready var _hud: Hud = %Hud
@onready var _teleport_menu: TeleportMenu = %TeleportMenu


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
	_version.text = tr("MAIN_VERSION") % ProjectSettings.get_setting("application/config/version")
	_camera.follow_player(_player)
	_hud.follow(_player, _camera)
	EventBus.player_entered_vehicle.connect(func(vehicle: RaycastVehicle) -> void: _hud.follow(vehicle, _camera))
	EventBus.player_exited_vehicle.connect(func(_left: RaycastVehicle) -> void: _hud.follow(_player, _camera))

	var options := LaunchOptions.from_args(OS.get_cmdline_user_args())
	if not options.is_automated():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if test_level != null:
		_world.queue_free()
		_world = null
		add_child(test_level.instantiate())
		_title_card.hide()
	elif _world.info != null:
		await _enter_world(options.place)
	if options.is_automated():
		var run := AutomatedRun.new()
		run.options = options
		run.player = _player
		run.vehicle = _vehicle
		add_child(run)


func _enter_world(place_index: int) -> void:
	var info := _world.info
	_hud.setup_map(load(GENERATED.path_join("minimap.png")), info.minimap_bounds,
			StreetIndex.load_from(GENERATED.path_join("streets.json")))
	var menu_places: Array[Dictionary] = []
	for place in info.places:
		menu_places.append({"name": place.name, "x": place.position.x, "z": place.position.z, "yaw": place.yaw})
	_teleport_menu.setup(menu_places)
	_teleport_menu.place_selected.connect(_on_place_selected)

	_world.streamer.target = _player
	_world.streamer.chunk_loaded.connect(_on_chunks_changed)
	_world.streamer.chunk_unloaded.connect(_on_chunks_changed)
	_world.streamer.load_progress.connect(_on_load_progress)
	var start := info.places[clampi(place_index, 0, info.places.size() - 1)]
	await _travel(Transform3D(Basis(Vector3.UP, start.yaw), start.position))


func _on_place_selected(place: Dictionary) -> void:
	_travel(Transform3D(Basis(Vector3.UP, place["yaw"]), Vector3(place["x"], 0.0, place["z"])))


## Moves the car to a place, with the player in it or next to it.
func _travel(place: Transform3D) -> void:
	if _is_travelling:
		return
	_is_travelling = true
	_last_place = place
	_title_card.modulate.a = 1.0
	_title_card.show()
	_set_active(false)
	if await _world.streamer.load_around(place.origin):
		_vehicle.teleport(place.translated(Vector3.UP * 0.3))
		if not _player.is_driving():
			_player.teleport(place * Vector3(-2.4, 0.2, 2.0), place.basis.get_euler().y)
		_camera.yaw = place.basis.get_euler().y
	_set_active(true)
	_is_travelling = false
	var tween := create_tween()
	tween.tween_property(_title_card, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_title_card.hide)


func _set_active(active: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_player.process_mode = mode
	_vehicle.process_mode = mode


func _physics_process(_delta: float) -> void:
	if _world != null and not _is_travelling and _player.global_position.y < FALL_LIMIT:
		_travel(_last_place)


func _on_load_progress(done: int, total: int) -> void:
	_loading.text = "%s %d%%" % [tr("LOADING"), roundi(100.0 * done / maxi(total, 1))]


## A parked car must not fall when the ground below it is unloaded.
func _on_chunks_changed(_chunk: Vector2i) -> void:
	if not _vehicle.has_driver:
		_vehicle.freeze = not _world.streamer.is_ground_ready(_vehicle.global_position)
	else:
		_vehicle.freeze = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
