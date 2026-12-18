class_name PoliceScanner
extends Node
## The scanner that Rick puts on the phone: it listens to the radio of Robert and can hack the police system.
## It turns what happens in Police into lines of talk between Robert and the control room, keeps them as a log,
## shows a new line on the screen for a moment and marks Robert on the minimap. The hack is a game on the phone
## (PoliceHack) that brings the wanted level down to one star. Without the app of Rick nothing is heard or shown.

## A line was said: {"time": "14:20", "who": "robert" or "control", "text"}.
signal line_added(line: Dictionary)
signal hack_started(hack: PoliceHack)
## `is_won` is false for a trace that was completed and for a hack that was broken off.
signal hack_finished(is_won: bool)

const GROUP: StringName = &"police_scanner"
## The app of Rick in PhoneState.
const APP: StringName = &"rick"
const KEY: String = "scanner"
const LINES_FILE: String = "res://police/scanner_lines.json"
const STREETS_FILE: String = "res://world/generated/streets.json"
const ROBERT: String = "robert"
const CONTROL: String = "control"
const BLIP: StringName = &"scanner_robert"
const BLIP_COLOR := Color(0.35, 0.6, 1.0)
## Sent through EventBus.game_event when a hack ends: {"won": true}.
const EVENT_HACK: StringName = &"police_hack"
## Start option for a look at the hack without playing up to it: --scanner-demo=<wanted level 2 or 3>.
const DEMO_OPTION: String = "--scanner-demo="
const DEMO_SECONDS: float = 0.3
const HUD_WIDTH: float = 620.0
## To the right of the minimap, above the bars.
const HUD_LEFT: float = 340.0
const HUD_BOTTOM: float = 84.0
const FADE_SECONDS: float = 0.5
const PANEL := Color(0.05, 0.07, 0.09, 0.82)
const ROBERT_COLOR := Color(0.55, 0.75, 1.0)
const CONTROL_COLOR := Color(0.75, 0.8, 0.85)

## Set by setup(), or by a test.
var police: Police = null
var data: PoliceData = preload("res://police/police_data.tres")
## Finds the street of a place. Loaded from the generated world when it is not set.
var streets: StreetIndex = null
## False switches off the line on the screen and the click of the radio. The log in the app goes on.
var is_muted: bool:
	get:
		return _get_state().get("muted") == true
	set(value):
		_get_state()["muted"] = value

var _lines: Dictionary = {}
var _robert_name: String = ""
var _next_line: Dictionary[String, int] = {}
## Lines that wait for their turn on the radio.
var _queue: Array[Dictionary] = []
var _gap_left: float = 0.0
var _time: float = 0.0
## When a kind of line was said last.
var _last_said: Dictionary[String, float] = {}
var _filler_left: float = 0.0
var _filler_count: int = 0
var _hack: PoliceHack = null
var _cooldown_left: float = 0.0
var _blip_left: float = 0.0
var _has_blip: bool = false
var _show_left: float = 0.0
var _demo_level: int = 0
var _demo_left: float = DEMO_SECONDS
var _phone: Phone = null
var _random := RandomNumberGenerator.new()
var _layer: CanvasLayer = null
var _panel: PanelContainer = null
var _label: Label = null
var _sound: AudioStreamPlayer = null


static func find(from: Node) -> PoliceScanner:
	return from.get_tree().get_first_node_in_group(GROUP) as PoliceScanner if from.is_inside_tree() else null


## Called once, before the scanner enters the tree.
func setup(parts: GameParts) -> void:
	police = parts.police
	_phone = parts.phone
	if police != null and police.data != null:
		data = police.data


func _ready() -> void:
	add_to_group(GROUP)
	_random.randomize()
	var lines: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_FILE))
	_lines = lines if lines is Dictionary else {}
	var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(Police.FILE))
	if texts is Dictionary and (texts as Dictionary).get("officer") is Dictionary:
		_robert_name = str(((texts as Dictionary)["officer"] as Dictionary).get("name", ""))
	_filler_left = _random.randf_range(data.scanner_filler_seconds.x, data.scanner_filler_seconds.y)
	_build_hud()
	EventBus.game_event.connect(_on_game_event)
	for option in OS.get_cmdline_user_args():
		if option.begins_with(DEMO_OPTION):
			_demo_level = clampi(option.trim_prefix(DEMO_OPTION).to_int(), data.hack_min_level, WantedLevel.MAX_LEVEL)


func _exit_tree() -> void:
	if _has_blip:
		EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)
		_has_blip = false


func _process(delta: float) -> void:
	step(delta)
	if _demo_level > 0:
		_run_demo(delta)


# The radio

func is_installed() -> bool:
	return PhoneState.has_app(APP)


## What was said, oldest first: {"time", "who", "text"}.
func get_log() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var stored: Variant = _get_state().get("log")
	if stored is Array:
		for line: Variant in stored:
			if line is Dictionary:
				lines.append(line)
	return lines


## The name on screen of who talks: Robert or the control room.
func get_speaker(who: String) -> String:
	if who == ROBERT:
		return _robert_name
	return tr("SCANNER_CONTROL")


## The street at a place, empty when there is none close by or the world has no streets.
func get_street(at: Vector3) -> String:
	if streets == null:
		streets = StreetIndex.load_from(STREETS_FILE) if FileAccess.file_exists(STREETS_FILE) else StreetIndex.new()
	return streets.get_street(at) if at.is_finite() else ""


## Lines that wait for their turn.
func get_waiting() -> int:
	return _queue.size()


## Says everything that waits at once. For tests and for the end of a session.
func flush() -> void:
	while not _queue.is_empty():
		_publish(_queue.pop_front())
	_gap_left = 0.0


## One step of time: the radio, the calm talk on patrol, the hack and the mark on the minimap.
func step(delta: float) -> void:
	_time += delta
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_step_hack(delta)
	_step_hud(delta)
	if not is_installed():
		_queue.clear()
		_show_blip(false)
		return
	_gap_left -= delta
	if not _queue.is_empty() and _gap_left <= 0.0:
		_publish(_queue.pop_front())
		_gap_left = data.scanner_gap_seconds
	_step_filler(delta)
	_blip_left -= delta
	if _blip_left <= 0.0:
		_blip_left = data.scanner_blip_seconds
		_show_blip(true)


func _on_game_event(event: StringName, info: Dictionary) -> void:
	if not is_installed():
		return
	match event:
		Police.EVENT_CRIME:
			_on_crime(info)
		Police.EVENT_RESPONDING:
			_say("responding", info)
		Police.EVENT_SPOTTED:
			_say_once("spotted", info)
		Police.EVENT_LOST_SIGHT:
			_say_once("lost_sight", info)
		Police.EVENT_SEARCHING:
			_say_once("searching", info)
		Police.EVENT_STANDING:
			if not _get_place(info).is_empty():
				_say_once("standing", info)
		Police.EVENT_ARREST:
			_say("arrest", info)
		Police.EVENT_LOWERED:
			if str(info.get("reason", "")) == "hack":
				_say("hacked")
		Police.EVENT_CLEARED:
			_on_cleared(str(info.get("reason", "")))


func _on_crime(info: Dictionary) -> void:
	var kind := str(info.get("kind", ""))
	var crimes: Dictionary = _lines.get("crimes", {})
	if not crimes.has(kind):
		return
	var pool := "crime"
	match str(info.get("witness", "")):
		"resident":
			pool = "crime_witness"
		"robert":
			pool = "crime_seen"
	_say(pool, info, {"crime": str(crimes[kind])})
	var from := int(info.get("from", 0))
	var level := int(info.get("level", 0))
	if from > 0 and level > from:
		_say("level_up", info, {"level": str(level)})


func _on_cleared(reason: String) -> void:
	_last_said.clear()
	match reason:
		"lost":
			_say("lost")
			_say("patrol")
		"arrest":
			# The talk of the arrest was already on the radio.
			pass
		"respray", "passed_out":
			_say(reason)
			_say("patrol")
		_:
			_say("ended")
	_filler_left = _random.randf_range(data.scanner_filler_seconds.x, data.scanner_filler_seconds.y)


## Something that Robert does not report again within a while.
func _say_once(kind: String, info: Dictionary) -> void:
	if _time - _last_said.get(kind, -INF) < data.scanner_repeat_seconds:
		return
	_last_said[kind] = _time
	_say(kind, info)


## Puts the next variant of a kind of line on the radio. A variant is one line or a short talk, every line starts
## with "R: " for Robert or "M: " for the control room.
func _say(kind: String, info: Dictionary = {}, values: Dictionary = {}) -> void:
	var pool: Array = _lines.get(kind, [])
	if pool.is_empty():
		return
	var index: int = _next_line.get(kind, _random.randi() % pool.size())
	_next_line[kind] = index + 1
	var variant: Variant = pool[index % pool.size()]
	var place := _get_place(info)
	values["place"] = place if not place.is_empty() else str(_lines.get("unknown_place", ""))
	for line: Variant in (variant if variant is Array else [variant]):
		var text := str(line).format(values)
		var who := CONTROL if text.begins_with("M: ") else ROBERT
		_queue.append({"who": who, "text": text.trim_prefix("M: ").trim_prefix("R: ")})


## The street of the place of an event.
func _get_place(info: Dictionary) -> String:
	if not info.has("x") or not info.has("z"):
		return ""
	return get_street(Vector3(float(info["x"]), 0.0, float(info["z"])))


func _publish(line: Dictionary) -> void:
	var minutes := floori(DayNight.get_hour() * 60.0)
	line["time"] = "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]
	var state := _get_state()
	var stored: Array = state["log"] if state.get("log") is Array else []
	stored.append(line)
	while stored.size() > data.scanner_log_size:
		stored.pop_front()
	state["log"] = stored
	line_added.emit(line)
	if is_muted:
		return
	_label.text = "%s: %s" % [get_speaker(str(line["who"])), str(line["text"])]
	_label.add_theme_color_override(&"font_color", ROBERT_COLOR if line["who"] == ROBERT else CONTROL_COLOR)
	_show_left = data.scanner_show_seconds
	# Back to the height of one line, the panel grows upwards from there.
	_panel.offset_top = -HUD_BOTTOM
	_panel.offset_bottom = -HUD_BOTTOM
	_play(ScannerSounds.get_click())


## Calm talk while nobody is wanted, now and then.
func _step_filler(delta: float) -> void:
	if police == null or police.get_level() > 0 or police.is_arresting() or not _queue.is_empty():
		return
	_filler_left -= delta
	if _filler_left > 0.0:
		return
	_filler_left = _random.randf_range(data.scanner_filler_seconds.x, data.scanner_filler_seconds.y)
	_filler_count += 1
	var at := police.get_robert_position()
	if _filler_count % maxi(data.scanner_position_every, 1) == 0 and not get_street(at).is_empty():
		_say("position", {"x": at.x, "z": at.z})
	else:
		_say("filler")


## Robert on the minimap while nobody is wanted. During a chase the police shows him itself.
func _show_blip(is_on: bool) -> void:
	var at := police.get_robert_position() if police != null and is_instance_valid(police) else Vector3.INF
	var is_shown := is_on and at.is_finite() and police.get_level() == 0
	if is_shown:
		EventBus.blip_changed.emit(BLIP, at, BLIP_COLOR)
	elif _has_blip:
		EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)
	_has_blip = is_shown


# The hack

## Whether a hack can start now: the app is there, the wanted level is high enough and the system is not on guard.
func can_hack() -> bool:
	return get_hack_block().is_empty()


## Why a hack cannot start: "app", "level", "busy" or "cooldown". Empty when it can.
func get_hack_block() -> StringName:
	if not is_installed():
		return &"app"
	if police == null or police.get_level() < data.hack_min_level or police.is_arresting():
		return &"level"
	if _hack != null:
		return &"busy"
	if _cooldown_left > 0.0:
		return &"cooldown"
	return &""


## Seconds until the next try.
func get_cooldown_left() -> float:
	return _cooldown_left


## The hack that runs, or null.
func get_hack() -> PoliceHack:
	return _hack


## Starts the game. Null when it cannot start. A seed of 0 or more gives the same game every time.
func start_hack(random_seed: int = -1) -> PoliceHack:
	if not can_hack():
		return null
	_hack = PoliceHack.new(data, police.get_level(), random_seed)
	hack_started.emit(_hack)
	return _hack


## The player presses in the game. Returns true when a lock opened.
func press_hack() -> bool:
	if _hack == null or not _hack.is_running() or _hack.is_pausing():
		return false
	var is_hit := _hack.press()
	_play(ScannerSounds.get_hit() if is_hit else ScannerSounds.get_miss())
	if not _hack.is_running():
		_finish_hack()
	return is_hit


## The phone is put away during the hack: that counts as a failed try.
func abort_hack() -> void:
	if _hack != null:
		_end_hack(false, true)


func _step_hack(delta: float) -> void:
	if _hack == null:
		return
	if police == null or police.is_arresting() or police.get_level() < data.hack_min_level:
		# Caught or already free: nothing left to hack.
		_end_hack(false, false)
		return
	_hack.update(delta)
	if not _hack.is_running():
		_finish_hack()


func _finish_hack() -> void:
	var is_won := _hack.state == PoliceHack.State.WON
	if is_won:
		is_won = police.lower_wanted(data.hack_target_level, &"hack")
	_end_hack(is_won, true)


func _end_hack(is_won: bool, is_noticed: bool) -> void:
	_hack = null
	_cooldown_left = data.hack_cooldown_seconds if is_won else data.hack_fail_cooldown_seconds
	if is_noticed:
		_play(ScannerSounds.get_win() if is_won else ScannerSounds.get_lose())
		if not is_won:
			_say("hack_failed")
	EventBus.game_event.emit(EVENT_HACK, {"won": is_won})
	hack_finished.emit(is_won)


# The line on the screen

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "ScannerHud"
	_layer.layer = 3
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.name = "Line"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = HUD_LEFT
	_panel.offset_right = HUD_LEFT + HUD_WIDTH
	_panel.offset_bottom = -HUD_BOTTOM
	_panel.offset_top = -HUD_BOTTOM
	_panel.hide()
	_layer.add_child(_panel)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = HUD_WIDTH - 24.0
	_label.add_theme_font_size_override(&"font_size", 17)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = -14.0
	add_child(_sound)


## The line that is on the screen now, empty when there is none.
func get_shown_line() -> String:
	return _label.text if _show_left > 0.0 else ""


func _step_hud(delta: float) -> void:
	_show_left = maxf(_show_left - delta, 0.0)
	if is_muted or not is_installed():
		_show_left = 0.0
	_panel.visible = _show_left > 0.0
	_panel.modulate.a = clampf(_show_left / FADE_SECONDS, 0.0, 1.0)


func _play(sound: AudioStreamWAV) -> void:
	if is_muted or _sound == null:
		return
	_sound.stream = sound
	_sound.play()


## Installs the app, makes the hero wanted and opens the hack, to look at it.
func _run_demo(delta: float) -> void:
	_demo_left -= delta
	if _demo_left > 0.0 or police == null:
		return
	PhoneState.install_app(APP)
	if police.get_level() < _demo_level:
		EventBus.crime_committed.emit(&"robbery", police.player.global_position if police.player != null else Vector3.ZERO)
		_demo_left = data.repeat_seconds + 0.1
		return
	_demo_level = 0
	if _phone != null:
		_phone.open(&"rick_police")
		var app := _phone.get_app(&"rick_police")
		if app != null and app.has_method(&"start_hack"):
			app.call(&"start_hack")


## A save can be damaged or edited.
func _get_state() -> Dictionary:
	if not GameState.extra.get(KEY) is Dictionary:
		GameState.extra[KEY] = {}
	return GameState.extra[KEY]
