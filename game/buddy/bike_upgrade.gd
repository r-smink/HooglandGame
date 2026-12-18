class_name BikeUpgrade
extends Node
## The gift of Willem to his mate. When the hero walks into the bike shop and his bike stands outside by the door,
## Willem rebuilds it into an electric bike: a few words, a dark screen with the sound of his tools, and the bike
## stands ready in front of the shop. It costs nothing. Without the bike he only says that the hero had to come by
## bike, once per visit.

## Willem said these lines, as keys of the translation.
signal said(keys: Array[String])
## The bike is electric and the hero can walk again. `was_repaired` when Willem also fixed what was broken.
signal finished(was_repaired: bool)

## The same layer as the dark screen of the repair at his own door.
const LAYER: int = 60
## Where the rebuilt bike is put down, as seen from the spot in front of the shop door, looking at the building:
## x to the right, -z to the wall. It stands alongside the front.
const BIKE_SPOT := Vector3(2.6, 0, -0.55)
## A line of Willem as a message, for a game without subtitles.
const MESSAGE: String = "%s: \"%s\""
const NAME: String = "Willem"
## The subtitles go on by themselves. If something else takes them over, Willem goes on after this many seconds
## on top of the time that his lines take.
const TALK_SLACK: float = 2.0

var work_seconds: float = WillemBuddy.DATA.work_seconds
var fade_seconds: float = WillemBuddy.DATA.fade_seconds
var greet_seconds: float = WillemBuddy.DATA.greet_seconds
var clock_seconds: float = WillemBuddy.DATA.clock_seconds

var _buddy: Buddy = null
var _is_busy: bool = false
## Willem already said this visit that the bike is missing.
var _has_asked_for_bike: bool = false
var _seconds_inside: float = 0.0
var _was_repaired: bool = false
## The player who is held in place, so nobody else is let go by mistake.
var _held: Player = null
## What happens after the lines of Willem, and how long to wait for it at most.
var _after_talk: Callable = Callable()
var _talk_seconds_left: float = 0.0
var _door: Transform3D = Transform3D(Basis.IDENTITY, Vector3.INF)
var _dark: ColorRect = null
var _sound: AudioStreamPlayer = null


func setup(buddy: Buddy) -> void:
	_buddy = buddy


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Fade"
	layer.layer = LAYER
	add_child(layer)
	_dark = ColorRect.new()
	_dark.name = "Dark"
	_dark.color = Color.BLACK
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.modulate.a = 0.0
	_dark.hide()
	layer.add_child(_dark)
	_sound = AudioStreamPlayer.new()
	_sound.name = "Sound"
	_sound.stream = BikeSounds.get_tinkering()
	add_child(_sound)


func _exit_tree() -> void:
	_release()


## Willem is talking or working, and the hero waits.
func is_busy() -> bool:
	return _is_busy


## The spot in front of the door of the bike shop, looking at the building. Infinite without the shop.
static func get_door() -> Transform3D:
	var home: Dictionary = HomeManager.load_homes().get(WillemBuddy.SHOP, {})
	if home.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	return HomeManager.get_door(home)


## Where the rebuilt bike stands: beside the door, alongside the front of the shop.
static func get_bike_place() -> Transform3D:
	return get_door().translated_local(BIKE_SPOT).rotated_local(Vector3.UP, PI / 2.0)


## The bike of the hero stands close enough to the door of the shop: he came by bike.
func is_bike_near() -> bool:
	if _buddy == null or _buddy.bikes == null or _buddy.bikes.bike == null:
		return false
	# Reading the homes takes long, the door stays where it is.
	if not _door.origin.is_finite():
		_door = get_door()
	var offset := _buddy.bikes.bike.global_position - _door.origin
	return Vector2(offset.x, offset.z).length() <= WillemBuddy.DATA.bike_distance


func _process(delta: float) -> void:
	if not _after_talk.is_null():
		_talk_seconds_left -= delta
		if _talk_seconds_left <= 0.0:
			_go_on()
	if _buddy == null or _buddy.homes == null or _is_busy:
		return
	if _buddy.homes.get_current_home() != WillemBuddy.SHOP:
		_seconds_inside = 0.0
		_has_asked_for_bike = false
		return
	_seconds_inside += delta
	if _seconds_inside >= greet_seconds and WillemBuddy.wants_bike():
		visit()


## The hero stands in the shop. Returns true when Willem starts on the bike. Does nothing when Willem does not wait
## for the bike, when he already works on it, or while somebody else talks.
func visit() -> bool:
	if _is_busy or _buddy == null or not WillemBuddy.wants_bike() or not _can_speak():
		return false
	if not is_bike_near():
		if not _has_asked_for_bike:
			_has_asked_for_bike = true
			_say(["BLOM_NO_BIKE"])
		return false
	_is_busy = true
	_hold()
	_say(["BLOM_GREET", "BLOM_PLAN"], _work)
	return true


func _can_speak() -> bool:
	var player := _buddy.player
	if player != null and (player.is_driving() or not player.can_act()):
		return false
	return _buddy.missions == null or not _buddy.missions.is_talking()


## Willem works behind a dark screen.
func _work() -> void:
	EventBus.message_requested.emit(tr("BLOM_WORKING"))
	_sound.play()
	_dark.show()
	var tween := create_tween()
	tween.tween_property(_dark, "modulate:a", 1.0, fade_seconds)
	tween.tween_interval(work_seconds)
	tween.tween_callback(_rebuild)
	tween.tween_property(_dark, "modulate:a", 0.0, fade_seconds)
	tween.tween_callback(_show_result)


## The bike gets its motor, is fixed for free and stands ready in front of the door.
func _rebuild() -> void:
	var bikes := _buddy.bikes
	_was_repaired = bikes.bike.is_damaged()
	if _was_repaired:
		bikes.bike.repair()
	# The bikes may come from a version of the game without electric bikes.
	if bikes.has_method(&"make_electric"):
		bikes.call(&"make_electric")
	bikes.park(get_bike_place())
	WillemBuddy.finish_bike()
	DayNight.advance(clock_seconds)


func _show_result() -> void:
	_dark.hide()
	var keys: Array[String] = ["BLOM_DONE"]
	if _was_repaired:
		keys.append("BLOM_DONE_REPAIRED")
	keys.append("BLOM_DONE_FREE")
	_say(keys, _finish)


func _finish() -> void:
	_is_busy = false
	_release()
	finished.emit(_was_repaired)


# --- Talking --------------------------------------------------------------------------------

## Willem says the lines, as subtitles when the missions are there and as messages when not. `then` always runs
## once: after the last line, or after the time the lines take when something else took the subtitles over.
func _say(keys: Array[String], then: Callable = Callable()) -> void:
	said.emit(keys)
	var missions := _buddy.missions
	var lines: Array[Dictionary] = []
	var seconds := TALK_SLACK
	for key in keys:
		lines.append({"who": String(WillemBuddy.PERSON), "text": tr(key)})
		seconds += DialogueBox.BASE_SECONDS + tr(key).length() * DialogueBox.SECONDS_PER_CHARACTER
	_after_talk = then
	_talk_seconds_left = seconds
	var is_shown := false
	if missions != null and missions.has_method(&"say_lines"):
		is_shown = missions.call(&"say_lines", lines, _go_on) == true
	elif missions != null and not missions.is_talking():
		var named: Array[Dictionary] = []
		for line in lines:
			named.append({"who": missions.get_display_name(str(line["who"])), "text": missions.get_text(str(line["text"]))})
		missions.hud.dialogue.say(named, _go_on)
		is_shown = true
	if not is_shown:
		for key in keys:
			EventBus.message_requested.emit(MESSAGE % [_get_name(), tr(key)])
		_go_on()


## Runs what waits for the end of the lines, once.
func _go_on() -> void:
	var then := _after_talk
	_after_talk = Callable()
	if then.is_valid():
		then.call()


func _get_name() -> String:
	var shown := _buddy.people.get_display_name(WillemBuddy.PERSON) if _buddy.people != null else ""
	return shown if not shown.is_empty() else NAME


# --- The hero waits -------------------------------------------------------------------------

## The hero cannot walk off or start something else while Willem talks and works.
func _hold() -> void:
	var player := _buddy.player
	if player != null and player.process_mode != Node.PROCESS_MODE_DISABLED:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		_held = player


func _release() -> void:
	if is_instance_valid(_held) and _held.process_mode == Node.PROCESS_MODE_DISABLED:
		_held.process_mode = Node.PROCESS_MODE_INHERIT
	_held = null
