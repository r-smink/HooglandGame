class_name PeopleManager
extends Node3D
## Knows everybody in people/data and places the people near the player.

const FOLDER: String = "res://people/data"
## The farmer, for when he plays the role of the hero. Not a person of his own.
const FARMER_FILE: String = "res://people/data/boone.json"
## Who has walked their path, in GameState.extra.
const WALKED_KEY: String = "walked_paths"
const EYE_SHARE: float = 0.9
const PERSON: PackedScene = preload("res://people/person.tscn")
const CREATE_DISTANCE: float = 120.0
const REMOVE_DISTANCE: float = 150.0
const UPDATE_INTERVAL: float = 0.25
## Spreads the work when a whole street comes into view.
const MAX_CREATED_PER_UPDATE: int = 4

@export var player: Player

var _people: Dictionary[StringName, Dictionary] = load_people()
var _farmer: Dictionary = _load_json(FARMER_FILE).get("farmer", {})
var _present: Dictionary[StringName, Person] = {}
## Where somebody is for now instead of the usual place, by id: what WorldPoints.resolve() accepts.
var _places: Dictionary[StringName, Variant] = {}
var _next_line: Dictionary[StringName, int] = {}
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


## Who can be chosen as the hero, besides Boone.
func get_playable() -> Array[StringName]:
	var playable: Array[StringName] = []
	for id in _people:
		if bool(_people[id].get("playable", false)) and str(_people[id].get("kind", "adult")) == "adult":
			playable.append(id)
	return playable


## Returns the data of the role itself, also when Boone plays it. Empty when the id is unknown.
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
	var person := _farmer if actor == Cast.BOONE else get_person(actor)
	var names := PackedStringArray()
	for key: String in ["nickname", "name"]:
		var text := str(person.get(key, ""))
		if not text.is_empty() and text not in names:
			names.append(text)
	return names


## The data of a role with the body and the lines of who plays it.
func _get_cast_data(id: StringName) -> Dictionary:
	var person := get_person(id)
	if Cast.get_actor(id) == id or person.is_empty():
		return person
	return person.merged(_farmer, true)


## True when the flags and finished missions put somebody in the world.
func is_around(id: StringName) -> bool:
	var person := get_person(id)
	return ((not person.has("appears_with") or _has_happened(person["appears_with"]))
			and not (person.has("disappears_with") and _has_happened(person["disappears_with"])))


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
## so Boone in that role is a visitor who waits next to the front door.
func _resolve(id: StringName) -> Transform3D:
	if is_moved(id):
		return WorldPoints.resolve(_places[id])
	var person := get_person(id)
	if Cast.get_actor(id) != id:
		var place := HomeManager.get_visitor_place(StringName(str(person.get("household", ""))))
		if place.origin.is_finite():
			return place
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
		if _present.has(id):
			if _present[id].global_position.distance_to(center) > REMOVE_DISTANCE or not is_around(id):
				_present[id].queue_free()
				_present.erase(id)
		elif created < MAX_CREATED_PER_UPDATE and is_around(id):
			var at := _resolve(id)
			if at.origin.is_finite() and at.origin.distance_to(center) < CREATE_DISTANCE:
				_create(id, at)
				created += 1


func _create(id: StringName, at: Transform3D) -> void:
	var person: Person = PERSON.instantiate()
	person.name = String(id)
	person.player = player
	var data := _get_cast_data(id)
	if is_moved(id):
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
	var hero: Dictionary = _farmer if Cast.get_hero() == Cast.BOONE else get_person(Cast.get_hero())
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
