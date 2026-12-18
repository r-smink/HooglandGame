class_name Gym
extends Node3D
## Training in the gyms. A home file with a list "machines" is a gym: every machine gets a zone with
## "E - Trainen". A session is a small game of half a minute that costs stamina and a little time and
## gives fitness experience. The hero can train a few times per day.

signal session_started(kind: StringName)
## `xp` is 0.0 for a session that was stopped at once.
signal session_finished(kind: StringName, quality: float, xp: float)

const GROUP: StringName = &"gym"
## GameState.extra[KEY] is {"day": 3, "sessions": 2}.
const KEY: String = "gym"
const EVENT: StringName = &"gym_trained"
const PROMPT: String = "PROMPT_TRAIN"
const PROMPT_STOP: String = "PROMPT_STOP_TRAINING"
const ZONE_SIZE := Vector3(1.7, 2.0, 2.6)
const DEFAULT_ACCENT: String = "d2553f"
## The camera looks at the hero from the front, a little from the side.
const CAMERA_TURN: float = 2.45
const CAMERA_PITCH: float = -0.22
## The player was moved by something else when it is further than this from the machine.
const MOVED_DISTANCE: float = 0.5
## Further away than this the game itself is moving the player, and wakes the player up again.
const TRAVEL_DISTANCE: float = 20.0
const SWING_PULL: float = 30.0
const SWING_DAMPING: float = 2.4
const SWING_KICK: float = 2.6
## Start option after "--": --train=<kind> starts a session on the nearest machine of that kind as soon
## as the hero is in a gym, with the jump button held. For screenshots.
const DEMO_OPTION: String = "--train="

@export var player: Player
@export var data: GymData = preload("res://gym/data/gym.tres")

## Per machine: "gym", "kind", "at" (Transform3D in the world), "zone" and the moving part "prop" or null.
var _machines: Array[Dictionary] = []
var _props: Node3D
var _game: GymGame = null
var _pose: GymPose = null
var _machine: Dictionary = {}
var _back: Transform3D = Transform3D.IDENTITY
var _spot: Vector3 = Vector3.ZERO
## Angle and speed of every punching bag, by the index of its machine.
var _swings: Dictionary[int, Vector2] = {}
var _demo_kind: StringName = &""
## The start options of the game move the hero once more after entering.
var _demo_wait: float = 0.5

@onready var hud: GymHud = %Hud


## The machines of every gym, as written in the home files: gym id to its list.
static func load_machines() -> Dictionary[StringName, Array]:
	var result: Dictionary[StringName, Array] = {}
	var homes := HomeManager.load_homes()
	for home in homes:
		if homes[home].has("machines"):
			result[home] = homes[home]["machines"]
	return result


## Where the user of a machine stands, in the world.
static func get_machine_place(gym: StringName, machine: Dictionary) -> Transform3D:
	var at: Array = machine["at"]
	var home: Dictionary = HomeManager.load_homes()[gym]
	return HomeManager.get_door(home).translated(Vector3.UP * HomeManager.HEIGHT) * Transform3D(
			Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))


func _ready() -> void:
	add_to_group(GROUP)
	_props = Node3D.new()
	_props.name = "Props"
	_props.hide()
	add_child(_props)
	var homes := HomeManager.load_homes()
	var gyms := load_machines()
	for gym in gyms:
		var accent := Color(str(homes[gym].get("accent", DEFAULT_ACCENT)))
		for machine: Dictionary in gyms[gym]:
			_add_machine(gym, machine, accent)
	EventBus.skill_changed.connect(_on_skill_changed)
	for option in OS.get_cmdline_user_args():
		if option.begins_with(DEMO_OPTION):
			_demo_kind = StringName(option.trim_prefix(DEMO_OPTION))


func _exit_tree() -> void:
	if is_training():
		_release()


func is_training() -> bool:
	return _game != null


## The running session, or null.
func get_game() -> GymGame:
	return _game


func get_machine_count() -> int:
	return _machines.size()


## Gym id, kind and place of a machine: {"gym", "kind", "at"}.
func get_machine(index: int) -> Dictionary:
	return _machines[index]


func get_sessions_left() -> int:
	var stored: Dictionary = GameState.extra.get(KEY, {})
	if int(stored.get("day", 0)) != DayNight.get_day():
		return data.sessions_per_day
	return maxi(data.sessions_per_day - int(stored.get("sessions", 0)), 0)


## Starts a session on a machine. Returns false, with a message on screen, when the hero cannot train now.
func start(index: int) -> bool:
	if is_training() or player == null or player.is_driving() or not player.can_act():
		return false
	if get_sessions_left() <= 0:
		EventBus.message_requested.emit(tr("GYM_DAY_DONE"))
		return false
	if player.stamina.is_exhausted or player.stamina.get_ratio() < data.start_ratio:
		EventBus.message_requested.emit(tr("GYM_TOO_TIRED"))
		return false
	_machine = _machines[index]
	_game = GymGame.new(_machine["kind"], data)
	var at: Transform3D = _machine["at"]
	var yaw := at.basis.get_euler().y
	_back = Transform3D(Basis(Vector3.UP, (player.get_node("%Visual") as Node3D).rotation.y), player.global_position)
	_spot = at.origin + Vector3.UP * (GymPose.get_stand_height(_game.kind) + 0.02)
	# The player stands still and cannot be pushed: the body is moved by the pose.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.teleport(_spot, yaw)
	_pose = GymPose.new(_get_body())
	_pose.update(_game, 0.0)
	if player.camera != null:
		player.camera.yaw = wrapf(yaw + CAMERA_TURN, -PI, PI)
		player.camera.pitch = CAMERA_PITCH
	hud.game = _game
	hud.note = _get_help_note(WillemBuddy.get_xp_factor())
	EventBus.interaction_prompt_changed.emit(PROMPT_STOP)
	session_started.emit(_game.kind)
	return true


## Ends the session now and gives the experience for the part that was done.
func stop() -> void:
	if is_training():
		_finish("GYM_RESULT_STOPPED")


func _physics_process(delta: float) -> void:
	_swing_bags(delta)
	if not _demo_kind.is_empty() and _props.visible:
		_demo_wait -= delta
		if _demo_wait <= 0.0:
			_start_demo()
	if not is_training():
		return
	if player.process_mode != Node.PROCESS_MODE_DISABLED or player.global_position.distance_to(_spot) > MOVED_DISTANCE:
		# Somebody else took the player away, for example Robert.
		_end(false)
		return
	_game.update(delta, Input.is_action_just_pressed("jump"), Input.is_action_pressed("jump"),
			Input.is_action_just_pressed("move_left"), Input.is_action_just_pressed("move_right"))
	_pose.update(_game, delta)
	_move_prop()
	player.stamina.spend(data.stamina_cost / data.session_seconds * delta)
	EventBus.stamina_changed.emit(player.stamina.get_ratio())
	GameState.extra[Player.STAMINA_KEY] = player.stamina.get_ratio()
	if player.stamina.is_exhausted:
		_finish("GYM_RESULT_TIRED")
	elif _game.is_over():
		_finish("")


func _process(_delta: float) -> void:
	_props.visible = player != null and player.global_position.y > HomeManager.INSIDE_HEIGHT


func _unhandled_input(event: InputEvent) -> void:
	if is_training() and event.is_action_pressed("interact") and _game.elapsed >= data.stop_grace:
		get_viewport().set_input_as_handled()
		stop()


# --- Session ---------------------------------------------------------------------------------

func _get_body() -> Boone:
	for child in player.get_node("%Visual").get_children():
		var body := child as Boone
		if body != null and not body.is_queued_for_deletion():
			return body
	return null


## `reason` is the title key of a session that ended early.
func _finish(reason: String) -> void:
	var kind := _game.kind
	var share := _game.get_share()
	var quality := _game.get_quality()
	# Somebody who trains along makes it go faster.
	var factor := WillemBuddy.get_xp_factor()
	var xp := 0.0
	if share >= data.shortest_share:
		xp = roundf(data.xp_full * lerpf(data.xp_lowest_share, 1.0, quality) * share * factor)
		_count_session()
		DayNight.advance(data.clock_seconds * share)
	_end(true)
	Skills.add_xp(Skills.FITNESS, xp)
	_show_result(reason, quality, xp, factor)
	if xp > 0.0:
		EventBus.game_event.emit(EVENT, {"gym": String(_machine["gym"]), "machine": String(kind), "quality": quality, "xp": xp})
	session_finished.emit(kind, quality, xp)


func _count_session() -> void:
	var left := get_sessions_left()
	GameState.extra[KEY] = {"day": DayNight.get_day(), "sessions": data.sessions_per_day - left + 1}


## The line that tells who helps, empty without help.
func _get_help_note(factor: float) -> String:
	return tr("GYM_WITH_WILLEM") % DutchFormat.number(factor, 2).trim_suffix("0") if factor > 1.0 else ""


func _show_result(reason: String, quality: float, xp: float, factor: float = 1.0) -> void:
	var rating := "GYM_RATING_TOP" if quality >= 0.8 else ("GYM_RATING_GOOD" if quality >= 0.5 else "GYM_RATING_WEAK")
	var title := tr(reason if not reason.is_empty() else "GYM_RESULT_DONE")
	var gain := tr("GYM_NO_GAIN")
	if xp > 0.0:
		gain = tr("GYM_GAIN") % [roundi(xp), Skills.get_level(Skills.FITNESS)]
		if get_sessions_left() <= 0:
			gain += " " + tr("GYM_LAST_OF_DAY")
	hud.show_result(title, tr(rating) if xp > 0.0 else "", gain, Skills.get_progress(Skills.FITNESS), data.result_seconds,
			_get_help_note(factor) if xp > 0.0 else "")


## Puts everything back. `is_moving_back` is false when the player is already somewhere else.
func _end(is_moving_back: bool) -> void:
	_release()
	if is_moving_back:
		player.teleport(_back.origin, _back.basis.get_euler().y)
	EventBus.interaction_prompt_changed.emit(PROMPT if is_moving_back else "")


func _release() -> void:
	_pose.reset()
	_pose = null
	_game = null
	hud.game = null
	hud.note = ""
	_rest_prop(_machine)
	if is_instance_valid(player) and player.process_mode == Node.PROCESS_MODE_DISABLED \
			and player.global_position.distance_to(_spot) < TRAVEL_DISTANCE:
		player.process_mode = Node.PROCESS_MODE_INHERIT


## The panel with all levels shows a banner for a new level. Without it the message line does.
func _on_skill_changed(skill: StringName, level: int) -> void:
	if skill == Skills.FITNESS and get_tree().root.find_children("*", "SkillsPanel", true, false).is_empty():
		EventBus.message_requested.emit(tr("GYM_LEVEL_UP") % level)


func _start_demo() -> void:
	var nearest := -1
	for i in _machines.size():
		var at: Transform3D = _machines[i]["at"]
		var distance := at.origin.distance_to(player.global_position)
		if _machines[i]["kind"] == _demo_kind and (nearest < 0 or distance < (_machines[nearest]["at"] as Transform3D).origin.distance_to(
				player.global_position)):
			nearest = i
	_demo_kind = &""
	if nearest >= 0 and start(nearest):
		Input.action_press("jump")


# --- Machines --------------------------------------------------------------------------------

func _add_machine(gym: StringName, machine: Dictionary, accent: Color) -> void:
	var kind := StringName(str(machine["kind"]))
	var at := get_machine_place(gym, machine)
	var index := _machines.size()
	var zone := Interactable.new()
	zone.name = "Machine%d" % index
	zone.prompt_key = PROMPT
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ZONE_SIZE
	shape.shape = box
	shape.position.y = ZONE_SIZE.y * 0.5
	zone.add_child(shape)
	zone.transform = at
	zone.interacted.connect(func(_who: Player) -> void: start(index))
	add_child(zone)
	var entry := {"gym": gym, "kind": kind, "at": at, "zone": zone, "prop": _create_prop(kind, accent)}
	_machines.append(entry)
	_rest_prop(entry)
	if kind == GymGame.BAG:
		_swings[index] = Vector2.ZERO


## The bar of a bench or the bag of a punching bag: the parts that move.
func _create_prop(kind: StringName, accent: Color) -> Node3D:
	if kind != GymGame.BENCH and kind != GymGame.BAG:
		return null
	var kit := GymKit.new()
	if kind == GymGame.BENCH:
		kit.barbell(accent)
	else:
		kit.punching_bag(accent)
	var prop := kit.commit()
	_props.add_child(prop)
	return prop


## The bar lies in the hooks, the bag hangs still.
func _rest_prop(machine: Dictionary) -> void:
	var prop: Node3D = machine.get("prop")
	if prop == null:
		return
	var at: Transform3D = machine["at"]
	if machine["kind"] == GymGame.BENCH:
		prop.global_transform = at * Transform3D(Basis.IDENTITY, Vector3(0, GymKit.HOOK_HEIGHT, GymKit.HOOK_Z - 0.065))
	else:
		prop.global_transform = at * Transform3D(Basis.IDENTITY, Vector3(0, GymKit.BAG_TOP, GymKit.BAG_Z))


func _move_prop() -> void:
	var prop: Node3D = _machine.get("prop")
	if prop == null:
		return
	if _game.kind == GymGame.BENCH:
		prop.global_position = _pose.get_hands()
	elif _game.punched != 0:
		var index := _machines.find(_machine)
		_swings[index] = Vector2(_swings[index].x, _swings[index].y + SWING_KICK)


## A bag that was hit swings away from the hero and back, less and less.
func _swing_bags(delta: float) -> void:
	for index in _swings:
		var swing := _swings[index]
		if swing.is_zero_approx():
			continue
		swing.y += (-SWING_PULL * swing.x - SWING_DAMPING * swing.y) * delta
		swing.x += swing.y * delta
		if absf(swing.x) < 0.002 and absf(swing.y) < 0.01:
			swing = Vector2.ZERO
		_swings[index] = swing
		var at: Transform3D = _machines[index]["at"]
		(_machines[index]["prop"] as Node3D).global_transform = at * Transform3D(
				Basis(Vector3.RIGHT, swing.x), Vector3(0, GymKit.BAG_TOP, GymKit.BAG_Z))
