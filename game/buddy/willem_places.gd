class_name WillemPlaces
extends Node
## Where Willem stands: at home, in the gym nearest to the player after he asked the hero along, or in the bike
## shop while he waits for the bike. Also puts the gyms and the bike shop on the map while he waits there.
##
## He never moves in view of the player: a move waits until the player is somewhere else. A mission that
## needs him finds him where he is, and he goes home as soon as the player does not see it.

const BLIP_SHOP: StringName = &"willem_shop"
## With the id of the gym.
const BLIP_GYM: String = "willem_%s"
const BLIP_COLOR := Color(0.95, 0.45, 0.8)
const UPDATE_INTERVAL: float = 0.5
## Closer than this the player sees Willem, as long as his body is in the world.
const VIEW_DISTANCE: float = 60.0

var _buddy: Buddy = null
var _gyms: Array[StringName] = []
## The world point of the front door of every gym and of the bike shop, by home id.
var _doors: Dictionary[StringName, Variant] = {}
## The gym that Willem waits in, empty when he is not in a gym.
var _gym: StringName = &""
## The world point that Willem was moved to, empty when he is at his usual place.
var _point: StringName = &""
## Only used without Missions, which knows it better.
var _is_mission_running: bool = false
var _blips: Dictionary[StringName, Vector3] = {}
var _since_update: float = 0.0


func setup(buddy: Buddy) -> void:
	_buddy = buddy
	var homes := HomeManager.load_homes()
	for gym in Gym.load_machines():
		_gyms.append(gym)
		_doors[gym] = homes[gym]["door"]
	var shop: Dictionary = homes.get(WillemBuddy.SHOP, {})
	_doors[WillemBuddy.SHOP] = shop.get("door", "door_%s" % WillemBuddy.SHOP)


func _ready() -> void:
	EventBus.game_event.connect(_on_game_event)
	EventBus.mission_started.connect(_on_mission_started)
	EventBus.mission_finished.connect(_on_mission_ended)
	EventBus.mission_failed.connect(_on_mission_failed)
	EventBus.time_changed.connect(_on_time_changed)
	# A loaded game: he stands there before anybody is created. The map may not listen yet.
	_update_place()
	_update_blips.call_deferred()


func _exit_tree() -> void:
	for blip in _blips:
		if _blips[blip].is_finite():
			EventBus.blip_changed.emit(blip, Vector3.INF, Color.WHITE)
	_blips.clear()
	if not _point.is_empty() and is_instance_valid(_buddy) and is_instance_valid(_buddy.people):
		_buddy.people.clear_place(WillemBuddy.PERSON)
	_point = &""


func _physics_process(delta: float) -> void:
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		refresh()


## Brings the place of Willem and the map in step with WillemBuddy. Runs twice per second and after every event.
func refresh() -> void:
	_since_update = 0.0
	_update_place()
	_update_blips()


## The gym that Willem waits in, empty when he is not in a gym.
func get_gym() -> StringName:
	return _gym if not _point.is_empty() and _point == get_gym_point(_gym) else &""


## The world point where Willem stands in a gym.
static func get_gym_point(gym: StringName) -> StringName:
	return StringName("home_%s_%s" % [gym, WillemBuddy.GYM_SPOT])


## The world point where Willem stands in the bike shop.
static func get_shop_point() -> StringName:
	return StringName("home_%s_%s" % [WillemBuddy.SHOP, WillemBuddy.SHOP_SPOT])


# --- Place -----------------------------------------------------------------------------------

func _update_place() -> void:
	var people := _buddy.people
	if people == null:
		return
	var wanted := _get_wanted()
	if wanted == _point:
		return
	# Somebody else plays Willem: nothing of this exists, so there is nothing to keep up for the eye.
	if _is_seen() and WillemBuddy.is_available():
		return
	_point = wanted
	if wanted.is_empty():
		people.clear_place(WillemBuddy.PERSON)
	else:
		people.set_place(WillemBuddy.PERSON, wanted)


## The world point where Willem belongs now, empty for his usual place.
func _get_wanted() -> StringName:
	var place := WillemBuddy.get_place()
	if place != WillemBuddy.Place.GYM:
		_gym = &""
	if not WillemBuddy.is_available() or _is_in_mission():
		return &""
	if place == WillemBuddy.Place.GYM:
		_choose_gym()
		return get_gym_point(_gym) if not _gym.is_empty() else &""
	if place == WillemBuddy.Place.SHOP and _has_point(get_shop_point()):
		return get_shop_point()
	return &""


## There are two gyms and one Willem: he is in the nearest one. He changes only when the player cannot see it.
func _choose_gym() -> void:
	var nearest := _find_nearest_gym()
	if _gym.is_empty() or not _has_point(get_gym_point(_gym)):
		_gym = nearest
	elif nearest != _gym and not _is_player_in_gym() and not _is_seen():
		_gym = nearest


## Empty when no gym has a spot for him.
func _find_nearest_gym() -> StringName:
	var nearest: StringName = &""
	var shortest := INF
	for gym in _gyms:
		var door := WorldPoints.resolve(_doors[gym]).origin
		if not door.is_finite() or not _has_point(get_gym_point(gym)):
			continue
		# Inside, the player is high above the door.
		var offset := door - _buddy.player.global_position if _buddy.player != null else Vector3.ZERO
		var distance := Vector2(offset.x, offset.z).length()
		if nearest.is_empty() or distance < shortest:
			nearest = gym
			shortest = distance
	return nearest


func _has_point(point: StringName) -> bool:
	return WorldPoints.resolve(point).origin.is_finite()


func _is_player_in_gym() -> bool:
	var homes := _buddy.homes
	return homes != null and homes.is_inside() and homes.get_current_home() in _gyms


## True when the body of Willem is in the world, near the player.
func _is_seen() -> bool:
	if _buddy.player == null:
		return false
	var person := _buddy.people.get_present(WillemBuddy.PERSON)
	return person != null and person.global_position.distance_to(_buddy.player.global_position) < VIEW_DISTANCE


func _is_in_mission() -> bool:
	if _buddy.missions != null:
		return _buddy.missions.run != null
	return _is_mission_running


# --- Map -------------------------------------------------------------------------------------

func _update_blips() -> void:
	var is_waiting_in_gym := WillemBuddy.is_invited() and not WillemBuddy.has_trained_today()
	for gym in _gyms:
		_set_blip(StringName(BLIP_GYM % gym), WorldPoints.resolve(_doors[gym]).origin if is_waiting_in_gym else Vector3.INF)
	_set_blip(BLIP_SHOP, WorldPoints.resolve(_doors[WillemBuddy.SHOP]).origin if WillemBuddy.wants_bike() else Vector3.INF)


## `at` is infinite to take the blip away.
func _set_blip(blip: StringName, at: Vector3) -> void:
	if _blips.get(blip, Vector3.INF) == at:
		return
	_blips[blip] = at
	EventBus.blip_changed.emit(blip, at, BLIP_COLOR)


# --- Events ----------------------------------------------------------------------------------

func _on_game_event(event: StringName, _data: Dictionary) -> void:
	if event in [WillemBuddy.EVENT_INVITED, WillemBuddy.EVENT_TRAINED, WillemBuddy.EVENT_MATE, WillemBuddy.EVENT_EBIKE]:
		refresh()


func _on_mission_started(_mission: StringName) -> void:
	_is_mission_running = true
	refresh()


func _on_mission_ended(_mission: StringName) -> void:
	_is_mission_running = false
	refresh()


func _on_mission_failed(_mission: StringName, _reason: String) -> void:
	_on_mission_ended(_mission)


## The invite ends at midnight.
func _on_time_changed(_hour: float) -> void:
	refresh()
