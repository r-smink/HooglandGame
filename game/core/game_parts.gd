class_name GameParts
extends Node
## Gives small systems the managers they need, without a line per system in main.gd. Every script in PARTS that
## exists is created as a child, in this order, and gets `func setup(parts: GameParts) -> void` before it enters
## the tree.

const GROUP: StringName = &"game_parts"
const PARTS: PackedStringArray = [
	"res://phone/phone.gd",
	"res://phone/phone_inbox.gd",
	"res://missions/friend_calls.gd",
	"res://chess/rick_chess.gd",
	"res://nightshop/night_shops.gd",
	"res://police/police_scanner.gd",
	"res://kenn/salmon_evenings.gd",
	"res://smoking/smoking.gd",
	"res://economy/fuel_stations.gd",
	"res://navigation/navigation.gd",
	"res://ui/action_wheel.gd",
	"res://minigames/minigame_host.gd",
	"res://festival/festival.gd",
	"res://scooter/scooter_parts.gd",
	"res://jorrit/jorrit_evening.gd",
	"res://jorben/jorben_visits.gd",
	"res://trailer/trailer_owner.gd",
	"res://harry/harry_pool.gd",
]

var player: Player = null
var camera: FollowCamera = null
var hud: Hud = null
var homes: HomeManager = null
var people: PeopleManager = null
var missions: Missions = null
var economy: Economy = null
var police: Police = null
var traffic: Traffic = null
var streamer: WorldStreamer = null
var vehicles: Array[RaycastVehicle] = []
## Set when the part "phone" is created.
var phone: Phone = null

var _parts: Dictionary[String, Node] = {}


static func find(from: Node) -> GameParts:
	return from.get_tree().get_first_node_in_group(GROUP) as GameParts if from.is_inside_tree() else null


func _ready() -> void:
	add_to_group(GROUP)
	for path in PARTS:
		if not ResourceLoader.exists(path):
			continue
		var part := (load(path) as GDScript).new() as Node
		part.name = path.get_file().get_basename().to_pascal_case()
		if part is Phone:
			phone = part
		part.call(&"setup", self)
		_parts[path.get_file().get_basename()] = part
		add_child(part)


## A part by the name of its file without ".gd", for example "night_shops". Null when it is not there.
func get_part(part: String) -> Node:
	return _parts.get(part)
