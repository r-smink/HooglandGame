class_name JorritEvening
extends Node3D
## The evening of "Blauw hartje" (mission jorrit_night_01): Jorrit lies on his belly on the lawn of his back garden,
## the outdoor stove burns, and Hanna and Hugo are inside, asleep, never in the garden or at the door.
## - The mission is only offered between the hours in FILE (20:00 to 02:00): outside them this part takes it off its
##   chain in the mission book, so it is not offered and sends no message. Never when the hero is Jorrit himself.
##   The start option --mission= still starts it at any hour.
## - While the mission is offered or runs, Jorrit lies at point `jorrit_garden` and the children are in their rooms.
## - The fire burns until the work step at `jorrit_stove` is done, then it smokes for a while.
## - The trip game starts by itself when its step begins; after a lost game E at the garden tries again.
## - The kept tab can be taken later from the action menu, outside missions: see TabTrip (a child of this part).
## A part of GameParts.

const FILE: String = "res://jorrit/jorrit_evening.json"
const VISUAL: String = "Visual"
const TRIP_GAME: StringName = &"trip_hole"

static var _data: Dictionary = {}

var player: Player = null
var people: PeopleManager = null
var missions: Missions = null
var host: MinigameHost = null

var _stove: JorritStove = null
## People moved by this part, to send back when the evening is over.
var _placed: Array[StringName] = []
var _since_update: float = INF
## The step index of the trip that was started by itself, so a lost game is not forced again.
var _auto_trip_step: int = -1
var _tab_trip: TabTrip = null


# --- Data ---------------------------------------------------------------------------------------

static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a data file: " + FILE)
	return _data


static func get_mission_id() -> StringName:
	return StringName(str(get_data().get("mission", "jorrit_night_01")))


static func get_person() -> StringName:
	return StringName(str(get_data().get("person", "jorrit")))


static func get_section(key: String) -> Dictionary:
	var section: Variant = get_data().get(key)
	return section if section is Dictionary else {}


## True in the hours of the evening, which run past midnight.
static func is_evening(hour: float) -> bool:
	return PhoneCalls.is_in_hours(hour, get_data().get("hours"))


## Nobody visits himself: the hero Jorrit never gets this mission.
static func is_for_hero(hero: StringName) -> bool:
	return hero != StringName(str(get_data().get("not_for_hero", "jorrit")))


## The mission may be offered now: the right hero and the right hour. The mission book decides the rest.
static func may_offer(hero: StringName, hour: float) -> bool:
	return is_for_hero(hero) and is_evening(hour)


# --- Part of the game ---------------------------------------------------------------------------

func setup(parts: GameParts) -> void:
	player = parts.player
	people = parts.people
	missions = parts.missions
	host = parts.get_part("minigame_host") as MinigameHost


func _ready() -> void:
	_tab_trip = TabTrip.new()
	_tab_trip.name = "TabTrip"
	_tab_trip.player = player
	_tab_trip.missions = missions
	_tab_trip.host = host
	_tab_trip.numbers = get_section("free_trip")
	add_child(_tab_trip)
	EventBus.time_changed.connect(func(_hour: float) -> void: update())
	EventBus.mission_started.connect(func(_id: StringName) -> void:
		_auto_trip_step = -1
		update.call_deferred())
	EventBus.mission_failed.connect(func(_id: StringName, _reason: String) -> void: update.call_deferred())
	EventBus.mission_finished.connect(_on_mission_finished)


func _exit_tree() -> void:
	_release_people()


func _process(delta: float) -> void:
	_since_update += delta
	if _since_update >= float(get_data().get("update_seconds", 0.5)):
		update()
	_pose_lying()
	_try_auto_trip()


## Looks at the clock and the missions: offers the mission or not, and sets up or clears the garden.
func update() -> void:
	_since_update = 0.0
	_update_offer()
	var is_wanted := is_scene_wanted()
	_update_people(is_wanted)
	_update_stove(is_wanted)


## True while the mission runs.
func is_running() -> bool:
	return missions != null and missions.run != null \
			and StringName(str(missions.run.mission.get("id", ""))) == get_mission_id()


## True while the mission can be started now.
func is_offered() -> bool:
	if missions == null or missions.book == null or missions.run != null:
		return false
	for mission in missions.book.get_available():
		if StringName(str(mission.get("id", ""))) == get_mission_id():
			return true
	return false


## The garden is set: Jorrit on the lawn, the fire, the children inside.
func is_scene_wanted() -> bool:
	return is_for_hero(GameState.hero) and (is_running() or is_offered())


## The fire burns until the hero has put it out.
func is_fire_wanted() -> bool:
	if not is_running():
		return is_scene_wanted()
	var work := _find_step("work")
	return work < 0 or missions.run.step_index <= work


func get_stove() -> JorritStove:
	return _stove


func get_tab_trip() -> TabTrip:
	return _tab_trip


# --- Offer --------------------------------------------------------------------------------------

## Puts the mission on its chain in the hours of the evening and takes it off outside them.
func _update_offer() -> void:
	if missions == null or missions.book == null:
		return
	var book := missions.book
	var mission: Dictionary = book.by_id.get(get_mission_id(), {})
	if mission.is_empty():
		return
	var chain := str(mission.get("chain", ""))
	var listed: Array = book.chains.get(chain, [])
	var is_listed := listed.has(mission)
	var is_wanted := may_offer(GameState.hero, DayNight.get_hour())
	if is_wanted == is_listed:
		return
	if is_wanted:
		listed.append(mission)
		book.chains[chain] = listed
	else:
		listed.erase(mission)
	if missions.is_inside_tree() and missions.run == null:
		# The markers, blips and the start message follow the book.
		missions.call(&"_update_offers")


# --- People -------------------------------------------------------------------------------------

func _update_people(is_wanted: bool) -> void:
	if people == null:
		return
	if not is_wanted:
		_release_people()
		return
	_place(get_person(), str(get_data().get("garden_point", "jorrit_garden")))
	var children := get_section("children")
	for child: String in children:
		_place(StringName(child), str(children[child]))


func _place(id: StringName, point: String) -> void:
	if id == GameState.hero:
		return
	people.set_place(id, point)
	if not _placed.has(id):
		_placed.append(id)


func _release_people() -> void:
	if people != null and is_instance_valid(people):
		for id in _placed:
			people.clear_place(id)
	_placed.clear()


## Jorrit lies on his belly in the grass, his head towards the stove. The body of the person stands where the
## people manager put it; only the visual is laid down, every frame after the person moved it.
func _pose_lying() -> void:
	var person_id := get_person()
	if people == null or not _placed.has(person_id):
		return
	var person := people.get_present(person_id)
	var visual := person.get_node_or_null(VISUAL) as Node3D if person != null else null
	if visual == null:
		return
	var lying := get_section("lying")
	var place := WorldPoints.resolve(str(get_data().get("garden_point", "jorrit_garden")))
	var turn := Basis(Vector3.UP, place.basis.get_euler().y + deg_to_rad(float(lying.get("turn_degrees", -36.0))))
	var ahead := turn * Vector3.FORWARD
	var feet := place.origin - ahead * float(lying.get("feet_back", 0.9))
	var at := Vector3(feet.x, person.global_position.y + float(lying.get("lift", 0.13)), feet.z)
	var lying_basis := turn * Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(visual.scale)
	visual.global_transform = Transform3D(lying_basis, at)


# --- Stove --------------------------------------------------------------------------------------

## The stove is there while the garden is set and the player is near.
func _update_stove(is_wanted: bool) -> void:
	var place := WorldPoints.resolve(str(get_data().get("stove_point", "jorrit_stove")))
	var distance := 0.0
	if player != null and place.origin.is_finite():
		distance = Vector2(player.global_position.x - place.origin.x, player.global_position.z - place.origin.z).length()
	var reach := float(get_data().get("props_distance", 120.0))
	var is_near := is_wanted and place.origin.is_finite() and distance < reach
	if is_near and _stove == null:
		_stove = JorritStove.new()
		_stove.name = "Stove"
		_stove.numbers = get_section("fire")
		add_child(_stove)
		_stove.global_transform = place
	elif not is_near and _stove != null and (not is_wanted or distance > reach * 1.2):
		_stove.queue_free()
		_stove = null
	if _stove != null and is_fire_wanted() != _stove.is_burning():
		_stove.set_burning(is_fire_wanted())


# --- The trip -----------------------------------------------------------------------------------

## The hero takes the tab and is in the triphole at once: the game opens by itself when its step begins.
func _try_auto_trip() -> void:
	if not is_running() or missions.is_talking():
		return
	var step := missions.run.get_step()
	if StringName(str(step.get("minigame", ""))) != TRIP_GAME or _auto_trip_step == missions.run.step_index:
		return
	if host == null and is_inside_tree():
		host = MinigameHost.find(self)
	if host == null or host.is_playing():
		return
	_auto_trip_step = missions.run.step_index
	host.play(TRIP_GAME, step.get("params", {}))


func _on_mission_finished(id: StringName) -> void:
	if id == get_mission_id():
		EventBus.message_requested.emit(tr("JORRIT_TAB_SAFE"))
	_auto_trip_step = -1
	update.call_deferred()


## The index of the first step of a type in the running mission, -1 when there is none.
func _find_step(type: String) -> int:
	var steps: Array = missions.run.mission.get("steps", [])
	for index in steps.size():
		if str((steps[index] as Dictionary).get("type", "")) == type:
			return index
	return -1
