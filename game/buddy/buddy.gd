class_name Buddy
extends Node
## Holds the parts of training together with Willem and gives them the systems they need. The state itself is in
## WillemBuddy. Every part is a script in PARTS with `func setup(buddy: Buddy) -> void`, called before it enters
## the tree.

const GROUP: StringName = &"buddy"
const PARTS: PackedStringArray = [
	"res://buddy/willem_coach.gd",
	"res://buddy/willem_places.gd",
	"res://buddy/bike_upgrade.gd",
]

var player: Player = null
var homes: HomeManager = null
var people: PeopleManager = null
var missions: Missions = null
var gym: Gym = null
var bikes: BikeOwner = null

var _parts: Dictionary[String, Node] = {}


func _ready() -> void:
	add_to_group(GROUP)
	for path in PARTS:
		if not ResourceLoader.exists(path):
			continue
		var part := (load(path) as GDScript).new() as Node
		part.name = path.get_file().get_basename().to_pascal_case()
		part.call(&"setup", self)
		_parts[path.get_file().get_basename()] = part
		add_child(part)


## A part by the name of its file without ".gd", for example "willem_coach". Null when it is not there.
func get_part(part: String) -> Node:
	return _parts.get(part)
