class_name HomeManager
extends Node3D
## Homes that can be entered. Interiors are built 300 m above the real building, one at a time.
## Data is in homes.json: the door, the sign, the spots and the place to save the game, in meters from the
## entrance door, where -Z goes into the building.

## The player used a door that is closed, see set_door_closed().
signal door_tried(household: StringName)

const FILE: String = "res://homes/homes.json"
## One JSON file per shop, in the same format, with "plan": the script that builds its interior.
const SHOP_FOLDER: String = "res://homes/shops"
const HEIGHT: float = 300.0
## Above this height the player is inside.
const INSIDE_HEIGHT: float = 200.0
const LOAD_DISTANCE: float = 60.0
const UNLOAD_DISTANCE: float = 80.0
const UPDATE_INTERVAL: float = 0.3
const FADE_SECONDS: float = 0.25
const BLOCKS: Array[StringName] = [&"degraaf", &"tolsma", &"supermarket"]
## Where a hero without any home would start. Never with valid data.
const FALLBACK_POINT: StringName = &"farm_house"
## The farm of Henk has no interior, so the notebook to save the game stands against the front of the house:
## x, y, z, yaw. The hero may save and keep things there too.
const FARM_SAVE_POINT: Array[float] = [-1196.08, 0.0, 753.94, -35.0]
## His safe stands beside it.
const FARM_SAFE: Array[float] = [-1195.56, 0.0, 754.3, -35.0]
## Beside the front door, in meters from the door spot.
const VISITOR_OFFSET := Vector3(2.1, 0, -0.2)
## The car of the hero, in meters from the start: on the other side of the door than the visitor.
const PARKING_OFFSET := Vector3(5.0, 0, -2.0)
## Lamps with this meta keep their light when the interior goes dark.
const KEEP_LIGHT: StringName = &"keep_light"
const BASE_ENERGY: StringName = &"base_energy"
const BASE_COLOR: StringName = &"base_color"
## What screens, tubes and letters that give light themselves keep of it when the lamps are off.
const DARK_GLOW: float = 0.16
## The board beside a door that says open or closed: height above the ground, and from how far it is drawn.
const SIGN_HEIGHT: float = 1.35
const SIGN_RANGE: float = 70.0

@export var player: Player
@export var environment: Environment
@export var camera_distance: float = 2.5
## Hides the world below the floor.
@export var camera_far: float = 150.0

var _homes: Dictionary[StringName, Dictionary] = {}
var _interior: Node3D = null
var _interior_home: StringName = &""
var _building: HomeFurniture = null
var _building_home: StringName = &""
var _task: int = -1
var _inside: StringName = &""
var _is_in_apartment: bool = false
var _is_moving: bool = false
var _since_update: float = INF
var _outside_camera: Dictionary[String, float] = {}
var _hidden_suns: Array[DirectionalLight3D] = []
var _safe_menu: SafeMenu = null
var _door_zones: Dictionary[StringName, Interactable] = {}
## Household to the prompt of its closed door.
var _closed_doors: Dictionary[StringName, String] = {}
var _door_signs: Dictionary[StringName, Label3D] = {}
var _lamp_share: float = 1.0
var _ambient_share: float = 1.0
var _dark_environment: Environment = null
var _dark_glow: StandardMaterial3D = null

@onready var _fade: ColorRect = %Fade
## The lamps cast no shadows, so the player gets a soft spot below the feet.
@onready var _shadow: MeshInstance3D = %Shadow


## Household id to its data from homes.json.
static func load_homes() -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for household: String in data:
		result[StringName(household)] = data[household]
	for file in ResourceLoader.list_directory(SHOP_FOLDER):
		if file.ends_with(".json"):
			var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHOP_FOLDER.path_join(file)))
			for shop: String in shops:
				result[StringName(shop)] = shops[shop]
	return result


## Household of a hero. The hero always lives at an own address: somebody without one (an unknown id, or "boone"
## of an old save) gets the home of Cast.DEFAULT_HERO. The farm belongs to Henk and is nobody's home.
static func get_household(hero: StringName) -> StringName:
	var people := PeopleManager.load_people()
	var household := StringName(str((people.get(hero, {}) as Dictionary).get("household", "")))
	if household.is_empty():
		household = StringName(str((people.get(Cast.DEFAULT_HERO, {}) as Dictionary).get("household", "")))
	return household


## Where a hero starts and wakes up: outside, on foot, at the own front door and looking away from the house.
## Only with broken data, when even the default hero has no home, it is the yard of the farm.
static func get_home_start(hero: StringName) -> Transform3D:
	var home: Dictionary = load_homes().get(get_household(hero), {})
	if home.is_empty():
		return WorldPoints.resolve(FALLBACK_POINT)
	return get_door(home).rotated_local(Vector3.UP, PI)


## Where the car of a hero is parked: next to the start, alongside the front of the house.
static func get_home_parking(hero: StringName) -> Transform3D:
	return get_home_start(hero).translated_local(PARKING_OFFSET).rotated_local(Vector3.UP, PI / 2.0)


## Where a visitor waits: outside, next to the front door, looking at the street. Infinite for an unknown household.
static func get_visitor_place(household: StringName) -> Transform3D:
	var home: Dictionary = load_homes().get(household, {})
	if home.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	return get_door(home).translated_local(VISITOR_OFFSET).rotated_local(Vector3.UP, PI)


## The spot in front of a door, looking at the building. `home` comes from load_homes().
static func get_door(home: Dictionary) -> Transform3D:
	var at := WorldPoints.resolve(home["door"]).origin
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(home["yaw"]))), at)


## Plain data of an interior, safe to call in a thread.
static func create_plan(household: StringName) -> HomeFurniture:
	var plan: HomeFurniture
	var home: Dictionary = load_homes().get(household, {})
	if home.has("plan"):
		var script: GDScript = load(str(home["plan"]))
		plan = script.new()
		plan.call("build", household)
	elif household in BLOCKS:
		var block := BlockPlans.new()
		block.build(household)
		plan = block
	else:
		var house := HousePlans.new()
		house.build(household)
		plan = house
	if home.has("save_point"):
		var at: Array = home["save_point"]
		plan.save_point(at[0], at[1], at[2], at[3])
	if home.has("safe"):
		var at: Array = home["safe"]
		plan.safe(at[0], at[1], at[2], at[3])
	if home.has("ammo_crate"):
		var at: Array = home["ammo_crate"]
		plan.ammo_crate(at[0], at[1], at[2], at[3])
	return plan


func _ready() -> void:
	_homes = load_homes()
	for household in _homes:
		var spots: Dictionary = _homes[household]["spots"]
		for spot: String in spots:
			WorldPoints.register(StringName("home_%s_%s" % [household, spot]), get_spot(household, spot))
		_add_outside_door(household)
	_add_farm_save_point()
	_safe_menu = SafeMenu.new()
	_safe_menu.get_locked = _get_mission_goods
	add_child(_safe_menu)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not _inside.is_empty():
		_leave_look()


func is_inside() -> bool:
	return not _inside.is_empty()


## Household whose building the player is in, or empty.
func get_current_home() -> StringName:
	return _inside


## The door outside, for the map.
func get_entrance(household: StringName) -> Vector3:
	return _get_door(household).origin if _homes.has(household) else Vector3.INF


## True inside a shop, where the air rifle may be aimed.
func is_in_shop() -> bool:
	return is_inside() and _homes[_inside].get("shop", false)


## True while the screen fades and the player is moved in or out.
func is_moving() -> bool:
	return _is_moving


## The interior that is built now, or null. It is the one of the home the player is in, or of the nearest door.
func get_interior() -> Node3D:
	return _interior


func get_interior_home() -> StringName:
	return _interior_home


## Closes the outside door of a home, or opens it again. A closed door shows `prompt`, already translated, and
## sends door_tried instead of letting the player in. enter() and leave() always work.
func set_door_closed(household: StringName, is_closed: bool, prompt: String = "") -> void:
	if not _door_zones.has(household):
		return
	if is_closed:
		_closed_doors[household] = prompt
	else:
		_closed_doors.erase(household)
	_door_zones[household].prompt_key = prompt if is_closed else _get_door_prompt(household)


func is_door_closed(household: StringName) -> bool:
	return _closed_doors.has(household)


## A small lit board beside a door, for "open" and "gesloten". An empty text takes it away.
func set_door_sign(household: StringName, text: String, color: Color = Color.WHITE) -> void:
	if not _door_zones.has(household):
		return
	if not _door_signs.has(household):
		if text.is_empty():
			return
		_door_signs[household] = _create_door_sign(household)
	var board := _door_signs[household]
	board.visible = not text.is_empty()
	if board.text != text:
		board.text = text
	board.modulate = color


## Dims the interior the player is in: the share of the light of the lamps and of the room itself that is left,
## 1.0 for normal. The window shows the sky of the hour. Normal again when the player leaves.
func set_light(lamps: float, ambient: float) -> void:
	_lamp_share = lamps
	_ambient_share = ambient
	_apply_light()


func is_dark() -> bool:
	return _lamp_share < 1.0 or _ambient_share < 1.0


## Opens the safe of a home, or of the farm with Safe.FARM.
func open_safe(household: StringName) -> void:
	if not _is_moving:
		_safe_menu.open(household)


func get_safe_menu() -> SafeMenu:
	return _safe_menu


## How many of an item the player carries for the running mission.
func _get_mission_goods(item: StringName) -> float:
	var missions := get_tree().get_first_node_in_group(Missions.GROUP) as Missions
	return missions.get_carried(item) if missions != null else 0.0


func get_spot(household: StringName, spot: String) -> Transform3D:
	var at: Array = _homes[household]["spots"][spot]
	return _get_interior_transform(household) * Transform3D(
			Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))


func enter(household: StringName) -> void:
	if _is_moving or not _homes.has(household) or player.is_driving():
		return
	_is_moving = true
	await _fade_to(1.0)
	await _ensure_interior(household)
	if is_inside():
		_set_outside()
	var spot := get_spot(household, "entrance")
	_move_player(spot.origin, spot.basis.get_euler().y)
	_update_inside()
	await _fade_to(0.0)
	_is_moving = false


func leave() -> void:
	if _is_moving or _inside.is_empty():
		return
	_is_moving = true
	await _fade_to(1.0)
	var door := _get_door(_inside)
	_move_player(door.origin, door.basis.get_euler().y + PI)
	_update_inside()
	await _fade_to(0.0)
	_is_moving = false


func _process(delta: float) -> void:
	if player == null:
		return
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_building()
	_since_update += delta
	if _since_update >= UPDATE_INTERVAL:
		_since_update = 0.0
		_update_wanted()
	_shadow.visible = is_inside() and player.is_on_floor()
	if not is_inside():
		return
	_shadow.global_position = player.get_global_transform_interpolated().origin + Vector3.UP * 0.035
	if player.camera != null:
		# In a corner the camera can end up in the head of the player.
		var visual: Node3D = player.get_node("%Visual")
		visual.visible = player.camera.get_hit_length() > 0.7


func _physics_process(_delta: float) -> void:
	if player == null or _is_moving:
		return
	_update_inside()
	if not is_inside():
		return
	var local := _get_interior_transform(_inside).affine_inverse() * player.global_position
	if local.y < -2.0:
		var spot := get_spot(_inside, "entrance")
		_move_player(spot.origin, spot.basis.get_euler().y)
	_update_apartment(local)


# --- Interiors ------------------------------------------------------------------------------

func _get_door(household: StringName) -> Transform3D:
	return get_door(_homes[household])


func _get_interior_transform(household: StringName) -> Transform3D:
	return _get_door(household).translated(Vector3.UP * HEIGHT)


func _get_distance(household: StringName) -> float:
	var offset := _get_door(household).origin - player.global_position
	return Vector2(offset.x, offset.z).length()


func _find_nearest() -> StringName:
	var nearest: StringName = &""
	for household in _homes:
		if nearest.is_empty() or _get_distance(household) < _get_distance(nearest):
			nearest = household
	return nearest


func _update_wanted() -> void:
	if is_inside() or _is_moving or _task >= 0:
		return
	var nearest := _find_nearest()
	if _get_distance(nearest) < LOAD_DISTANCE:
		if _interior_home != nearest:
			_start_building(nearest)
	elif not _interior_home.is_empty() and _get_distance(_interior_home) > UNLOAD_DISTANCE:
		_remove_interior()


func _start_building(household: StringName) -> void:
	_building_home = household
	_task = WorkerThreadPool.add_task(func() -> void: _building = create_plan(household))


func _finish_building() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_remove_interior()
	_interior_home = _building_home
	_interior = _building.commit()
	_building = null
	_interior.name = "Interior"
	_interior.transform = _get_interior_transform(_interior_home)
	_interior.visible = _inside == _interior_home
	var way_out := _create_zone("PROMPT_LEAVE_HOME", Vector3(1.4, 2.0, 0.9))
	way_out.position = Vector3(0, 0, -0.45)
	way_out.interacted.connect(func(_who: Player) -> void: leave())
	_interior.add_child(way_out)
	if _homes[_interior_home].has("save_point"):
		_add_save_zone(_interior, _homes[_interior_home]["save_point"])
	if _homes[_interior_home].has("safe"):
		_add_safe_zone(_interior, _homes[_interior_home]["safe"], _interior_home)
	if _homes[_interior_home].has("ammo_crate"):
		_add_ammo_zone(_interior, _homes[_interior_home]["ammo_crate"])
	add_child(_interior)


## The saved game listens to this event, see economy/save_game.gd.
func _add_save_zone(parent: Node3D, at: Array) -> void:
	var zone := _create_zone("PROMPT_SAVE", Vector3(1.0, 2.0, 0.9))
	zone.name = "SaveZone"
	zone.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))
	zone.translate_object_local(Vector3(0, 0, 0.45))
	zone.interacted.connect(func(_who: Player) -> void: EventBus.game_event.emit(&"save_requested", {}))
	parent.add_child(zone)


func _add_safe_zone(parent: Node3D, at: Array, household: StringName) -> void:
	var zone := _create_zone("PROMPT_SAFE", Vector3(0.8, 2.0, 0.9))
	zone.name = "SafeZone"
	zone.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))
	zone.translate_object_local(Vector3(0, 0, 0.5))
	zone.interacted.connect(func(_who: Player) -> void: open_safe(household))
	parent.add_child(zone)


## The air rifle listens to this event, see airgun/airgun.gd.
func _add_ammo_zone(parent: Node3D, at: Array) -> void:
	var zone := _create_zone("PROMPT_BUY_PELLETS", Vector3(1.0, 2.0, 0.9))
	zone.name = "AmmoZone"
	zone.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(at[3]))), Vector3(at[0], at[1], at[2]))
	zone.translate_object_local(Vector3(0, 0, 0.55))
	zone.interacted.connect(func(_who: Player) -> void: EventBus.game_event.emit(&"pellets_requested", {}))
	parent.add_child(zone)


func _add_farm_save_point() -> void:
	var parts := HomeFurniture.new()
	parts.save_point(FARM_SAVE_POINT[0], FARM_SAVE_POINT[1], FARM_SAVE_POINT[2], FARM_SAVE_POINT[3])
	parts.safe(FARM_SAFE[0], FARM_SAFE[1], FARM_SAFE[2], FARM_SAFE[3])
	var table := parts.commit()
	table.name = "FarmSavePoint"
	_add_save_zone(table, FARM_SAVE_POINT)
	_add_safe_zone(table, FARM_SAFE, Safe.FARM)
	add_child(table)


func _remove_interior() -> void:
	if _interior != null:
		_interior.queue_free()
	_interior = null
	_interior_home = &""


func _ensure_interior(household: StringName) -> void:
	while _interior_home != household:
		if _task < 0:
			_start_building(household)
		await get_tree().process_frame
		if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
			_finish_building()
	# The colliders exist after the next physics step.
	await get_tree().physics_frame
	await get_tree().physics_frame


# --- Player ---------------------------------------------------------------------------------

func _move_player(at: Vector3, yaw: float) -> void:
	player.teleport(at + Vector3.UP * 0.05, yaw)
	if player.camera != null:
		player.camera.yaw = wrapf(yaw, -PI, PI)
		player.camera.pitch = -0.2


## Follows the height of the player, so it also works after the teleport menu or a loaded game.
func _update_inside() -> void:
	var is_high := player.global_position.y > INSIDE_HEIGHT and not player.is_driving()
	if is_high and _inside.is_empty():
		var household := _find_nearest()
		if _interior_home != household:
			if _task >= 0:
				_finish_building()
			if _interior_home != household:
				_start_building(household)
				_finish_building()
		_inside = household
		_is_in_apartment = false
		_enter_look()
		_update_apartment(_get_interior_transform(_inside).affine_inverse() * player.global_position)
	elif not is_high and not _inside.is_empty():
		_set_outside()


func _set_outside() -> void:
	_inside = &""
	_is_in_apartment = false
	_lamp_share = 1.0
	_ambient_share = 1.0
	_apply_light()
	_leave_look()


## The apartment is a part of the building, a house is an apartment as a whole.
func _update_apartment(local: Vector3) -> void:
	var is_home := true
	if _homes[_inside].has("apartment"):
		var zone: Array = _homes[_inside]["apartment"]
		is_home = local.x > zone[0] and local.y > zone[1] and local.z > zone[2] \
				and local.x < zone[3] and local.y < zone[4] and local.z < zone[5]
	if is_home and not _is_in_apartment:
		EventBus.game_event.emit(&"home_entered", {"home": String(_inside)})
	_is_in_apartment = is_home


func _enter_look() -> void:
	if _interior != null:
		_interior.show()
	for node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun := node as DirectionalLight3D
		if sun.visible:
			sun.hide()
			_hidden_suns.append(sun)
	if player.camera == null:
		return
	var lens: Camera3D = player.camera.get_node("%Camera")
	_outside_camera = {"distance": player.camera.foot_distance, "far": lens.far}
	player.camera.foot_distance = camera_distance
	lens.far = camera_far
	lens.environment = environment


func _leave_look() -> void:
	if _interior != null:
		_interior.hide()
	for sun in _hidden_suns:
		if is_instance_valid(sun):
			sun.show()
	_hidden_suns.clear()
	if not is_instance_valid(player) or _outside_camera.is_empty():
		return
	if not player.is_driving():
		var visual: Node3D = player.get_node("%Visual")
		visual.show()
	var lens: Camera3D = player.camera.get_node("%Camera")
	player.camera.foot_distance = _outside_camera["distance"]
	lens.far = _outside_camera["far"]
	lens.environment = null
	_outside_camera = {}


func _apply_light() -> void:
	if _interior != null:
		for node in _interior.find_children("*", "Light3D", true, false):
			var lamp := node as Light3D
			if lamp.has_meta(KEEP_LIGHT):
				continue
			if not lamp.has_meta(BASE_ENERGY):
				lamp.set_meta(BASE_ENERGY, lamp.light_energy)
			lamp.light_energy = float(lamp.get_meta(BASE_ENERGY)) * _lamp_share
		_apply_glow()
	if not is_inside() or not is_instance_valid(player) or player.camera == null or environment == null:
		return
	var lens: Camera3D = player.camera.get_node("%Camera")
	if not is_dark():
		lens.environment = environment
		return
	if _dark_environment == null:
		_dark_environment = environment.duplicate()
	_dark_environment.ambient_light_energy = environment.ambient_light_energy * _ambient_share
	_dark_environment.background_color = DayNight.get_sky_color()
	lens.environment = _dark_environment


## Everything that glows by itself is one surface of the mesh, plus the letters.
func _apply_glow() -> void:
	var share := lerpf(DARK_GLOW, 1.0, clampf(_lamp_share, 0.0, 1.0))
	var visual := _interior.get_node_or_null("Mesh") as MeshInstance3D
	if visual != null and visual.mesh != null:
		for surface in visual.mesh.get_surface_count():
			var material := visual.mesh.surface_get_material(surface)
			if material == null or material.resource_path != HomeMesh.MATERIALS[HomeMesh.GLOW]:
				continue
			if _dark_glow == null:
				_dark_glow = material.duplicate()
			_dark_glow.albedo_color = Color(share, share, share)
			visual.set_surface_override_material(surface, _dark_glow if share < 1.0 else null)
	for node in _interior.find_children("*", "Label3D", true, false):
		var text := node as Label3D
		if not text.has_meta(BASE_COLOR):
			text.set_meta(BASE_COLOR, text.modulate)
		var color: Color = text.get_meta(BASE_COLOR)
		text.modulate = Color(color.r * share, color.g * share, color.b * share, color.a)


func _fade_to(alpha: float) -> void:
	_fade.show()
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, FADE_SECONDS)
	await tween.finished
	_fade.visible = alpha > 0.0


# --- Doors ----------------------------------------------------------------------------------

func _add_outside_door(household: StringName) -> void:
	var data := _homes[household]
	var parts := HomeDoor.new()
	parts.build(data["sign"], Color(str(data["color"])), data["wall"], data.get("shop", false))
	var door := parts.commit()
	door.name = "Door_" + household
	door.transform = _get_door(household)
	for part in door.get_children():
		if part is GeometryInstance3D:
			(part as GeometryInstance3D).visibility_range_end = 220.0
	var zone := _create_zone(_get_door_prompt(household), Vector3(1.6, 2.0, 1.2))
	zone.position = Vector3(0, 0, -0.2)
	zone.interacted.connect(func(_who: Player) -> void: _use_door(household))
	door.add_child(zone)
	_door_zones[household] = zone
	add_child(door)


func _get_door_prompt(household: StringName) -> String:
	return "PROMPT_ENTER_SHOP" if _homes[household].get("shop", false) else "PROMPT_ENTER_HOME"


func _use_door(household: StringName) -> void:
	if is_door_closed(household):
		door_tried.emit(household)
	else:
		enter(household)


## Hangs on the wall beside the door, on the side of the handle, and faces the street.
func _create_door_sign(household: StringName) -> Label3D:
	var data := _homes[household]
	var width := 1.9 if data.get("shop", false) else 1.1
	var board := Label3D.new()
	board.name = "OpenSign"
	board.position = Vector3(width * 0.5 + 0.85, SIGN_HEIGHT, 0.2 - float(data["wall"]))
	board.pixel_size = 0.004
	board.font_size = 48
	board.outline_size = 14
	board.outline_modulate = Color(0.05, 0.05, 0.06)
	board.shaded = false
	board.visibility_range_end = SIGN_RANGE
	_door_zones[household].get_parent().add_child(board)
	return board


func _create_zone(prompt: String, size: Vector3) -> Interactable:
	var zone := Interactable.new()
	zone.prompt_key = prompt
	zone.collision_layer = PhysicsLayers.INTERACTION
	zone.collision_mask = 0
	zone.monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	zone.add_child(shape)
	return zone
