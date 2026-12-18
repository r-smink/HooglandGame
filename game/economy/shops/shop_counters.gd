class_name ShopCounters
extends Node3D
## Places a counter with a cashier in every shop that can be entered, while the player is near that building,
## and watches for robberies with the air rifle.

signal used(shop: Shop)

const GROUP: StringName = &"shop_counters"
const AIR_GUN_GROUP: StringName = &"air_gun"
const SHOP_HEIGHT: float = 3.0
const SHOP_DISTANCE: float = 30.0
const CREATE_DISTANCE: float = 80.0
const REMOVE_DISTANCE: float = 110.0
## The cashier is only shown when the player is about on the same floor.
const SHOW_HEIGHT: float = 30.0
const CHECK_SECONDS: float = 1.0
const EYE_HEIGHT: float = 1.5
const PEOPLE_SEARCH_SECONDS: float = 2.0

@export var player: Player

var _counters: Dictionary[StringName, ShopCounter] = {}
var _since_check: float = INF
var _people: PeopleManager = null
var _since_people_search: float = INF


func _ready() -> void:
	# After the people have posed themselves, so hands in the air stay there.
	process_physics_priority = 20
	add_to_group(GROUP)


## True when the player stands on the floor of a shop, near its till. The air rifle may be held there.
func is_player_in_shop() -> bool:
	if player == null:
		return false
	for shop_id in _counters:
		var offset := _counters[shop_id].shop.global_position - player.global_position
		if absf(offset.y) < SHOP_HEIGHT and Vector2(offset.x, offset.z).length() < SHOP_DISTANCE:
			return true
	return false


func get_counter(shop_id: StringName) -> ShopCounter:
	return _counters.get(shop_id)


func _physics_process(delta: float) -> void:
	ShopDays.advance(delta)
	if player == null:
		return
	_since_check += delta
	if _since_check >= CHECK_SECONDS:
		_since_check = 0.0
		_place_counters()
	if _counters.is_empty():
		return
	var is_aiming := _is_aiming()
	var from := player.global_position + Vector3.UP * EYE_HEIGHT
	var direction := -(player.get_node("%Visual") as Node3D).global_basis.z
	var lens := player.camera.get_node_or_null("%Camera") as Camera3D if player.camera != null else null
	if lens != null:
		from = lens.global_position
		direction = -lens.global_basis.z
	for shop_id in _counters:
		var counter := _counters[shop_id]
		var is_on_floor := absf(player.global_position.y - counter.shop.global_position.y) < SHOW_HEIGHT
		counter.visible = is_on_floor
		if is_on_floor:
			counter.update(delta, player.global_position, is_aiming, from, direction, _find_staff(counter.staff))


func _place_counters() -> void:
	for shop_id in PriceList.get_home_shops():
		var point := StringName("home_%s_counter" % shop_id)
		var distance := INF
		if WorldPoints.has_point(point):
			var offset := WorldPoints.resolve(point).origin - player.global_position
			distance = Vector2(offset.x, offset.z).length()
		if distance > REMOVE_DISTANCE and _counters.has(shop_id):
			_counters[shop_id].queue_free()
			_counters.erase(shop_id)
		if distance > CREATE_DISTANCE:
			continue
		if not _counters.has(shop_id):
			var counter := ShopCounter.new()
			counter.setup(shop_id)
			counter.shop.interacted.connect(func(_who: Player) -> void: used.emit(counter.shop))
			add_child(counter)
			_counters[shop_id] = counter
			var door := StringName(str(PriceList.get_shop(shop_id)["door"]))
			if WorldPoints.has_point(door):
				counter.street_position = WorldPoints.resolve(door).origin
		# The homes can move a point after a reload.
		_counters[shop_id].place(WorldPoints.resolve(point), WorldPoints.resolve(StringName("home_%s_cashier" % shop_id)))


## The rifle is a scene of its own. Anything in its group with is_aiming() counts, so tests can fake it.
func _is_aiming() -> bool:
	var gun := get_tree().get_first_node_in_group(AIR_GUN_GROUP)
	return gun != null and gun.has_method("is_aiming") and bool(gun.call("is_aiming"))


func _find_staff(id: StringName) -> Node3D:
	if id.is_empty():
		return null
	if not is_instance_valid(_people):
		_since_people_search += get_physics_process_delta_time()
		if _since_people_search < PEOPLE_SEARCH_SECONDS:
			return null
		_since_people_search = 0.0
		_people = _find_people()
	return _people.get_present(id) if _people != null else null


## The people are a scene next to the economy or next to one of its parents.
func _find_people() -> PeopleManager:
	var parent := get_parent()
	while parent != null:
		for child in parent.get_children():
			if child is PeopleManager:
				return child
		parent = parent.get_parent()
	return null
