class_name PeopleManager
extends Node3D
## Knows everybody in people/data and places the people near the player.

const FOLDER: String = "res://people/data"
## What Henk brings along when he stands in for the hero: his body, his names and his lines at the door.
const STAND_IN_KEYS: Array[String] = ["name", "nickname", "kind", "model", "look", "gait", "holds"]
## The lines of Henk when he stands in for the hero, instead of his chatter at the farm.
const VISIT_CHATTER_KEY: String = "visit_chatter"
## Who has walked their path, in GameState.extra.
const WALKED_KEY: String = "walked_paths"
const EYE_SHARE: float = 0.9
const PERSON: PackedScene = preload("res://people/person.tscn")
const CREATE_DISTANCE: float = 120.0
const REMOVE_DISTANCE: float = 150.0
const UPDATE_INTERVAL: float = 0.25
## Spreads the work when a whole street comes into view.
const MAX_CREATED_PER_UPDATE: int = 4
## Where somebody is in the evening instead of the usual place: {"at": a world point, "hours": [from, until]}.
## Henk stands on the yard by day and at the table in the kitchen of the farmhouse in the evening.
const EVENING_KEY: String = "evening"
## Closer than this the player sees somebody, who then stays where he is until the player has gone.
const VIEW_DISTANCE: float = 60.0

@export var player: Player
## The mission system, to know when Henk is wanted at the door of the hero. Found through its group when not set.
var missions: Missions = null

var _people: Dictionary[StringName, Dictionary] = load_people()
var _present: Dictionary[StringName, Person] = {}
## Where somebody is for now instead of the usual place, by id: what WorldPoints.resolve() accepts.
var _places: Dictionary[StringName, Variant] = {}
var _next_line: Dictionary[StringName, int] = {}
## Who is at the evening place now (true) or at the usual place (false). Missing: as the clock says.
var _at_evening: Dictionary[StringName, bool] = {}
var _vehicles: Array[RaycastVehicle] = []
var _since_update: float = INF


func _ready() -> void:
	EventBus.player_entered_vehicle.connect(_on_vehicle_entered)
	EventBus.flag_set.connect(_on_progress)
	EventBus.mission_finished.connect(_on_progress)
	if player != null and player.is_driving():
		_on_vehicle_entered(player.vehicle)


## Everybody in people/data by id. Needs no manager, so menus can use it.
static func load_people() -> Dictionary[StringName, Dictionary]:
	var people: Dictionary[StringName, Dictionary] = {}
	for file in DirAccess.get_files_at(FOLDER):
		if not file.ends_with(".json"):
			continue
		for person: Dictionary in _load_json(FOLDER.path_join(file)).get("people", []):
			var id := StringName(str(person.get("id", "")))
			if id.is_empty() or people.has(id):
				push_error("Missing or double person id '%s' in %s" % [id, file])
				continue
			people[id] = person
	return people


static func _load_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("Not a people file: " + path)
	return {}


func get_ids() -> Array[StringName]:
	return _people.keys()


## Who can be chosen as the hero. Henk, the farmer, is not.
func get_playable() -> Array[StringName]:
	var playable: Array[StringName] = []
	for id in _people:
		if bool(_people[id].get("playable", false)) and str(_people[id].get("kind", "adult")) == "adult":
			playable.append(id)
	return playable


## Returns the data of the role itself, also when Henk plays it. Empty when the id is unknown.
func get_person(id: StringName) -> Dictionary:
	return _people.get(id, {})


## Name of who plays a role: the nickname if there is one, otherwise the name. Empty when the id is unknown.
func get_display_name(id: StringName) -> String:
	var names := _get_names(Cast.get_actor(id))
	return "" if names.is_empty() else names[0]


## The names of the hero, the one on screen first. Meant for Cast.swap_names().
func get_hero_names() -> PackedStringArray:
	return _get_names(Cast.get_hero())


func _get_names(actor: StringName) -> PackedStringArray:
	var person := get_person(actor)
	var names := PackedStringArray()
	for key: String in ["nickname", "name"]:
		var text := str(person.get(key, ""))
		if not text.is_empty() and text not in names:
			names.append(text)
	return names


## The data of a role with the body and the lines of who plays it. The role of the hero keeps its id, home and
## place, and gets the body, the names and the visitor lines of Henk.
func _get_cast_data(id: StringName) -> Dictionary:
	var person := get_person(id)
	var actor := get_person(Cast.get_actor(id))
	if Cast.get_actor(id) == id or person.is_empty() or actor.is_empty():
		return person
	var data := person.duplicate()
	for key in STAND_IN_KEYS:
		data.erase(key)
		if actor.has(key):
			data[key] = actor[key]
	data["chatter"] = actor.get(VISIT_CHATTER_KEY, actor.get("chatter", []))
	return data


## True when the flags and finished missions put somebody in the world. Henk only comes to the door of the hero
## when a mission needs him there, see is_stand_in_needed().
func is_around(id: StringName) -> bool:
	if Cast.is_stand_in(id) and not is_stand_in_needed():
		return false
	return _is_in_story(id)


func _is_in_story(id: StringName) -> bool:
	var person := get_person(id)
	return ((not person.has("appears_with") or _has_happened(person["appears_with"]))
			and not (person.has("disappears_with") and _has_happened(person["disappears_with"])))


## True when a mission needs the own role of the hero, which Henk then plays at the door of the hero: the running
## mission has that role in it, or without a running mission one that can be started begins with that role.
## Without the mission system (menus, tests) Henk is always welcome there.
func is_stand_in_needed() -> bool:
	var system := _find_missions()
	if system == null or system.book == null:
		return true
	var role := Cast.get_hero()
	if system.run != null:
		return _has_role(system.run.mission, role)
	for mission in system.book.get_available():
		if StringName(str(mission["start"].get("person", ""))) == role and not MissionBook.is_own(mission):
			return true
	return false


func _find_missions() -> Missions:
	if missions != null or not is_inside_tree():
		return missions
	return get_tree().get_first_node_in_group(Missions.GROUP) as Missions


## True when a mission starts with the role, talks to it or lets it speak.
static func _has_role(mission: Dictionary, role: StringName) -> bool:
	if MissionBook.is_own(mission):
		return false
	var start: Dictionary = mission.get("start", {})
	if StringName(str(start.get("person", ""))) == role:
		return true
	var lines: Array = mission.get("intro", []) + mission.get("outro", [])
	for step: Dictionary in mission.get("steps", []):
		if StringName(str(step.get("person", ""))) == role:
			return true
		lines.append_array(step.get("lines", []))
	for line: Variant in lines:
		if line is Dictionary and StringName(str((line as Dictionary).get("who", ""))) == role:
			return true
	return false


static func _has_happened(flag_or_mission: Variant) -> bool:
	var id := StringName(str(flag_or_mission))
	return GameState.has_flag(id) or GameState.is_finished(id)


## Where somebody is, also when the person is not created. People whose home has not registered
## its spots yet are at their front door. Returns INF when the position is unknown.
func get_person_position(id: StringName) -> Vector3:
	if _present.has(id):
		return _present[id].global_position
	var at := _resolve(id).origin
	if not at.is_finite():
		at = WorldPoints.resolve("door_" + str(get_person(id).get("household", ""))).origin
	return at


## The next chatter line of somebody.
func get_chatter(id: StringName) -> String:
	var lines: Array = _get_cast_data(id).get("chatter", [])
	if lines.is_empty():
		return ""
	var index: int = _next_line.get(id, 0)
	_next_line[id] = (index + 1) % lines.size()
	return str(lines[index % lines.size()])


## The person in the world, or null when the player is too far away.
func get_present(id: StringName) -> Person:
	return _present.get(id)


## Puts somebody at another place for now: the name of a world point, or coordinates as in the people files.
## This goes before the usual place, the path and the stroll. The person moves at once, also in view of the
## player. As long as the point is unknown the person is at the usual place.
func set_place(id: StringName, point: Variant) -> void:
	if _places.has(id) and typeof(_places[id]) == typeof(point) and _places[id] == point:
		return
	_places[id] = point
	_move(id)


## Brings somebody back to the usual place.
func clear_place(id: StringName) -> void:
	if _places.has(id):
		_places.erase(id)
		_move(id)


## The place given with set_place(), or null when somebody is at the usual place.
func get_place(id: StringName) -> Variant:
	return _places.get(id)


## True when a place given with set_place() is where somebody is now.
func is_moved(id: StringName) -> bool:
	return _places.has(id) and WorldPoints.resolve(_places[id]).origin.is_finite()


## Somebody who stands somewhere else than where the body is, is created again in the next step.
func _move(id: StringName) -> void:
	var person := get_present(id)
	if person == null:
		return
	remove_child(person)
	person.queue_free()
	_present.erase(id)
	_since_update = INF


## The place of somebody, or the end of the path that was walked before. The hero lives at home,
## so Henk in that role is a visitor who waits next to the front door.
func _resolve(id: StringName) -> Transform3D:
	if is_moved(id):
		return WorldPoints.resolve(_places[id])
	var person := get_person(id)
	if Cast.is_stand_in(id):
		var place := HomeManager.get_visitor_place(StringName(str(person.get("household", ""))))
		if place.origin.is_finite():
			return place
	if is_at_evening_place(id):
		return WorldPoints.resolve((person[EVENING_KEY] as Dictionary)["at"])
	var at := WorldPoints.resolve(person.get("at"))
	if not _has_walked(id) or not at.origin.is_finite():
		return at
	for point: Variant in person.get("path", []):
		var next := WorldPoints.resolve(point).origin
		if next.is_finite():
			next.y = at.origin.y
			var step := next - at.origin
			at = Transform3D(Basis(Vector3.UP, atan2(-step.x, -step.z)), next)
	return at


## True when somebody stands at the evening place now. A place given with set_place() goes before it.
func is_at_evening_place(id: StringName) -> bool:
	return bool(_at_evening[id]) if _at_evening.has(id) else _wants_evening_place(id)


## True when the clock says the evening place, and that place is known.
func _wants_evening_place(id: StringName) -> bool:
	var evening: Variant = get_person(id).get(EVENING_KEY)
	if not evening is Dictionary:
		return false
	return (PhoneCalls.is_in_hours(DayNight.get_hour(), (evening as Dictionary).get("hours"))
			and WorldPoints.resolve((evening as Dictionary).get("at")).origin.is_finite())


## Follows the clock between the usual place and the evening place. Somebody the player sees stays until the
## player has gone, so nobody vanishes in view.
func _update_evening(id: StringName, center: Vector3) -> void:
	if not get_person(id).has(EVENING_KEY):
		return
	var wanted := _wants_evening_place(id)
	if not _at_evening.has(id):
		_at_evening[id] = wanted
		return
	if _at_evening[id] == wanted:
		return
	var body := get_present(id)
	if body != null and body.global_position.distance_to(center) < VIEW_DISTANCE:
		return
	_at_evening[id] = wanted
	_move(id)


func _has_walked(id: StringName) -> bool:
	return (GameState.extra.get(WALKED_KEY, []) as Array).has(String(id))


## Looks in the next step who comes and goes.
func _on_progress(_id: StringName) -> void:
	_since_update = INF


func _physics_process(delta: float) -> void:
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		_since_update = 0.0
		update_present()


## Creates people near the player and removes those far away.
func update_present() -> void:
	if player == null:
		return
	var center := player.global_position
	var created := 0
	for id in _people:
		_update_evening(id, center)
		if _present.has(id):
			# Henk at the door only leaves when the player is gone, not in the middle of a goodbye.
			if _present[id].global_position.distance_to(center) > REMOVE_DISTANCE or not _is_in_story(id):
				_present[id].queue_free()
				_present.erase(id)
		elif created < MAX_CREATED_PER_UPDATE and is_around(id) and not _is_elsewhere(id):
			var at := _resolve(id)
			if at.origin.is_finite() and at.origin.distance_to(center) < CREATE_DISTANCE:
				_create(id, at)
				created += 1


## Henk is one man: while he is in the world at the farm, he is not also at the door of the hero, and the other
## way around. The farm and the homes lie far apart, so the player never sees him leave.
func _is_elsewhere(id: StringName) -> bool:
	if id == Cast.HENK:
		return _present.has(Cast.get_hero()) and Cast.is_stand_in(Cast.get_hero())
	return Cast.is_stand_in(id) and _present.has(Cast.HENK)


func _create(id: StringName, at: Transform3D) -> void:
	var person: Person = PERSON.instantiate()
	person.name = String(id)
	person.player = player
	var data := _get_cast_data(id)
	if is_moved(id) or is_at_evening_place(id):
		# No path and no stroll from a place that is not their own.
		data = data.duplicate()
		data.erase("path")
		data.erase("walk")
	elif data.has("path"):
		if _has_walked(id):
			data = data.duplicate()
			data.erase("path")
		else:
			var walked: Array = GameState.extra.get_or_add(WALKED_KEY, [])
			walked.append(String(id))
	var hero := get_person(Cast.get_hero())
	person.player_eyes = PersonVisual.get_height(hero.get("look", {}), "adult") * EYE_SHARE
	person.setup(data, at, get_display_name(id))
	for vehicle in _vehicles:
		if is_instance_valid(vehicle):
			person.ignore_vehicle(vehicle)
	_present[id] = person
	add_child(person)


## Vehicles never touch people. A vehicle only moves after the player got in.
func _on_vehicle_entered(vehicle: RaycastVehicle) -> void:
	if vehicle in _vehicles:
		return
	_vehicles.append(vehicle)
	for id in _present:
		_present[id].ignore_vehicle(vehicle)
