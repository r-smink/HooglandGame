class_name SaveGame
extends Node
## Saves money, items, missions, the player and the vehicles to a file: every minute, after a mission, when the
## game closes, and when the player asks for it at home.

const PATH: String = "user://saves/auto.json"
const VERSION: int = 1
const AUTOSAVE_SECONDS: float = 60.0
## Interiors are far above the ground. Only places below this height are saved.
const OUTDOOR_HEIGHT: float = 100.0

## Nothing is loaded or saved when this is off.
var enabled: bool = false
var path: String = PATH
var player: Player
var vehicles: Array[RaycastVehicle] = []

var _loaded: Dictionary = {}
var _last_outdoor: Vector3 = Vector3.INF
var _since_save: float = 0.0


## False in tests and automated runs, which must not touch the game of the player.
static func is_allowed(tree: SceneTree) -> bool:
	var runs_script := tree.get_script() != null
	return not runs_script and not LaunchOptions.from_args(OS.get_cmdline_user_args()).is_automated()


static func has_save(file: String = PATH) -> bool:
	return FileAccess.file_exists(file) or FileAccess.file_exists(file + ".tmp")


## Removes the saved game, for a new game.
static func delete(file: String = PATH) -> void:
	for old: String in [file, file + ".tmp"]:
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)


## Writes to a second file first, so a crash never leaves half a save.
static func write_file(data: Dictionary, file: String = PATH) -> bool:
	if DirAccess.make_dir_recursive_absolute(file.get_base_dir()) != OK:
		return false
	var output := FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if output == null:
		return false
	var is_written := output.store_string(JSON.stringify(data, "\t"))
	output.close()
	return is_written and DirAccess.rename_absolute(file + ".tmp", file) == OK


## Returns an empty dictionary without a usable save. A broken file is kept as .broken.
static func read_file(file: String = PATH) -> Dictionary:
	var source := file if FileAccess.file_exists(file) else file + ".tmp"
	if not FileAccess.file_exists(source):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(source)) == OK and _is_valid(json.data):
		return json.data
	print("The saved game is broken, starting a new one")
	DirAccess.rename_absolute(source, file + ".broken")
	return {}


func _ready() -> void:
	EventBus.mission_finished.connect(_on_mission_finished)
	EventBus.game_event.connect(_on_game_event)


func _physics_process(_delta: float) -> void:
	if not enabled or not player.can_process():
		return
	var is_on_ground := player.is_driving() or player.is_on_floor()
	if is_on_ground and absf(player.global_position.y) < OUTDOOR_HEIGHT:
		_last_outdoor = player.global_position


func _process(delta: float) -> void:
	_since_save += delta
	if _since_save >= AUTOSAVE_SECONDS:
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func save() -> bool:
	_since_save = 0.0
	if not enabled or not _last_outdoor.is_finite():
		return false
	var saved_vehicles: Dictionary = {}
	for vehicle in vehicles:
		saved_vehicles[String(vehicle.name)] = {
			"position": _to_list(vehicle.global_position),
			"yaw": vehicle.global_rotation.y,
			"fuel": vehicle.fuel_liters,
		}
	return write_file({
		"version": VERSION,
		"state": GameState.to_dictionary(),
		"player": {
			"position": _to_list(_last_outdoor),
			"yaw": player.camera.yaw if player.camera != null else player.global_rotation.y,
			"vehicle": String(player.vehicle.name) if player.is_driving() else "",
		},
		"vehicles": saved_vehicles,
	}, path)


## Saves and shows the result. Stays silent when nothing is ever saved, like in tests.
func save_and_tell() -> bool:
	var is_saved := save()
	if enabled:
		EventBus.message_requested.emit(tr("GAME_SAVED" if is_saved else "GAME_NOT_SAVED"))
	return is_saved


## Restores money, items, missions and fuel. The world must be loaded before place_vehicles().
func load_state() -> bool:
	if not enabled:
		return false
	_loaded = read_file(path)
	if _loaded.is_empty():
		return false
	var state: Dictionary = _loaded["state"]
	GameState.from_dictionary(state)
	for vehicle in vehicles:
		var saved := _get_saved_vehicle(vehicle)
		if not saved.is_empty():
			vehicle.fuel_liters = float(saved["fuel"])
	return true


## True when the player goes on with an earlier game.
func is_loaded() -> bool:
	return not _loaded.is_empty()


## Saves a new game before the first step, with the player and the vehicles where they are now.
func save_start() -> bool:
	_last_outdoor = player.global_position
	return save()


## Where the player was. The origin is infinite without a loaded game.
func get_player_start() -> Transform3D:
	if not is_loaded():
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	var saved: Dictionary = _loaded["player"]
	return Transform3D(Basis(Vector3.UP, float(saved["yaw"])), _to_vector(saved["position"]))


## Puts the vehicles back, and the player behind the wheel when that is how the game was left.
## Vehicles where the ground is not loaded yet are frozen.
func place_vehicles(streamer: WorldStreamer) -> void:
	for vehicle in vehicles:
		var saved := _get_saved_vehicle(vehicle)
		if saved.is_empty():
			continue
		var at := _to_vector(saved["position"])
		vehicle.teleport(Transform3D(Basis(Vector3.UP, float(saved["yaw"])), at + Vector3.UP * 0.2))
		vehicle.freeze = streamer != null and not streamer.is_ground_ready(at)
	if not is_loaded():
		return
	var saved_player: Dictionary = _loaded["player"]
	for vehicle in vehicles:
		if String(vehicle.name) == str(saved_player["vehicle"]) and not vehicle.freeze:
			player.enter_vehicle(vehicle)


func _get_saved_vehicle(vehicle: RaycastVehicle) -> Dictionary:
	var saved: Dictionary = _loaded.get("vehicles", {})
	return saved.get(String(vehicle.name), {})


## Deferred, so the reward of the mission is saved as well.
func _on_mission_finished(_mission: StringName) -> void:
	save_and_tell.call_deferred()


## Sent by the notebook in every home.
func _on_game_event(event: StringName, _data: Dictionary) -> void:
	if event == &"save_requested":
		save_and_tell()


static func _to_list(at: Vector3) -> Array[float]:
	return [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]


static func _to_vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


## Checks every type that loading relies on, a save can be damaged or edited.
static func _is_valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var save_data: Dictionary = data
	if not _is_number(save_data.get("version")) or int(save_data["version"]) != VERSION:
		return false
	return _is_valid_state(save_data.get("state")) and _is_valid_player(save_data.get("player")) \
			and _are_valid_vehicles(save_data.get("vehicles"))


static func _is_valid_state(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var state: Dictionary = value
	if not _is_number(state.get("cents")) or not state.get("items") is Dictionary or not state.get("extra") is Dictionary:
		return false
	var items: Dictionary = state["items"]
	if not items.values().all(_is_number):
		return false
	for key: String in ["flags", "finished_missions"]:
		if not state.get(key) is Array:
			return false
		var names: Array = state[key]
		if not names.all(func(entry: Variant) -> bool: return entry is String):
			return false
	return true


static func _is_valid_player(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var saved: Dictionary = value
	return _is_position(saved.get("position")) and _is_number(saved.get("yaw")) and saved.get("vehicle") is String


static func _are_valid_vehicles(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var saved: Dictionary = value
	return saved.values().all(func(entry: Variant) -> bool:
		if not entry is Dictionary:
			return false
		var vehicle: Dictionary = entry
		return _is_position(vehicle.get("position")) and _is_number(vehicle.get("yaw")) \
				and _is_number(vehicle.get("fuel")))


static func _is_position(value: Variant) -> bool:
	if not value is Array:
		return false
	var values: Array = value
	return values.size() == 3 and values.all(_is_number)


static func _is_number(value: Variant) -> bool:
	return value is float or value is int
