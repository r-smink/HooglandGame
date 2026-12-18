class_name HarryPool
extends Node3D
## Harry (fictional) chills at "Zwembad Hoogland", the swimming spot on the Vijver van Emiclaer: he lies on his back on
## a towel with his sunglasses on, a cool box beside him. He is there from story_16 on ("appears_with" in his people
## data) and says little.
## - The mission harry_01 "Ruilhandel" (his LSD-zegel for a Glock and rounds) is only on its chain while the hero
##   carries a tab; this part takes it off otherwise, like JorritEvening does with the hours.
## - Before the trade, without a tab, he says something dry. After the trade, talking to him opens his bag of
##   rounds (HarryShop).
## A part of GameParts. Numbers, points and lines in harry/harry.json.

const FILE: String = "res://harry/harry.json"
const VISUAL: String = "Visual"
const GLASSES_PATH: String = "Hips/Spine/Head/Glasses"
const LENS_NAME: String = "Lens"

static var _data: Dictionary = {}

var player: Player = null
var people: PeopleManager = null
var missions: Missions = null

var _shop: HarryShop = null
var _towel: Node3D = null
var _since_update: float = INF
var _next_line: Dictionary[String, int] = {}


static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a data file: " + FILE)
	return _data


static func get_person() -> StringName:
	return StringName(str(get_data().get("person", "harry")))


static func get_mission_id() -> StringName:
	return StringName(str(get_data().get("mission", "harry_01")))


static func get_tab() -> StringName:
	return StringName(str(get_data().get("tab", "lsd_tab")))


static func get_section(key: String) -> Dictionary:
	var section: Variant = get_data().get(key)
	return section if section is Dictionary else {}


## The trade is offered while the hero carries a tab and has not traded yet. The mission book checks story_16.
static func may_offer() -> bool:
	return GameState.count_item(get_tab()) >= 1.0 and not GameState.is_finished(get_mission_id())


func setup(parts: GameParts) -> void:
	player = parts.player
	people = parts.people
	missions = parts.missions


func _ready() -> void:
	_shop = HarryShop.new()
	_shop.name = "Shop"
	_shop.settings = load(str(get_data().get("pistol_data", "res://airgun/data/pistol.tres"))) as PistolData
	add_child(_shop)
	if missions != null:
		missions.talk_handlers.append(_on_talk)
	EventBus.inventory_changed.connect(func(item: StringName, _count: float) -> void:
		if item == get_tab():
			update.call_deferred())
	EventBus.mission_finished.connect(func(_id: StringName) -> void: update.call_deferred())
	EventBus.mission_failed.connect(func(_id: StringName, _reason: String) -> void: update.call_deferred())
	update.call_deferred()


func _exit_tree() -> void:
	if missions != null and is_instance_valid(missions):
		missions.talk_handlers.erase(_on_talk)


func _process(delta: float) -> void:
	_since_update += delta
	if _since_update >= float(get_data().get("update_seconds", 0.5)):
		update()
	_pose_lying()


func update() -> void:
	_since_update = 0.0
	_update_offer()
	_update_towel()


func get_shop() -> HarryShop:
	return _shop


## True while the trade can be started by talking to Harry.
func is_offered() -> bool:
	if missions == null or missions.book == null or missions.run != null:
		return false
	for mission in missions.book.get_available():
		if StringName(str(mission.get("id", ""))) == get_mission_id():
			return true
	return false


# --- Offer --------------------------------------------------------------------------------------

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
	var is_wanted := may_offer() or (missions.run != null and missions.run.mission == mission)
	if is_wanted == is_listed:
		return
	if is_wanted:
		listed.append(mission)
		book.chains[chain] = listed
	else:
		listed.erase(mission)
	if missions.is_inside_tree() and missions.run == null:
		# The markers and blips follow the book.
		missions.call(&"_update_offers")


# --- Talking ------------------------------------------------------------------------------------

## Asked before a mission starts: the trade goes by the mission, everything else is answered here.
func _on_talk(id: StringName) -> bool:
	if id != get_person() or missions == null or missions.run != null or is_offered():
		return false
	if GameState.is_finished(get_mission_id()):
		missions.say_lines([{"who": String(id), "text": _next("shop")}], _shop.open)
	elif _is_tab_in_a_safe():
		missions.say_lines([{"who": String(id), "text": _next("tab_in_safe")}])
	else:
		missions.say_lines([{"who": String(id), "text": _next("no_tab")}])
	return true


## Says the lines of a kind one after the other.
func _next(kind: String) -> String:
	var lines: Array = get_section("lines").get(kind, [])
	if lines.is_empty():
		return ""
	var index: int = _next_line.get(kind, 0)
	_next_line[kind] = index + 1
	return str(lines[index % lines.size()])


func _is_tab_in_a_safe() -> bool:
	var safes: Variant = GameState.extra.get(Safe.KEY, {})
	if safes is Dictionary:
		for household: Variant in safes:
			if Safe.count_item(StringName(str(household)), get_tab()) >= 1.0:
				return true
	return false


# --- The spot -----------------------------------------------------------------------------------

func _is_here() -> bool:
	return people != null and people.get_present(get_person()) != null


## The towel and the cool box lie there while Harry does and the player is near.
func _update_towel() -> void:
	var place := WorldPoints.resolve(str(get_data().get("point", "harry_pool")))
	var is_near := _is_here() and player != null and place.origin.is_finite() \
			and player.global_position.distance_to(place.origin) < float(get_data().get("props_distance", 120.0))
	if is_near and _towel == null:
		_towel = _build_towel()
		add_child(_towel)
		var person := people.get_present(get_person())
		_towel.global_transform = Transform3D(place.basis, Vector3(place.origin.x, person.global_position.y, place.origin.z))
	elif not is_near and _towel != null:
		_towel.queue_free()
		_towel = null


func _build_towel() -> Node3D:
	var root := Node3D.new()
	root.name = "Towel"
	var towel := get_section("towel")
	var size: Array = towel.get("size", [0.95, 1.95])
	var colors: Array = towel.get("colors", ["#e04f3c", "#f4efe2"])
	var stripes := maxi(int(towel.get("stripes", 5)), 1)
	var length := float(size[1])
	for index in stripes:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(float(size[0]), 0.012, length / stripes)
		_add_box(root, stripe, Color(str(colors[index % colors.size()])),
				Vector3(0, 0.006, -length * 0.5 + length * (index + 0.5) / stripes))
	var cool := get_section("cool_box")
	var offset: Array = cool.get("offset", [0.85, -0.6])
	var box_size: Array = cool.get("size", [0.45, 0.32, 0.3])
	var body := BoxMesh.new()
	body.size = Vector3(float(box_size[0]), float(box_size[1]), float(box_size[2]))
	var at := Vector3(float(offset[0]), float(box_size[1]) * 0.5, float(offset[1]))
	_add_box(root, body, Color(str(cool.get("color", "#2f7fbf"))), at)
	var lid := BoxMesh.new()
	lid.size = Vector3(float(box_size[0]) + 0.02, 0.04, float(box_size[2]) + 0.02)
	_add_box(root, lid, Color(str(cool.get("lid", "#f2f2f2"))), at + Vector3(0, float(box_size[1]) * 0.5, 0))
	return root


static func _add_box(parent: Node3D, mesh: BoxMesh, color: Color, at: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


## Harry lies on his back on the towel, feet towards the water. The body of the person stands where the people
## manager put it; only the visual is laid down, every frame after the person moved it.
func _pose_lying() -> void:
	if not _is_here():
		return
	var person := people.get_present(get_person())
	var visual := person.get_node_or_null(VISUAL) as Node3D
	if visual == null:
		return
	_add_sunglasses(visual)
	var lying := get_section("lying")
	var place := WorldPoints.resolve(str(get_data().get("point", "harry_pool")))
	var turn := Basis(Vector3.UP, place.basis.get_euler().y)
	var ahead := turn * Vector3.FORWARD
	var feet := place.origin + ahead * float(lying.get("feet_ahead", 0.85))
	var at := Vector3(feet.x, person.global_position.y + float(lying.get("lift", 0.13)), feet.z)
	var lying_basis := turn * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(visual.scale)
	visual.global_transform = Transform3D(lying_basis, at)


## The glasses of his look get dark lenses: sunglasses.
func _add_sunglasses(visual: Node3D) -> void:
	var glasses := visual.get_node_or_null(GLASSES_PATH) as Node3D
	if glasses == null or glasses.has_node(LENS_NAME + "0"):
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(str(get_data().get("lens_color", "#141416")))
	material.roughness = 0.15
	material.metallic_specular = 0.9
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var lens_mesh := SphereMesh.new()
		lens_mesh.radius = 0.026
		lens_mesh.height = 0.052
		lens_mesh.radial_segments = 10
		lens_mesh.rings = 4
		lens_mesh.material = material
		var lens := MeshInstance3D.new()
		lens.name = LENS_NAME + str(index)
		lens.mesh = lens_mesh
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x := 0.037
		lens.transform = Transform3D(Basis.from_scale(Vector3(1.0, 0.82, 0.18)),
				Vector3(side * x, PersonBuilder.EYE_HEIGHT, -0.1 + 4.0 * x * x - 0.002))
		glasses.add_child(lens)
