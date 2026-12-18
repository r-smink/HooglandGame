class_name TabTrip
extends Node
## The kept LSD-zegel, taken from the action menu ("Zegel nemen", action `take_tab`, only shown while the hero carries
## one): one tab is gone and the hero is in the triphole at once, outside any mission. Winning climbs out; losing
## ends the trip too, a little softer: the hero comes to, still a bit dizzy for a few seconds (the slow spiral of the
## trip, faint and fading, nothing flashes). Not during a mission, not while driving, not while lying down.
## Numbers in jorrit/jorrit_evening.json, section "free_trip". Made and fed by JorritEvening.

const ACTION: StringName = &"take_tab"
const ITEM: StringName = &"lsd_tab"
const GAME: StringName = &"trip_hole"
const LAYER: int = 39

var player: Player = null
var missions: Missions = null
var host: MinigameHost = null
var numbers: Dictionary = {}

var _is_tripping: bool = false
var _dizzy: TripSwirl = null
var _dizzy_left: float = 0.0
var _layer: CanvasLayer = null


func _ready() -> void:
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION)
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	add_child(_layer)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		take()


func is_tripping() -> bool:
	return _is_tripping


func is_dizzy() -> bool:
	return _dizzy != null


## Why the hero cannot take a tab now, as a key of nl.po. Empty when it is fine.
func get_refusal() -> String:
	if GameState.count_item(ITEM) < 1.0:
		return "TAB_NONE"
	if missions != null and missions.run != null:
		return "TAB_NOT_IN_MISSION"
	if player != null and (player.is_driving() or not player.can_act()):
		return "TAB_NOT_NOW"
	if _get_host() == null or _get_host().is_playing() or _is_tripping:
		return "TAB_NOT_NOW"
	return ""


## Takes one tab and starts the trip. Returns false, with a message, when that is not possible now.
func take() -> bool:
	var refusal := get_refusal()
	if not refusal.is_empty():
		EventBus.message_requested.emit(tr(refusal))
		return false
	if not _get_host().play(GAME, numbers.get("params", {}), _on_trip_over):
		return false
	GameState.take_item(ITEM)
	_is_tripping = true
	EventBus.message_requested.emit(tr("TAB_TAKEN"))
	return true


func _get_host() -> MinigameHost:
	if host == null and is_inside_tree():
		host = MinigameHost.find(self)
	return host


func _on_trip_over(won: bool) -> void:
	_is_tripping = false
	EventBus.message_requested.emit(tr("TAB_TRIP_WON" if won else "TAB_TRIP_LOST"))
	if not won:
		_start_dizzy()


## The last of the spiral, faint, fading away over a few seconds.
func _start_dizzy() -> void:
	if _dizzy == null:
		_dizzy = TripSwirl.new()
		_dizzy.name = "Dizzy"
		_layer.add_child(_dizzy)
	_dizzy_left = float(numbers.get("dizzy_seconds", 6.0))
	_dizzy.depth = 0.2
	_dizzy.shown_depth = 0.2


func _process(delta: float) -> void:
	if _dizzy == null:
		return
	_dizzy_left -= delta
	var seconds := maxf(float(numbers.get("dizzy_seconds", 6.0)), 0.1)
	_dizzy.set_opacity(float(numbers.get("dizzy_opacity", 0.35)) * clampf(_dizzy_left / seconds, 0.0, 1.0))
	if _dizzy_left <= 0.0:
		_dizzy.queue_free()
		_dizzy = null
