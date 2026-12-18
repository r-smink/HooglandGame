class_name TrailerOwner
extends Node3D
## Looks after the trailer of Jorben (flag jorben_trailer, see the Jorben visits). It stands at the home of the hero
## beside the scooter and bike spots, has a blip, and is saved with its place, its car and what is on it.
## E with the tow ball of a car or the tractor at the coupling head hitches it (also from the driver's seat), E at the
## coupling head on foot lets go. E beside the trailer loads a scooter, the bike or the broken scooter, E near a thing
## on the bed takes it off again. A part of GameParts.

const FLAG: StringName = &"jorben_trailer"
## Key in GameState.extra.
const SAVE_KEY: String = "trailer"
const BLIP: StringName = &"Trailer"
const KIND_SCOOTER: String = "scooter"
const KIND_BIKE: String = "bike"
const KIND_WRECK: String = "wreck"
const PROMPT_HITCH: String = Trailer.HITCH_PROMPT
const PROMPT_UNHITCH: String = Trailer.UNHITCH_PROMPT
const PROMPT_LOAD: String = Trailer.LOAD_PROMPT
const PROMPT_UNLOAD: String = Trailer.UNLOAD_PROMPT

var data: TrailerData = Trailer.DATA
var player: Player = null
## Shared with the missions and the traffic: the cars that can pull it and the scooters and the bike.
var vehicles: Array[RaycastVehicle] = []
## Has the broken scooter. Found beside GameParts when not set.
var scooter_owner: ScooterOwner = null
var trailer: Trailer = null

var _since_check: float = 0.0
## The trailer still has to find a free spot at home, as soon as the ground is there.
var _needs_home_spot: bool = false
## From a saved game: the name of the car it hangs on, and what stands on it, until those are back.
var _pending_hitch: String = ""
var _pending_cargo: Array[Dictionary] = []
var _pending_seconds: float = 0.0
## The prompt shown while driving or riding, empty when none.
var _drive_prompt: String = ""


func setup(parts: GameParts) -> void:
	player = parts.player
	vehicles = parts.vehicles


func _ready() -> void:
	process_physics_priority = 10
	EventBus.flag_set.connect(_on_flag_set)
	EventBus.player_exited_vehicle.connect(_on_player_exited)
	if GameState.has_flag(FLAG):
		_create(false)


func _exit_tree() -> void:
	EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)


func has_trailer() -> bool:
	return trailer != null


## A place at the home of the hero, alongside the front of the house like the scooter spots.
func get_home_place(index: int) -> Transform3D:
	var start := HomeManager.get_home_start(GameState.hero)
	return start.translated_local(data.home_spots[index]).rotated_local(Vector3.UP, PI / 2.0)


## True when the trailer at a home spot (start space) keeps its room from the car, every scooter spot and every
## bike spot.
func is_clear_of_other_spots(spot: Vector3) -> bool:
	var others: Array[Vector3] = []
	others.append_array(ScooterOwner.HOME_SPOTS)
	others.append_array(BikeOwner.HOME_SPOTS)
	for other in others:
		if _get_distance_to_trailer(spot, other) < data.spot_margin:
			return false
	# The car stands lengthwise around its parking spot.
	var car := HomeManager.PARKING_OFFSET
	for along: float in [-1.9, 0.0, 1.9]:
		if _get_distance_to_trailer(spot, car + Vector3(along, 0, 0)) < data.spot_margin + 0.9:
			return false
	return true


## Distance on the ground from a point to the trailer that stands at `spot`, both in start space.
func _get_distance_to_trailer(spot: Vector3, point: Vector3) -> float:
	# The trailer is turned a quarter, like the scooter: its forward is -X in start space.
	var local := (point - spot).rotated(Vector3.UP, -PI / 2.0)
	var half_width := data.wheel_track * 0.5 + 0.2
	var front := -data.hitch_length
	var back := data.bed_center_z + data.bed_size.z * 0.5
	var dx := maxf(absf(local.x) - half_width, 0.0)
	var dz := maxf(maxf(front - local.z, local.z - back), 0.0)
	return Vector2(dx, dz).length()


# --- Appearing and saving ----------------------------------------------------------------------

func _on_flag_set(flag: StringName) -> void:
	if flag == FLAG and trailer == null:
		_create(true)


func _create(is_new: bool) -> void:
	trailer = Trailer.new()
	trailer.name = "Trailer"
	var saved := _get_saved()
	if saved.is_empty():
		_needs_home_spot = true
		trailer.place(get_home_place(0))
	else:
		trailer.place(Transform3D(Basis(Vector3.UP, saved["yaw"]), saved["position"]))
		_pending_hitch = saved["vehicle"]
		_pending_cargo = saved["cargo"]
	add_child(trailer)
	trailer.hitch_zone.interacted.connect(_on_hitch_zone)
	trailer.load_zone.interacted.connect(_on_load_zone)
	for slot in trailer.slot_zones.size():
		trailer.slot_zones[slot].interacted.connect(_on_slot_zone.bind(slot))
	if is_new:
		EventBus.message_requested.emit(tr("TRAILER_ARRIVED"))


## The first home spot with room, on the ground. Clear of the car, the scooter spots and the bike spots.
func find_home_place() -> Transform3D:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	var back := data.bed_center_z + data.bed_size.z * 0.5
	box.size = Vector3(data.wheel_track + 0.4, 1.0, data.hitch_length + back)
	query.shape = box
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	query.exclude = [trailer.get_rid()] if trailer != null else []
	var first := Transform3D(Basis.IDENTITY, Vector3.INF)
	for index in data.home_spots.size():
		if not is_clear_of_other_spots(data.home_spots[index]):
			continue
		var place := get_home_place(index)
		var ground := _find_ground(place.origin)
		if not ground.is_finite():
			continue
		place.origin = ground
		if not first.origin.is_finite():
			first = place
		query.transform = place * Transform3D(Basis.IDENTITY, Vector3(0, 0.75, (back - data.hitch_length) * 0.5))
		if space.intersect_shape(query, 1).is_empty():
			return place
	return first


func _physics_process(delta: float) -> void:
	if trailer == null:
		return
	_since_check += delta
	if _since_check < data.check_seconds:
		return
	# The waiting for the saved car and load starts when the ground is there.
	if trailer.has_ground():
		_pending_seconds += _since_check
	_since_check = 0.0
	if _needs_home_spot:
		var place := find_home_place()
		if place.origin.is_finite():
			_needs_home_spot = false
			trailer.place(place)
	_restore()
	_update_zones()
	_update_drive_prompt()
	_remember()
	var hidden := player != null and trailer.is_hitched() and player.vehicle == trailer.tow_vehicle
	EventBus.blip_changed.emit(BLIP, Vector3.INF if hidden else trailer.global_position, data.blip_color)


func _remember() -> void:
	var at := trailer.global_position
	var loaded: Array[Dictionary] = []
	for slot in trailer.cargo.size():
		var value: Variant = trailer.cargo[slot]
		if value != null and is_instance_valid(value):
			var thing: Node3D = value
			loaded.append({"kind": get_kind(thing), "name": String(thing.name), "slot": slot})
	loaded.append_array(_pending_cargo)
	var vehicle := _pending_hitch
	if trailer.is_hitched():
		vehicle = String(trailer.tow_vehicle.name)
	GameState.extra[SAVE_KEY] = {
		"position": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)],
		"yaw": snappedf(trailer.global_rotation.y, 0.001),
		"hitched": not vehicle.is_empty(),
		"vehicle": vehicle,
		"cargo": loaded,
	}


## The saved trailer with checked types, or nothing. A save can be damaged or edited.
static func _get_saved() -> Dictionary:
	var value: Variant = GameState.extra.get(SAVE_KEY)
	if not value is Dictionary:
		return {}
	var saved: Dictionary = value
	var at: Variant = saved.get("position")
	if not at is Array or (at as Array).size() != 3 or not (at as Array).all(_is_number):
		return {}
	if not _is_number(saved.get("yaw")):
		return {}
	var values: Array = at
	var loaded: Array[Dictionary] = []
	if saved.get("cargo") is Array:
		for entry: Variant in saved["cargo"]:
			if entry is Dictionary and (entry as Dictionary).get("kind") is String \
					and (entry as Dictionary).get("name") is String and _is_number((entry as Dictionary).get("slot")):
				var one: Dictionary = entry
				loaded.append({"kind": one["kind"], "name": one["name"], "slot": int(one["slot"])})
	var vehicle: Variant = saved.get("vehicle")
	var is_hitched: Variant = saved.get("hitched")
	return {
		"position": Vector3(float(values[0]), float(values[1]), float(values[2])), "yaw": float(saved["yaw"]),
		"vehicle": str(vehicle) if vehicle is String and is_hitched is bool and is_hitched else "",
		"cargo": loaded,
	}


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


## Hitches the saved car and loads the saved things as soon as they are back. Gives up after a while.
func _restore() -> void:
	if _pending_hitch.is_empty() and _pending_cargo.is_empty():
		return
	if not trailer.has_ground():
		return
	if not _pending_hitch.is_empty():
		for vehicle in vehicles:
			if is_instance_valid(vehicle) and String(vehicle.name) == _pending_hitch \
					and trailer.get_tow_ball(vehicle).distance_to(trailer.get_coupling()) < data.hitch_reach * 2.0:
				trailer.hitch(vehicle)
				_pending_hitch = ""
				break
	for entry: Dictionary in _pending_cargo.duplicate():
		var thing := _find_loadable(str(entry["kind"]), str(entry["name"]))
		if thing == null:
			thing = _make_again(str(entry["kind"]), str(entry["name"]))
		# Its owner puts it at home first after a load; it goes on the bed after that.
		if thing != null and not _is_waiting_for_home(thing):
			trailer.load_thing(thing, int(entry["slot"]))
			_pending_cargo.erase(entry)
	if _pending_seconds > data.rehitch_seconds:
		_pending_hitch = ""
		_pending_cargo.clear()


static func _is_waiting_for_home(thing: Node3D) -> bool:
	var owner_node := thing.get_parent()
	return owner_node != null and owner_node.get("_needs_home_spot") == true


# --- Hitching ----------------------------------------------------------------------------------

## The first car or tractor without a driver whose tow ball is at the coupling head.
func _find_parked_car() -> RaycastVehicle:
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and not vehicle.has_driver and trailer.can_hitch(vehicle):
			return vehicle
	return null


func hitch(vehicle: RaycastVehicle) -> void:
	trailer.hitch(vehicle)
	_pending_hitch = ""
	EventBus.message_requested.emit(tr("TRAILER_HITCHED"))
	_update_zones()


func unhitch() -> void:
	trailer.unhitch()
	_update_zones()
	EventBus.message_requested.emit(tr("TRAILER_UNHITCHED"))


func _on_hitch_zone(_user: Player) -> void:
	if trailer.is_hitched():
		unhitch()
		return
	var car := _find_parked_car()
	if car != null:
		hitch(car)


## From the driver's seat E hitches or loads. It comes before the player, who would step out on the same key.
func _input(event: InputEvent) -> void:
	if trailer == null or player == null or not event.is_action_pressed("interact"):
		return
	if not player.is_driving() or not player.can_act():
		return
	var vehicle := player.vehicle
	if trailer.can_hitch(vehicle):
		get_viewport().set_input_as_handled()
		hitch(vehicle)
	elif _can_load_from_seat(vehicle):
		get_viewport().set_input_as_handled()
		load_thing(vehicle)


func _can_load_from_seat(vehicle: RaycastVehicle) -> bool:
	return is_loadable(vehicle) and trailer.get_free_slot() >= 0 \
			and vehicle.linear_velocity.length() < data.hitch_max_speed and _is_near_bed(vehicle)


func _update_drive_prompt() -> void:
	var prompt := ""
	if player != null and player.is_driving():
		if trailer.can_hitch(player.vehicle):
			prompt = PROMPT_HITCH
		elif _can_load_from_seat(player.vehicle):
			prompt = PROMPT_LOAD
	if prompt != _drive_prompt:
		_drive_prompt = prompt
		EventBus.interaction_prompt_changed.emit(prompt)


## On foot the player shows the prompt of the zones.
func _on_player_exited(_left: RaycastVehicle) -> void:
	if not _drive_prompt.is_empty():
		_drive_prompt = ""
		EventBus.interaction_prompt_changed.emit("")


# --- Loading -----------------------------------------------------------------------------------

## The things that fit on the trailer: every scooter, the bike and the broken scooter.
func get_loadables() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and is_loadable(vehicle):
			found.append(vehicle)
	var wreck := _get_wreck()
	if wreck != null:
		found.append(wreck)
	return found


static func is_loadable(thing: Node3D) -> bool:
	return thing is Scooter or thing is Bicycle or thing is ScooterWreck


static func get_kind(thing: Node3D) -> String:
	if thing is Bicycle:
		return KIND_BIKE
	if thing is ScooterWreck:
		return KIND_WRECK
	return KIND_SCOOTER


func _find_loadable(kind: String, thing_name: String) -> Node3D:
	for thing in get_loadables():
		if get_kind(thing) == kind and String(thing.name) == thing_name:
			return thing
	return null


## What stands on the trailer is kept, also things their owner does not save: the delivery scooter of the cafetaria
## is made again for the bed. Null for anything else.
func _make_again(kind: String, thing_name: String) -> Node3D:
	if kind != KIND_SCOOTER or thing_name != ScooterOwner.DELIVERY_NAME:
		return null
	var scooters := _get_scooter_owner()
	return scooters.restore_delivery() if scooters != null else null


func _get_scooter_owner() -> ScooterOwner:
	if scooter_owner == null or not is_instance_valid(scooter_owner):
		scooter_owner = _find_scooter_owner()
	return scooter_owner


func _get_wreck() -> ScooterWreck:
	var scooters := _get_scooter_owner()
	if scooters == null or scooters.wreck == null or not is_instance_valid(scooters.wreck):
		return null
	return scooters.wreck


## The ScooterOwner is a brother of GameParts in the main scene.
func _find_scooter_owner() -> ScooterOwner:
	var level: Node = get_parent()
	for i in 2:
		if level == null:
			return null
		for child in level.get_children():
			if child is ScooterOwner:
				return child
		level = level.get_parent()
	return null


func _is_near_bed(thing: Node3D) -> bool:
	var center := trailer.get_bed_center()
	return Vector2(thing.global_position.x - center.x, thing.global_position.z - center.z).length() < data.load_reach


## The nearest thing beside the trailer that can be loaded now, or null.
func find_load_candidate(near: Vector3) -> Node3D:
	if trailer.get_free_slot() < 0:
		return null
	var best: Node3D = null
	var best_distance := INF
	for thing in get_loadables():
		var vehicle := thing as RaycastVehicle
		if trailer.has_cargo(thing) or (vehicle != null and (vehicle.has_driver or not thing.can_process())):
			continue
		if not _is_near_bed(thing):
			continue
		var distance := thing.global_position.distance_to(near)
		if distance < best_distance:
			best = thing
			best_distance = distance
	return best


## Puts a thing on the bed. The player steps off it first.
func load_thing(thing: Node3D) -> bool:
	if trailer.get_free_slot() < 0:
		EventBus.message_requested.emit(tr("TRAILER_FULL"))
		return false
	if player != null and player.vehicle == thing:
		player.leave_vehicle()
	var is_loaded := trailer.load_thing(thing)
	_update_zones()
	return is_loaded


## Takes the thing on the bed nearest to a position off the trailer.
func unload_nearest(near: Vector3) -> bool:
	var slot := trailer.get_nearest_slot(near)
	return slot >= 0 and unload_slot(slot)


func unload_slot(slot: int) -> bool:
	if not trailer.unload(slot):
		EventBus.message_requested.emit(tr("TRAILER_NO_ROOM"))
		return false
	_update_zones()
	return true


func _on_load_zone(user: Player) -> void:
	var candidate := find_load_candidate(user.global_position)
	if candidate != null:
		load_thing(candidate)
	_update_zones()


func _on_slot_zone(_user: Player, slot: int) -> void:
	if trailer.cargo[slot] != null:
		unload_slot(slot)


## The zones show what E does now: hitch, unhitch, load or unload.
func _update_zones() -> void:
	trailer.hitch_zone.prompt_key = PROMPT_UNHITCH if trailer.is_hitched() else PROMPT_HITCH
	trailer.hitch_zone.enabled = trailer.is_hitched() or _find_parked_car() != null
	trailer.load_zone.enabled = find_load_candidate(trailer.get_bed_center()) != null
	for slot in trailer.slot_zones.size():
		trailer.slot_zones[slot].enabled = trailer.cargo[slot] != null


## The ground below a position, or INF when the world is not loaded there.
func _find_ground(at: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 6.0, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF
