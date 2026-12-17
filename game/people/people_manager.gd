class_name PeopleManager
extends Node3D
## Knows everybody in people/data and places the people near the player.

const FOLDER: String = "res://people/data"
const PERSON: PackedScene = preload("res://people/person.tscn")
const CREATE_DISTANCE: float = 120.0
const REMOVE_DISTANCE: float = 150.0
const UPDATE_INTERVAL: float = 0.25
## Spreads the work when a whole street comes into view.
const MAX_CREATED_PER_UPDATE: int = 4

@export var player: Player

var _people: Dictionary[StringName, Dictionary] = {}
var _present: Dictionary[StringName, Person] = {}
var _next_line: Dictionary[StringName, int] = {}
var _vehicles: Array[RaycastVehicle] = []
var _since_update: float = INF


func _init() -> void:
	for file in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".json"):
			_load_file(FOLDER.path_join(file))


func _ready() -> void:
	EventBus.player_entered_vehicle.connect(_on_vehicle_entered)
	if player != null and player.is_driving():
		_on_vehicle_entered(player.vehicle)


func _load_file(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary:
		push_error("Not a people file: " + path)
		return
	var people: Array = (data as Dictionary).get("people", [])
	for person: Dictionary in people:
		var id := StringName(str(person.get("id", "")))
		if id.is_empty() or _people.has(id):
			push_error("Missing or double person id '%s' in %s" % [id, path])
			continue
		_people[id] = person


func get_ids() -> Array[StringName]:
	return _people.keys()


## Returns the data of a person, empty when the id is unknown.
func get_person(id: StringName) -> Dictionary:
	return _people.get(id, {})


## The nickname if there is one, otherwise the name. Empty when the id is unknown.
func get_display_name(id: StringName) -> String:
	var person := get_person(id)
	var nickname := str(person.get("nickname", ""))
	return nickname if not nickname.is_empty() else str(person.get("name", ""))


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
	var lines: Array = get_person(id).get("chatter", [])
	if lines.is_empty():
		return ""
	var index: int = _next_line.get(id, 0)
	_next_line[id] = (index + 1) % lines.size()
	return str(lines[index % lines.size()])


## The person in the world, or null when the player is too far away.
func get_present(id: StringName) -> Person:
	return _present.get(id)


func _resolve(id: StringName) -> Transform3D:
	return WorldPoints.resolve(get_person(id).get("at"))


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
			if _present[id].global_position.distance_to(center) > REMOVE_DISTANCE:
				_present[id].queue_free()
				_present.erase(id)
		elif created < MAX_CREATED_PER_UPDATE:
			var at := _resolve(id)
			if at.origin.is_finite() and at.origin.distance_to(center) < CREATE_DISTANCE:
				_create(id, at)
				created += 1


func _create(id: StringName, at: Transform3D) -> void:
	var person: Person = PERSON.instantiate()
	person.name = String(id)
	person.player = player
	person.setup(_people[id], at, get_display_name(id))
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
