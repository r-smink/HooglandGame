class_name Fishing
extends Node3D
## Fishing at every water of the map. With the rod in the pockets "interact" at a bank starts it: choose a bait,
## hold "attack" or "interact" to cast, strike when the float dips, then hold and release to bring the fish in
## without breaking the line. "aim" stops at any moment.

enum State { IDLE, MENU, READY, CHARGING, FLYING, WAITING, BITE, REELING, RESULT }

const DATA: FishingData = preload("res://fishing/data/fishing_default.tres")
const EVENT_CAUGHT: StringName = &"fish_caught"
const EVENT_STARTED: StringName = &"fishing_started"
## Interiors are above this height.
const INDOOR_HEIGHT: float = 100.0
const SEARCH_SECONDS: float = 0.1
const TURN_SPEED: float = 10.0
const PALM_REACH: float = 0.325
const NIBBLE_SECONDS: float = 0.35
const RING_PAUSE: float = 2.8
const CLICK_PAUSE: float = 0.09
const JUNK_STRENGTH: float = 0.3
## Length in meters of the lightest and the heaviest fish that is shown.
const FISH_LENGTH := Vector2(0.3, 0.8)
const JUNK_COLOR := Color("4a3b2e")
## The float is drawn bigger when the camera is further away than this.
const FLOAT_VIEW: float = 7.0

@export var player: Player
@export var settings: FishingData = DATA

## Optional, returns true while a dialogue is open. No fishing then.
var is_busy: Callable = Callable()
## Without a captured mouse a menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"
var rng := RandomNumberGenerator.new()
var state: State = State.IDLE
## What find_water() gave when the fishing started.
var water: Dictionary = {}
var bait: StringName = &""
## 0.0 to 1.0 while the line is tight.
var tension: float = 0.0
## Meters of line that still have to come in.
var distance: float = 0.0

var _baits: Array[StringName] = []
var _choice: int = 0
var _needs_release: bool = false
var _time: float = 0.0
var _left: float = 0.0
var _power: float = 0.0
var _float_at: Vector3 = Vector3.ZERO
var _fly_from: Vector3 = Vector3.ZERO
var _start_distance: float = 1.0
var _bank_distance: float = 1.0
var _stand: Vector3 = Vector3.ZERO
var _nibbles: PackedFloat32Array = []
var _nibble_left: float = 0.0
var _ring_left: float = 0.0
var _click_left: float = 0.0
var _hooked: StringName = &""
var _junk: StringName = &""
var _kilos: float = 0.0
var _strength: float = 0.0
var _fight_left: float = 0.0
var _is_pulling: bool = false
var _pull_left: float = 0.0
var _trouble: float = 0.0
var _side: float = 0.0
var _rod_pitch: float = 0.5
var _search_left: float = 0.0
var _camera_left: float = 0.0
var _normal_data: PlayerData = null
var _still_data: PlayerData = null

@onready var _rod: FishingRod = %Rod
@onready var _zone: Interactable = %Zone
@onready var _zone_shape: CollisionShape3D = %ZoneShape
@onready var _hud: CanvasLayer = %Hud
@onready var _hint: Label = %Hint
@onready var _info: Label = %Info
@onready var _bars: FishingBars = %Bars
@onready var _menu: Control = %Menu
@onready var _lines: VBoxContainer = %Lines
@onready var _splash: AudioStreamPlayer = %Splash
@onready var _bite: AudioStreamPlayer = %Bite
@onready var _click: AudioStreamPlayer = %Click
@onready var _snap: AudioStreamPlayer = %Snap


## The nearest water edge within reach of a place, or an empty dictionary when there is none. Keys: "edge" (point on
## the bank, at the height of the water), "direction" (into the water), "cast" (a point on the water), "kind" (ditch,
## canal, pond or lake), "width" (meters to the other bank), "area" (m2 of the whole water), "distance" and "in_water".
static func find_water(at: Vector3) -> Dictionary:
	return FishingWater.find(at, DATA.reach)


func _ready() -> void:
	# After the player and the camera have moved.
	process_priority = 10
	process_physics_priority = 10
	rng.randomize()
	FishingWater.load_water()
	_splash.stream = FishingSounds.splash()
	_bite.stream = FishingSounds.bite()
	_click.stream = FishingSounds.click()
	_snap.stream = FishingSounds.snap()
	_zone.enabled = false
	(_zone_shape.shape as SphereShape3D).radius = settings.reach + 0.6
	_zone.interacted.connect(func(_who: Player) -> void: start())
	_hud.hide()
	# The fists stay down while fishing. Deferred, so it does not matter who sets can_punch first.
	_guard_punch.call_deferred()


func _exit_tree() -> void:
	stop()


func is_active() -> bool:
	return state != State.IDLE


## True when the player could start fishing at this moment: the rod, water within reach, outside and not busy.
func can_fish() -> bool:
	return _may_fish() and not find_water(player.global_position).is_empty()


## Takes the rod out. Returns false, with a message when there is no bait, when that is not possible here.
func start() -> bool:
	if is_active() or not _may_fish():
		return false
	var found := find_water(player.global_position)
	if found.is_empty():
		return false
	_baits = FishingRules.get_baits()
	if _baits.is_empty():
		EventBus.message_requested.emit(tr("FISHING_NO_BAIT"))
		return false
	water = found
	_stand = player.global_position
	_zone.enabled = false
	_freeze_player()
	for gun: Node in get_tree().get_nodes_in_group(AirGun.GROUP):
		(gun as AirGun).select(false)
	_time = 0.0
	_float_at = water["cast"]
	_camera_left = settings.camera_turn_seconds
	_needs_release = true
	_rod.show()
	_rod.reset_physics_interpolation()
	_hud.show()
	EventBus.game_event.emit(EVENT_STARTED, {"water": String(water["kind"])})
	_choice = maxi(_baits.find(bait), 0)
	if _baits.size() == 1 and FishingRules.can_use(settings, _baits[0], _get_level()):
		bait = _baits[0]
		_enter(State.READY)
	else:
		_enter(State.MENU)
	return true


## Puts the rod away, whatever is going on. A bait that is in the water without a bite is kept.
func stop() -> void:
	if not is_active():
		return
	state = State.IDLE
	_rod.put_away()
	_hud.hide()
	if is_instance_valid(player) and player.data == _still_data:
		player.data = _normal_data


func get_baits() -> Array[StringName]:
	return _baits


## Picks a bait from the menu. Returns false, with a message, for a roach below the level for pike.
func choose(wanted: StringName) -> bool:
	if state != State.MENU or not _baits.has(wanted):
		return false
	if not FishingRules.can_use(settings, wanted, _get_level()):
		EventBus.message_requested.emit(tr("FISHING_PIKE_LEVEL") % settings.pike_level)
		return false
	bait = wanted
	_needs_release = true
	_enter(State.READY)
	return true


# --- Rules ----------------------------------------------------------------------------------

func _may_fish() -> bool:
	if not is_instance_valid(player) or not player.can_process() or player.is_driving() or not player.can_act():
		return false
	if GameState.count_item(FishingRules.ROD) < 1.0 or player.global_position.y > INDOOR_HEIGHT:
		return false
	return not (is_busy.is_valid() and is_busy.call())


func _get_level() -> int:
	return Skills.get_level(Skills.FISHING)


func _guard_punch() -> void:
	if not is_instance_valid(player):
		return
	var before := player.can_punch
	player.can_punch = func() -> bool: return not is_active() and (not before.is_valid() or before.call())


func _freeze_player() -> void:
	_normal_data = player.data
	_still_data = player.data.duplicate()
	_still_data.walk_speed = 0.0
	_still_data.sprint_speed = 0.0
	_still_data.jump_height = 0.0
	player.data = _still_data


# --- Input ----------------------------------------------------------------------------------

func _uses_input() -> bool:
	return not needs_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## Keeps the buttons away from the fists, the doors and the air rifle while the rod is out.
func _input(event: InputEvent) -> void:
	if not is_active() or not _uses_input():
		return
	for action: StringName in [&"interact", &"attack", &"aim", &"jump", &"switch_weapon"]:
		if event.is_action(action):
			get_viewport().set_input_as_handled()
			return


func _is_held() -> bool:
	return _uses_input() and (Input.is_action_pressed("attack") or Input.is_action_pressed("interact"))


func _is_pressed() -> bool:
	return _uses_input() and (Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("interact"))


# --- States ---------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not is_active():
		_update_zone(delta)
		return
	if not _may_fish() or player.global_position.distance_to(_stand) > settings.leave_distance:
		stop()
		return
	if _uses_input() and Input.is_action_just_pressed("aim"):
		stop()
		return
	_time += delta
	_left -= delta
	var held := _is_held()
	var pressed := _is_pressed() and not _needs_release
	if _needs_release:
		_needs_release = held
		held = false
	match state:
		State.MENU:
			_update_menu(pressed)
		State.READY:
			if pressed:
				_power = 0.0
				_enter(State.CHARGING)
			elif _uses_input() and Input.is_action_just_pressed("switch_weapon") and _baits.size() > 1:
				_enter(State.MENU)
		State.CHARGING:
			# Up and down again, so holding on too long is not the best cast.
			_power = pingpong(_time / settings.charge_seconds, 1.0)
			if not held:
				_cast()
		State.FLYING:
			if _left <= 0.0:
				_land_float()
		State.WAITING:
			_update_waiting(delta, pressed)
		State.BITE:
			if pressed:
				_strike()
			elif _left <= 0.0:
				_lose("FISHING_MISSED")
		State.REELING:
			_update_reeling(delta, held)
		State.RESULT:
			if _left <= 0.0:
				_go_on()
	if is_active():
		_pose(delta)
		_update_hud()


func _enter(next: State) -> void:
	state = next
	_time = 0.0
	if next == State.MENU:
		_baits = FishingRules.get_baits()
		_choice = clampi(_choice, 0, maxi(_baits.size() - 1, 0))
		_fill_menu()
	_menu.visible = next == State.MENU


func _update_menu(pressed: bool) -> void:
	var step := int(Input.is_action_just_pressed("move_back")) - int(Input.is_action_just_pressed("move_forward"))
	if step != 0 and _uses_input():
		_choice = posmod(_choice + step, _baits.size())
		_fill_menu()
	if pressed:
		choose(_baits[_choice])


func _cast() -> void:
	var wanted := lerpf(settings.cast_min, settings.cast_max, _power)
	_float_at = FishingWater.get_cast_point(water, wanted)
	_fly_from = _rod.get_tip()
	_left = settings.fly_seconds
	_enter(State.FLYING)


func _land_float() -> void:
	_play(_splash)
	_rod.add_ring(_float_at)
	_ring_left = RING_PAUSE
	_left = FishingRules.get_wait(settings, bait, water["kind"], _get_level(), rng)
	_nibbles.clear()
	for i: int in rng.randi_range(0, settings.max_nibbles):
		_nibbles.append(rng.randf_range(0.15, 0.85) * _left)
	_nibble_left = 0.0
	_enter(State.WAITING)


func _update_waiting(delta: float, pressed: bool) -> void:
	_nibble_left -= delta
	_ring_left -= delta
	if _ring_left <= 0.0:
		_ring_left = RING_PAUSE
		_rod.add_ring(_float_at)
	for i: int in _nibbles.size():
		if _nibbles[i] >= _left:
			_nibbles.remove_at(i)
			_nibble_left = NIBBLE_SECONDS
			_rod.add_ring(_float_at)
			break
	if pressed:
		# Pulled in before a bite: nothing on the hook, the bait is still there.
		_enter(State.READY)
		_needs_release = true
	elif _left <= 0.0:
		_start_bite()


## Something takes the bait. From here on the bait is gone.
func _start_bite() -> void:
	if not GameState.take_item(bait):
		_go_on()
		return
	var level := _get_level()
	_junk = &""
	_hooked = &""
	if FishingRules.is_junk(settings, rng):
		_junk = FishingRules.JUNK[rng.randi() % FishingRules.JUNK.size()]
		_strength = JUNK_STRENGTH
		_fight_left = 0.0
	else:
		_hooked = FishingRules.pick_fish(settings, bait, water["kind"], level, rng)
		_kilos = FishingRules.pick_kilos(settings, _hooked, FishingWater.get_open_width(_float_at), level, rng)
		var kind := settings.get_species(_hooked)
		var share := FishingRules.get_weight_share(settings, _hooked, _kilos)
		_strength = kind.strength * lerpf(0.5, 1.0, share)
		_fight_left = kind.fight_seconds * lerpf(0.4, 1.0, share)
	_left = FishingRules.get_bite_window(settings, level)
	_play(_bite)
	_rod.add_ring(_float_at)
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, 0.3, 0.7, 0.3)
	_enter(State.BITE)


func _strike() -> void:
	tension = settings.tension_start
	_bank_distance = maxf((water["edge"] as Vector3).distance_to(_float_at), settings.land_distance + 0.5)
	# A strong fish takes more line, also in a narrow ditch.
	distance = _bank_distance + settings.fight_line * _strength
	_start_distance = distance
	_trouble = 0.0
	_is_pulling = true
	_pull_left = rng.randf_range(0.5, 1.2)
	_enter(State.REELING)
	_needs_release = false


func _update_reeling(delta: float, held: bool) -> void:
	_fight_left -= delta
	_pull_left -= delta
	if _pull_left <= 0.0:
		_is_pulling = not _is_pulling
		_pull_left = rng.randf_range(0.6, 1.4) if _is_pulling else rng.randf_range(0.7, 1.6)
	var pull := _strength * (1.0 if _is_pulling or not _junk.is_empty() else 0.3)
	if _fight_left <= 0.0 and _junk.is_empty():
		pull *= settings.tired_share
	var change := (settings.reel_rise if held else -settings.slack_fall) + pull * settings.pull_rise
	tension = clampf(tension + change * delta, 0.0, 1.0)

	var is_slack := tension < settings.tension_low
	var is_tight := tension > settings.tension_high
	if is_tight:
		_trouble += delta / settings.snap_seconds
	elif is_slack and _junk.is_empty():
		_trouble += delta / settings.escape_seconds
	else:
		_trouble = maxf(_trouble - delta, 0.0)
	if _trouble >= 1.0:
		_play(_snap)
		_lose("FISHING_SNAPPED" if is_tight else "FISHING_ESCAPED")
		return

	if held and not is_slack:
		distance -= settings.reel_speed * (1.0 - 0.6 * pull) * delta
		_click_left -= delta
		if _click_left <= 0.0:
			_click_left = CLICK_PAUSE
			_play(_click)
	elif not held:
		distance = minf(distance + settings.run_speed * pull * delta, _start_distance)
	_side = sin(_time * 2.3) * minf((water["width"] as float) * 0.2, 1.2) * pull
	if distance <= settings.land_distance:
		_land_catch()


func _lose(message: String) -> void:
	EventBus.message_requested.emit(tr(message))
	_go_on()


func _land_catch() -> void:
	_left = settings.result_seconds
	_play(_splash)
	_rod.add_ring((water["edge"] as Vector3) + (water["direction"] as Vector3) * settings.land_distance)
	_enter(State.RESULT)
	if not _junk.is_empty():
		Skills.add_xp(Skills.FISHING, settings.junk_xp)
		_rod.show_fish(JUNK_COLOR, 0.3)
		EventBus.message_requested.emit(tr("FISHING_JUNK_" + String(_junk).to_upper()))
		return
	var kind := settings.get_species(_hooked)
	GameState.add_item(_hooked)
	var is_record := FishingRules.record(_hooked, _kilos)
	Skills.add_xp(Skills.FISHING, FishingRules.get_xp(settings, _hooked, _kilos))
	_rod.show_fish(kind.color, lerpf(FISH_LENGTH.x, FISH_LENGTH.y,
			clampf(_kilos / settings.get_species(FishingRules.CARP).max_kilos, 0.0, 1.0)))
	var text := tr("FISHING_CATCH") % [tr(kind.name_key), DutchFormat.number(_kilos, 1)]
	if is_record and FishingRules.get_count(_hooked) > 1:
		text += " " + tr("FISHING_RECORD")
	EventBus.message_requested.emit(text)
	EventBus.game_event.emit(EVENT_CAUGHT, {
		"fish": String(_hooked), "kilos": _kilos, "water": String(water["kind"]), "bait": String(bait)})


## After a catch or a loss: on with the same bait, another bait, or home when there is none left.
func _go_on() -> void:
	_rod.fish.hide()
	_baits = FishingRules.get_baits()
	_needs_release = true
	if _baits.is_empty():
		EventBus.message_requested.emit(tr("FISHING_BAIT_GONE"))
		stop()
	elif _baits.has(bait) and FishingRules.can_use(settings, bait, _get_level()):
		_enter(State.READY)
	else:
		_enter(State.MENU)


# --- Prompt ---------------------------------------------------------------------------------

## Moves the zone of the prompt to the nearest bank, a few times per second.
func _update_zone(delta: float) -> void:
	_search_left -= delta
	if _search_left > 0.0:
		return
	_search_left = SEARCH_SECONDS
	var found := find_water(player.global_position) if _may_fish() else {}
	_zone.enabled = not found.is_empty()
	if _zone.enabled:
		var edge: Vector3 = found["edge"]
		_zone.global_position = Vector3(edge.x, player.global_position.y + 0.9, edge.z)


# --- Looks ----------------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var visual := player.get_node("%Visual") as Node3D
	var body := visual.get_child(0) as Node3D
	var aim := _float_at if state != State.REELING else _get_fish_point()
	var way := aim - player.global_position
	way.y = 0.0
	if way.length() < 0.3:
		way = water["direction"]
	way = way.normalized()
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-TURN_SPEED * delta))

	var pitch := 0.5
	match state:
		State.CHARGING:
			pitch = lerpf(0.7, 1.9, _power)
		State.FLYING, State.WAITING:
			pitch = 0.3
		State.BITE:
			pitch = 0.22
		State.REELING:
			pitch = 0.75 + tension * 0.5 + sin(_time * 31.0) * 0.03 * tension
		State.RESULT:
			pitch = 1.0
	_rod_pitch = lerpf(_rod_pitch, pitch, 1.0 - exp(-(16.0 if state == State.FLYING else 9.0) * delta))

	var is_reeling := state == State.REELING and _is_held()
	_bend(body, "Right", Vector3(0.25 + _rod_pitch * 0.3, 0, 0.06), 1.2)
	_bend(body, "Left", Vector3(0.6, 0, 0.3), 1.25 + (sin(_time * 14.0) * 0.12 if is_reeling else 0.0))
	var forearm := body.get_node("Hips/Spine/ArmRight/ForearmRight") as Node3D
	var palm := forearm.global_transform * Vector3(0, -PALM_REACH * (forearm.get_node("Mesh") as Node3D).scale.y, 0)
	var facing := Basis.looking_at(way)
	_rod.global_transform = Transform3D(facing * Basis(Vector3.RIGHT, _rod_pitch), palm)

	match state:
		State.FLYING:
			var share := 1.0 - clampf(_left / settings.fly_seconds, 0.0, 1.0)
			_rod.bobber.global_position = _fly_from.lerp(_float_at, share) + Vector3.UP * sin(share * PI) * 1.6
		State.WAITING:
			var dip := 0.06 * sin(clampf(_nibble_left / NIBBLE_SECONDS, 0.0, 1.0) * PI)
			_rod.bobber.global_position = _float_at + Vector3.UP * (sin(_time * 2.1) * 0.012 - dip)
		State.BITE:
			_rod.bobber.global_position = _float_at + Vector3.DOWN * (0.13 + sin(_time * 25.0) * 0.02)
		State.REELING:
			_rod.bobber.global_position = _get_fish_point() + Vector3.DOWN * 0.1
	_rod.bobber.visible = state in [State.FLYING, State.WAITING, State.BITE, State.REELING]
	if state == State.RESULT:
		_rod.fish.global_position = _rod.get_tip() + Vector3.DOWN * 1.2
		_rod.fish.rotation.y = visual.rotation.y + sin(_time * 5.0) * 0.5 * exp(-_time * 1.5)


func _get_fish_point() -> Vector3:
	var inward: Vector3 = water["direction"]
	var share := inverse_lerp(settings.land_distance, _start_distance, distance)
	var out := lerpf(settings.land_distance, _bank_distance, clampf(share, 0.0, 1.0))
	return (water["edge"] as Vector3) + inward * out + inward.cross(Vector3.UP) * _side


func _bend(body: Node3D, side: String, arm: Vector3, elbow: float) -> void:
	var bone := body.get_node("Hips/Spine/Arm" + side) as Node3D
	bone.rotation = arm
	(bone.get_node("Forearm" + side) as Node3D).rotation = Vector3(elbow, 0, 0)


## Runs after the camera has set its own distance. The line follows the picture, not the physics steps.
func _process(delta: float) -> void:
	if not is_active() or not is_instance_valid(player):
		return
	var end := _rod.get_tip() + Vector3.DOWN * 0.3
	var sag := 0.02
	if _rod.bobber.visible:
		end = _rod.bobber.get_global_transform_interpolated().origin + Vector3.UP * 0.1
		sag = 0.25 if state == State.WAITING else 0.03
	elif state == State.RESULT:
		end = _rod.fish.get_global_transform_interpolated().origin
	_rod.update_line(end, sag, delta)
	if player.camera == null:
		return
	# A float far away stays visible.
	var lens := player.camera.get_node("%Camera") as Node3D
	_rod.bobber.scale = Vector3.ONE * clampf(lens.global_position.distance_to(_rod.bobber.global_position) / FLOAT_VIEW, 1.0, 3.0)
	var blend := 1.0 - exp(-6.0 * delta)
	player.camera.spring_length = lerpf(player.camera.spring_length, settings.camera_distance, blend)
	if _camera_left > 0.0:
		# Only at the start: after that the player looks around freely.
		_camera_left -= delta
		var inward: Vector3 = water["direction"]
		var yaw := atan2(-inward.x, -inward.z) + settings.camera_side
		player.camera.yaw = wrapf(lerp_angle(player.camera.yaw, yaw, blend), -PI, PI)
		player.camera.pitch = lerpf(player.camera.pitch, settings.camera_pitch, blend)


func _update_hud() -> void:
	var count := floori(GameState.count_item(bait) + 0.0001)
	_info.visible = state != State.MENU and state != State.RESULT
	_info.text = tr("FISHING_BAIT") % [tr("ITEM_" + String(bait).to_upper()), count]
	_bars.visible = state == State.CHARGING or state == State.REELING
	_bars.mode = FishingBars.Mode.POWER if state == State.CHARGING else FishingBars.Mode.TENSION
	_bars.power = _power
	_bars.tension = tension
	_bars.low = settings.tension_low
	_bars.high = settings.tension_high
	_bars.danger = _trouble
	_bars.way = 1.0 - (distance - settings.land_distance) / maxf(_start_distance - settings.land_distance, 0.1)
	var key := "FISHING_HINT_" + (State.keys()[state] as String)
	if state == State.READY and _baits.size() > 1:
		key += "_MORE"
	_hint.visible = state != State.FLYING and state != State.RESULT
	_hint.text = tr(key)
	_hint.modulate = Color(1.0, 0.85, 0.3) if state == State.BITE else Color.WHITE


func _fill_menu() -> void:
	for line in _lines.get_children():
		_lines.remove_child(line)
		line.queue_free()
	for i: int in _baits.size():
		var label := Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var text := tr("FISHING_MENU_LINE") % [
			tr("ITEM_" + String(_baits[i]).to_upper()), floori(GameState.count_item(_baits[i]) + 0.0001),
			tr("FISHING_FOR_" + String(_baits[i]).to_upper())]
		label.text = ("> " if i == _choice else "   ") + text
		label.modulate = Color.WHITE if i == _choice else Color(1, 1, 1, 0.6)
		label.add_theme_font_size_override("font_size", 24)
		_lines.add_child(label)


func _play(sound: AudioStreamPlayer) -> void:
	# Without a sound card nobody hears it, and the engine reports a leak when the game quits meanwhile.
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()
