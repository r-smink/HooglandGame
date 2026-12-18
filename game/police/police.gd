class_name Police
extends Node3D
## Robert, the one police officer of Hoogland: the wanted level, his patrol, the chase and the arrest.
## He is alone, so he can be lost: out of sight, indoors where he did not see it, or in another vehicle.

## After the fine is paid and the player stands at home. The active mission has to fail on this.
signal arrested(level: int, fine: float)
signal _line_done

enum Mode { PATROL, STAND, HUNT }

const FILE: String = "res://people/data/police.json"
## Residents join this group and answer has_witness(at, distance).
const WITNESS_GROUP: StringName = &"witnesses"
const TAKEN: StringName = &"police_taken"
const BLIP: StringName = &"police"
const THINK_INTERVAL: float = 0.2
const INDOOR_HEIGHT: float = 100.0
const EYE_HEIGHT: float = 1.4
const FADE_SECONDS: float = 0.5
const DARK_SECONDS: float = 0.9
## A door that was just used can still move the player after the trip home.
const HOME_DISTANCE: float = 10.0
const LINE_SECONDS: float = 1.8
const SECONDS_PER_CHARACTER: float = 0.055
const SHOUT_INTERVAL: float = 10.0
const SHOUT_DISTANCE: float = 45.0
const HIDE_DISTANCE: float = 420.0
const GROUND_DISTANCE: float = 280.0
const QUIET_KIND: int = 4
const ROAM_SECONDS: float = 20.0
## Robert still knows a vehicle that he saw this many seconds ago, whatever its colour.
const RESPRAY_MEMORY: float = 5.0
## What goes over the radio of Robert, sent through EventBus.game_event. Positions are "x" and "z" in meters.
## A crime that counts: {"kind", "x", "z", "witness": "robert", "resident" or "always", "from", "level"}.
const EVENT_CRIME: StringName = &"police_crime"
## Robert starts driving to a report: {"x", "z", "level"}.
const EVENT_RESPONDING: StringName = &"police_responding"
## He sees the suspect (again): {"x", "z"}.
const EVENT_SPOTTED: StringName = &"police_spotted"
## He lost sight of the suspect: {"x", "z"} of where he saw the suspect last.
const EVENT_LOST_SIGHT: StringName = &"police_lost_sight"
## He looks around where he saw the suspect last: {"x", "z"}.
const EVENT_SEARCHING: StringName = &"police_searching"
## He parks on patrol and gets out: {"x", "z"}.
const EVENT_STANDING: StringName = &"police_standing"
## The talk of an arrest starts: {"level"}.
const EVENT_ARREST: StringName = &"police_arrest"
## The wanted level went down but did not end: {"from", "level", "reason"}.
const EVENT_LOWERED: StringName = &"police_lowered"
## The wanted level ended: {"from", "reason": "lost", "arrest", "respray", "passed_out" or "other"}.
const EVENT_CLEARED: StringName = &"police_cleared"

@export var player: Player
## The list of main.gd, with the cars that the player took from the traffic.
@export var vehicles: Array[RaycastVehicle] = []
@export var data: PoliceData

## Set by main.gd. Without traffic there is a wanted level, but no Robert on the road.
var traffic: Traffic = null
## Coroutine that loads the world around a Transform3D and puts the player there, see PassOut.
var travel: Callable = Callable()
## Optional, returns true while an arrest has to wait: a dialogue or a menu is open.
var is_busy: Callable = Callable()
## Optional, gets the kind of a crime and returns true when it does not count, for example in a mission.
var is_excused: Callable = Callable()
var wanted: WantedLevel
var car: PatrolCar = null
var mode: Mode = Mode.PATROL

var _texts: Dictionary = {}
var _next_line: Dictionary[String, int] = {}
var _shown_level: int = 0
var _is_arresting: bool = false
var _grace: float = 0.0
var _since_think: float = 0.0
## Robert sees the player now.
var _sees: bool = false
var _unseen: float = 0.0
## Seconds since Robert last saw the player.
var _since_seen: float = INF
## He has been where the crime was reported, or has seen the player since.
var _has_arrived: bool = false
var _respond_left: float = 0.0
var _last_seen: Vector3 = Vector3.INF
var _last_velocity: Vector3 = Vector3.ZERO
## The vehicle in which Robert knows the player, null for on foot.
var _known_vehicle: RaycastVehicle = null
var _was_indoors: bool = false
## Robert knows in which building the player hides.
var _knows_hideout: bool = false
var _catch: float = 0.0
var _loot: float = 0.0
var _last_gain: float = 0.0
## Physics frames of the last money that came in and of the last driver who was put out of a car.
var _last_gain_frame: int = -100
var _driver_left_frame: int = -100
var _since_plan: float = INF
## Where the car was sent last.
var _plan_spot: Vector2 = Vector2.INF
var _stand_left: float = 0.0
var _roam_left: float = 0.0
var _since_shout: float = 0.0
var _goes_back: bool = false
var _line_left: float = 0.0
var _has_blip: bool = false
## Who saw the last crime that was checked: robert, resident or always.
var _witness: StringName = &""
## What was said over the radio in this chase, so it is said once.
var _said_spotted: bool = false
var _said_lost_sight: bool = false
var _said_searching: bool = false

@onready var officer: Officer = %Officer
@onready var _stars: WantedStars = %Stars
@onready var _talk: Control = %Talk
@onready var _who: Label = %Who
@onready var _line: Label = %Line
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	wanted = WantedLevel.new(data)
	var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	_texts = texts if texts is Dictionary else {}
	var robert: Dictionary = _texts.get("officer", {})
	officer.player = player
	officer.setup(robert.get("look", {}), str(robert.get("name", "")))
	officer.was_punched.connect(_on_officer_punched)
	officer.greeted.connect(_on_greeted)
	_who.text = str(robert.get("name", ""))
	# A Control can lose its anchors in the exported game.
	_stars.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_stars.offset_left = -520.0
	_stars.offset_right = -372.0
	_stars.offset_top = 30.0
	_stars.offset_bottom = 72.0
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.player_entered_vehicle.connect(_on_vehicle_entered)
	EventBus.driver_left.connect(func(_at: Vector3, _yaw: float) -> void: _driver_left_frame = Engine.get_physics_frames())
	EventBus.money_changed.connect(_on_money_changed)
	if player != null:
		player.passed_out.connect(_on_passed_out)


func get_level() -> int:
	return wanted.level


func is_arresting() -> bool:
	return _is_arresting


## Where Robert is: on foot, or else his car. INF when he is not in the world.
func get_robert_position() -> Vector3:
	if officer.is_out:
		return officer.global_position
	return car.global_position if car != null else Vector3.INF


## Money that goes back to the shop at an arrest. Robberies are also found without this call.
func add_loot(euros: float) -> void:
	_loot += maxf(euros, 0.0)


## Whether Robert sees the player now, or did a moment ago.
func is_watching() -> bool:
	if player == null or _is_arresting:
		return _is_arresting
	return _sees or _since_seen < RESPRAY_MEMORY or _has_view(player.global_position)


## The vehicle of the player got another colour. When Robert did not watch he no longer knows who to look for:
## the wanted level ends. Returns whether it did.
func respray(vehicle: RaycastVehicle) -> bool:
	if wanted.level == 0 or is_watching():
		if wanted.level > 0:
			_known_vehicle = vehicle
		return false
	clear_wanted(&"respray")
	return true


## Brings the wanted level down to a lower level that is at least 1, for example after a hack. Robert keeps looking,
## with the patience of the new level. Returns false when nothing changed: the level is not higher, or he is arresting.
func lower_wanted(level: int, reason: StringName = &"other") -> bool:
	var from := wanted.level
	if _is_arresting or level < 1 or not wanted.lower_to(level):
		return false
	# Not lost right away because the lower level has less patience.
	_unseen = minf(_unseen, data.blink_seconds)
	_catch = 0.0
	if car != null:
		car.hurry = level
	_apply_level()
	EventBus.game_event.emit(EVENT_LOWERED, {"from": from, "level": level, "reason": String(reason)})
	return true


## Takes all stars away, without an arrest. The reason is told over the radio, see EVENT_CLEARED.
func clear_wanted(reason: StringName = &"other") -> void:
	var from := wanted.level
	wanted.clear()
	_said_spotted = false
	_said_lost_sight = false
	_said_searching = false
	_loot = 0.0
	_unseen = 0.0
	_since_seen = INF
	_catch = 0.0
	_sees = false
	_knows_hideout = false
	_goes_back = false
	_apply_level()
	if car != null:
		car.hurry = 0
		car.quarry = null
		car.halt = false
		car.set_alarm(false)
		if mode == Mode.HUNT:
			car.clear_goal()
	if mode == Mode.HUNT:
		mode = Mode.PATROL
	if from > 0:
		EventBus.game_event.emit(EVENT_CLEARED, {"from": from, "reason": String(reason)})


func _physics_process(delta: float) -> void:
	if player == null or not player.can_process():
		return
	wanted.update(delta)
	_grace -= delta
	if car == null and traffic != null and traffic.graph != null:
		_create_car()
	if car != null:
		car.update(delta)
		officer.step(delta, vehicles)
	_since_think += delta
	if _since_think >= THINK_INTERVAL:
		_think(_since_think)
		_since_think = 0.0


func _process(delta: float) -> void:
	if _talk.visible:
		_line_left -= delta
		if _line_left <= 0.0:
			_line_done.emit()


func _input(event: InputEvent) -> void:
	if _talk.visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_line_done.emit()


func _think(delta: float) -> void:
	if car != null:
		var distance := _flat_distance(car.global_position, player.global_position)
		car.visible = distance < HIDE_DISTANCE
		officer.has_ground = distance < GROUND_DISTANCE
		if officer.is_out and officer.global_position.y < -6.0:
			_step_in()
	if _is_arresting:
		return
	_update_hideout()
	if wanted.level > 0:
		_update_sight(delta)
	if wanted.level > 0:
		_hunt(delta)
		_check_catch(delta)
	else:
		_patrol(delta)
	_stars.is_blinking = wanted.level > 0 and _unseen > data.blink_seconds
	_show_blip()


# --- Crimes ---------------------------------------------------------------------------------

func _on_crime(kind: StringName, at: Vector3) -> void:
	if _is_arresting or _grace > 0.0 or not data.heat.has(kind):
		return
	if is_excused.is_valid() and is_excused.call(kind):
		return
	var from := wanted.level
	if not _is_witnessed(kind, at) or not wanted.add_crime(kind):
		return
	# The till is paid out just before the cashier calls.
	if kind == &"robbery" and Engine.get_physics_frames() - _last_gain_frame <= 1:
		_loot += _last_gain
		_last_gain = 0.0
	_report(at)
	EventBus.game_event.emit(EVENT_CRIME, {"kind": String(kind), "x": _last_seen.x, "z": _last_seen.z,
			"witness": String(_witness), "from": from, "level": wanted.level})
	_apply_level()


## Somebody tells Robert where it happened.
func _report(at: Vector3) -> void:
	var is_indoors := at.y > INDOOR_HEIGHT
	_last_seen = Vector3(at.x, 0.0 if is_indoors else at.y, at.z)
	_last_velocity = Vector3.ZERO
	_known_vehicle = player.vehicle if player != null else null
	_unseen = 0.0
	_goes_back = false
	if is_indoors:
		_knows_hideout = true


func _apply_level() -> void:
	var level := wanted.level
	if level == _shown_level:
		return
	var was_free := _shown_level == 0
	_shown_level = level
	_stars.level = level
	EventBus.wanted_changed.emit(level)
	if was_free:
		_has_arrived = false
		_respond_left = data.respond_seconds
		_since_plan = INF
		_since_shout = SHOUT_INTERVAL * 0.5
		EventBus.message_requested.emit(tr("POLICE_SEEN"))
		_come_closer()
		EventBus.game_event.emit(EVENT_RESPONDING, _get_place(_last_seen, {"level": level}))


func _is_witnessed(kind: StringName, at: Vector3) -> bool:
	_witness = &"always"
	if kind in data.always_seen:
		return true
	# The driver who was just put out of the car.
	if kind == &"car_theft" and Engine.get_physics_frames() - _driver_left_frame <= 1:
		return true
	_witness = &"robert"
	if _has_view(at):
		return true
	_witness = &"resident"
	var street := get_tree().get_first_node_in_group(WITNESS_GROUP)
	return street != null and bool(street.call("has_witness", at, data.witness_distance))


## A car from the traffic that the player gets into for the first time is a stolen car.
func _on_vehicle_entered(vehicle: RaycastVehicle) -> void:
	if vehicle is StreetCar and not vehicle.has_meta(TAKEN):
		vehicle.set_meta(TAKEN, true)
		EventBus.crime_committed.emit(&"car_theft", vehicle.global_position)


func _on_money_changed(_euros: float, change: float, _reason: String) -> void:
	if change > 0.0:
		_last_gain = change
		_last_gain_frame = Engine.get_physics_frames()


func _on_officer_punched() -> void:
	if _is_arresting:
		return
	var from := wanted.level
	var counts := _grace <= 0.0 and wanted.add_crime(&"officer")
	officer.say(_pick("punched" if counts else "punched_again"))
	if counts:
		_report(player.global_position)
		EventBus.game_event.emit(EVENT_CRIME, {"kind": "officer", "x": _last_seen.x, "z": _last_seen.z,
				"witness": "robert", "from": from, "level": wanted.level})
		_apply_level()


## Who lies in the street has trouble enough.
func _on_passed_out() -> void:
	if wanted.level > 0 and not _is_arresting:
		clear_wanted(&"passed_out")


# --- Sight ----------------------------------------------------------------------------------

## Whether Robert can see a place from where he is.
func _has_view(at: Vector3) -> bool:
	var robert := get_robert_position()
	if not robert.is_finite() or at.y > INDOOR_HEIGHT:
		return false
	var eye := robert + Vector3.UP * EYE_HEIGHT
	var target := at + Vector3.UP * 1.1
	if eye.distance_to(target) > data.sight_distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, target, PhysicsLayers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _sees_player() -> bool:
	var at := player.global_position
	if player.is_driving() and player.vehicle != _known_vehicle \
			and _flat_distance(get_robert_position(), at) > data.recognize_distance:
		return false
	return _has_view(at)


func _update_sight(delta: float) -> void:
	_sees = _sees_player()
	_since_seen = 0.0 if _sees else _since_seen + delta
	if _sees:
		_unseen = 0.0
		_has_arrived = true
		_last_seen = player.global_position
		_last_velocity = _get_player_velocity()
		_known_vehicle = player.vehicle
		_said_lost_sight = false
		_said_searching = false
		if not _said_spotted:
			_said_spotted = true
			EventBus.game_event.emit(EVENT_SPOTTED, _get_place(_last_seen))
		return
	if not _has_arrived:
		if _flat_distance(get_robert_position(), _last_seen) < 40.0:
			_has_arrived = true
		_respond_left -= delta
		if _respond_left <= 0.0:
			_lose()
		return
	if _knows_hideout and _is_indoors():
		return
	_unseen += delta
	if _unseen > data.lose_seconds[wanted.level - 1]:
		_lose()
	elif _unseen > data.blink_seconds and not _said_lost_sight:
		_said_lost_sight = true
		_said_spotted = false
		EventBus.game_event.emit(EVENT_LOST_SIGHT, _get_place(_last_seen))


func _lose() -> void:
	clear_wanted(&"lost")
	EventBus.message_requested.emit(tr("POLICE_LOST"))


func _is_indoors() -> bool:
	return player.global_position.y > INDOOR_HEIGHT


## Robert knows where the player hides when he saw the player go in.
func _update_hideout() -> void:
	var is_indoors := _is_indoors()
	if is_indoors and not _was_indoors and wanted.level > 0 and _has_arrived and _unseen < 2.0:
		_knows_hideout = true
	elif not is_indoors:
		_knows_hideout = false
	_was_indoors = is_indoors


func _get_player_velocity() -> Vector3:
	return player.vehicle.linear_velocity if player.is_driving() else player.velocity


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A place for an event of the radio, with whatever else has to be told.
static func _get_place(at: Vector3, info: Dictionary = {}) -> Dictionary:
	if at.is_finite():
		info["x"] = at.x
		info["z"] = at.z
	return info


# --- Patrol ---------------------------------------------------------------------------------

func _create_car() -> void:
	car = PatrolCar.new()
	car.name = "PatrolCar"
	car.start(traffic, data)
	add_child(car)
	car.arrived.connect(_on_car_arrived)
	var center := Vector2(player.global_position.x, player.global_position.z)
	if not _place_car_near(center, 160.0, 380.0):
		car.place_at(Vector2.ZERO, data.patrol_radius)


## Puts the car on a lane at some distance of a place, driving.
func _place_car_near(center: Vector2, nearest: float, furthest: float) -> bool:
	for attempt in 12:
		var spot := center + Vector2.from_angle(randf() * TAU) * randf_range(nearest, furthest)
		var found := car.find_lane(spot, 60.0, Vector2.ZERO)
		if found.is_empty():
			continue
		var way: LaneGraph.Way = found[0]
		var pose := way.sample(found[1])
		var at := Vector3(pose.x, 0.0, pose.y)
		# Not where the player sees him pop up.
		if _flat_distance(at, player.global_position) < nearest * 0.7 or not traffic.is_hidden(at):
			continue
		return car.place_at(Vector2(pose.x, pose.y), 10.0)
	return false


func _patrol(delta: float) -> void:
	if car == null:
		return
	car.hurry = 0
	car.quarry = null
	car.set_alarm(false)
	if mode == Mode.HUNT:
		mode = Mode.PATROL
	if mode == Mode.STAND:
		_stand(delta)
	elif officer.is_out:
		_walk_to_car(data.walk_speed * 1.6)
	elif car.is_standing:
		car.has_driver = true
		car.drive_on()
	elif not car.has_goal() and not car.is_gliding():
		car.halt = false
		_roam_left -= delta
		if _roam_left <= 0.0:
			_roam_left = ROAM_SECONDS
			_choose_patrol_goal()


## A quiet street somewhere in the village, to stand beside the car for a while.
func _choose_patrol_goal() -> void:
	var spot := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * data.patrol_radius
	for id in traffic.graph.get_lanes_near(spot, 60.0):
		var way := traffic.graph.get_way(id)
		if way.kind >= QUIET_KIND and way.length > 30.0 and way.flags == 0:
			car.go_to(way, randf_range(10.0, way.length - 10.0))
			return


func _on_car_arrived() -> void:
	if wanted.level == 0 and mode == Mode.PATROL and not _is_arresting:
		mode = Mode.STAND
		_stand_left = randf_range(data.stand_seconds.x, data.stand_seconds.y)
		car.stand(true)
		EventBus.game_event.emit(EVENT_STANDING, _get_place(car.global_position))


func _stand(delta: float) -> void:
	if car.is_gliding():
		return
	if not officer.is_out:
		car.has_driver = false
		officer.appear(car.global_transform * Vector3(car.half.x + 0.75, 0.0, -0.4), car.global_rotation.y - PI * 0.5)
		return
	_stand_left -= delta
	var distance := officer.global_position.distance_to(player.global_position)
	var is_near := distance < 8.0 and not player.is_driving()
	if is_near:
		officer.face(player.global_position)
	officer.set_greeting(distance < data.greet_distance * 2.0 and not player.is_driving())
	if _stand_left <= 0.0 and not is_near:
		_step_in()
		mode = Mode.PATROL
		_roam_left = 0.0


func _on_greeted(_who_greets: Player = null) -> void:
	if wanted.level > 0 or _is_arresting:
		return
	officer.face(player.global_position)
	officer.wave()
	officer.say(_pick("chatter"))
	_stand_left = maxf(_stand_left, 8.0)


## The next line of a list in the texts.
func _pick(key: String) -> String:
	var lines: Array = _texts.get(key, [])
	if lines.is_empty():
		return ""
	var index: int = _next_line.get(key, randi() % lines.size())
	_next_line[key] = index + 1
	return str(lines[index % lines.size()])


# --- Chase ----------------------------------------------------------------------------------

## From far away Robert happened to be a bit closer, so help does not take minutes.
func _come_closer() -> void:
	if car == null or officer.is_out or not _last_seen.is_finite():
		return
	if _flat_distance(car.global_position, _last_seen) > data.respond_distance:
		_place_car_near(Vector2(_last_seen.x, _last_seen.z), data.respond_start * 0.9, data.respond_start * 1.1)


func _hunt(delta: float) -> void:
	if car == null:
		return
	mode = Mode.HUNT
	car.hurry = wanted.level
	car.set_alarm(true)
	var target := _last_seen
	if _sees and player.is_driving():
		target += _last_velocity * data.predict_seconds[wanted.level - 1]
	if officer.is_out:
		_hunt_on_foot(target)
	else:
		_hunt_by_car(target, delta)
	_shout(delta)


func _hunt_by_car(target: Vector3, delta: float) -> void:
	if car.is_gliding():
		return
	if car.is_standing:
		car.has_driver = true
		car.set_siren(true)
		car.drive_on()
		return
	car.quarry = player
	if player.is_driving():
		car.quarry = player.vehicle
	var gap := _flat_distance(car.global_position, player.global_position)
	var is_slow := not player.is_driving() or player.vehicle.linear_velocity.length() < data.catch_speed * 2.0
	var at_goal := _flat_distance(car.global_position, _last_seen) < 30.0
	var wants_out := false
	if _sees and is_slow and gap < data.step_out_distance:
		wants_out = not player.is_driving() or gap > data.catch_car_distance
	elif _sees and not player.is_driving() and not car.has_goal() and gap < data.give_up_distance * 3.0:
		# The road ends here, the player stands in a field.
		wants_out = true
	var waits := _knows_hideout and _is_indoors() and at_goal
	car.halt = wants_out or waits or (_sees and is_slow and gap < data.catch_car_distance)
	if wants_out and car.speed < 1.0:
		_step_out()
		return
	if car.halt:
		return
	_since_plan += delta
	if _since_plan < data.replan_seconds or car.is_planning():
		return
	_since_plan = 0.0
	if not _sees and _has_arrived and at_goal:
		# Looks around in the neighborhood.
		car.clear_goal()
		if not _said_searching:
			_said_searching = true
			EventBus.game_event.emit(EVENT_SEARCHING, _get_place(_last_seen))
		return
	var heading := Vector2.ZERO
	if _sees and player.is_driving() and _last_velocity.length() > 2.0:
		heading = Vector2(_last_velocity.x, _last_velocity.z).normalized()
	var spot := Vector2(target.x, target.z)
	if car.has_goal() and spot.distance_to(_plan_spot) < 6.0:
		return
	_plan_spot = spot
	var found := car.find_lane(spot, 45.0, heading)
	if found.is_empty():
		found = car.find_lane(spot, 120.0, Vector2.ZERO)
	if not found.is_empty():
		car.go_to(found[0], found[1])


func _hunt_on_foot(target: Vector3) -> void:
	officer.set_greeting(false)
	officer.pace = data.run_speed[wanted.level - 1]
	var gap := _flat_distance(officer.global_position, player.global_position)
	var is_leaving := player.is_driving() and player.vehicle.linear_velocity.length() > 4.0 and gap > 12.0
	var is_far := gap > data.give_up_distance * (3.0 if _sees and not player.is_driving() else 1.0)
	var is_lost := not _sees and _flat_distance(officer.global_position, _last_seen) < 2.5 \
			and not (_knows_hideout and _is_indoors())
	if is_leaving or is_far or is_lost:
		_goes_back = true
	elif _sees and not player.is_driving() and gap < 15.0:
		_goes_back = false
	if _goes_back:
		_walk_to_car(officer.pace)
		return
	officer.goal = target
	officer.stop_distance = 1.1
	if _sees and player.is_driving():
		# To the window of the driver.
		var side := player.vehicle.data.body_size.x * 0.5 + 0.7
		officer.goal = player.vehicle.global_transform * Vector3(-side, 0.0, -0.95)
		officer.stop_distance = 0.3


func _walk_to_car(pace: float) -> void:
	var door := car.global_transform * Vector3(-car.half.x - 0.7, 0.0, 0.0)
	officer.set_greeting(false)
	officer.pace = pace
	officer.goal = door
	officer.stop_distance = 0.5
	if _flat_distance(officer.global_position, door) < 1.6:
		_step_in()


func _step_out() -> void:
	car.has_driver = false
	car.stand(false)
	car.set_siren(false)
	officer.appear(car.global_transform * Vector3(-car.half.x - 0.8, 0.0, 0.0), car.global_rotation.y)
	_goes_back = false


func _step_in() -> void:
	officer.retire()
	_goes_back = false
	_plan_spot = Vector2.INF
	car.has_driver = true
	car.set_siren(true)
	car.drive_on()
	_since_plan = INF


func _shout(delta: float) -> void:
	_since_shout += delta
	if _since_shout < SHOUT_INTERVAL or not _sees:
		return
	if _flat_distance(get_robert_position(), player.global_position) > SHOUT_DISTANCE:
		return
	_since_shout = 0.0
	var line := _pick("shouts")
	if officer.is_out:
		officer.say(line)
	else:
		EventBus.message_requested.emit("%s: %s" % [_who.text, line])


func _show_blip() -> void:
	var is_shown := wanted.level > 0 and car != null
	if is_shown:
		var is_blue := Time.get_ticks_msec() % 800 < 400
		EventBus.blip_changed.emit(BLIP, get_robert_position(), Color(0.3, 0.5, 1.0) if is_blue else Color(1.0, 0.3, 0.25))
	elif _has_blip:
		EventBus.blip_changed.emit(BLIP, Vector3.INF, Color.WHITE)
	_has_blip = is_shown


# --- Arrest ---------------------------------------------------------------------------------

func _can_arrest() -> bool:
	if player.is_down or not player.can_act():
		return false
	return not (is_busy.is_valid() and is_busy.call())


func _check_catch(delta: float) -> void:
	var robert := get_robert_position()
	if not robert.is_finite() or not _can_arrest():
		_catch = 0.0
		return
	var is_caught := false
	var needed := data.catch_seconds
	if _is_indoors():
		# He comes in after the player.
		var reach := 6.0 if officer.is_out else data.indoor_distance
		is_caught = _knows_hideout and _flat_distance(robert, _last_seen) < reach
		needed = data.indoor_seconds
	elif _sees and absf(robert.y - player.global_position.y) < 3.0:
		var gap := _flat_distance(robert, player.global_position)
		if player.is_driving():
			var reach := 3.5 if officer.is_out else data.catch_car_distance
			is_caught = gap < reach and player.vehicle.linear_velocity.length() < data.catch_speed
		elif officer.is_out:
			is_caught = gap < data.catch_distance
			needed = 0.25
		else:
			is_caught = gap < data.catch_car_distance and player.velocity.length() < 1.0
	_catch = _catch + delta if is_caught else 0.0
	if _catch >= needed:
		_arrest(_is_indoors())


## A talk, the bill and a lift home. Works from every place: a vehicle, a house, a shop.
func _arrest(is_indoors: bool) -> void:
	_is_arresting = true
	_catch = 0.0
	var level := wanted.level
	EventBus.game_event.emit(EVENT_ARREST, {"level": level})
	if car != null:
		car.halt = true
		car.set_siren(false)
	officer.goal = Vector3.INF
	player.leave_vehicle()
	_hold_player(true)
	if officer.is_out and not is_indoors:
		officer.face(player.global_position)
	var cars := _get_stolen()
	var bill := WantedLevel.settle(level, GameState.get_euros(), _loot, data)
	var lines: Array[String] = []
	if is_indoors:
		lines.append(str(_texts.get("indoors", "")))
	var talks: Array = (_texts.get("arrest", {}) as Dictionary).get(str(level), [])
	if not talks.is_empty():
		var talk: Array = talks[randi() % talks.size()]
		for line: Variant in talk:
			lines.append(str(line))
	if bill["loot"] > 0.0:
		lines.append(str(_texts.get("loot", "%s")) % DutchFormat.euros(bill["loot"]))
	if not cars.is_empty():
		lines.append(str(_texts.get("cars", "")))
	if bill["fine"] > 0.0:
		lines.append(_pick("fine") % DutchFormat.euros(bill["fine"]))
	else:
		lines.append(_pick("broke"))
	lines.append(str(_texts.get("home", "")))
	await _say(lines)
	await _fade_to(1.0)
	_hold_player(false)
	# Somebody who passed out in the meantime is already brought home.
	if not player.is_down:
		if bill["loot"] > 0.0:
			GameState.pay(bill["loot"], tr("POLICE_LOOT"))
		if bill["fine"] > 0.0:
			GameState.pay(bill["fine"], tr("POLICE_FINE"))
		player.leave_vehicle()
		_return_cars(cars)
		var home := HomeManager.get_home_start(GameState.hero)
		await _go_to(home)
		await get_tree().create_timer(DARK_SECONDS, false).timeout
		if player.global_position.distance_to(home.origin) > HOME_DISTANCE:
			await _go_to(home)
		_drive_off(home.origin)
		EventBus.message_requested.emit(tr("POLICE_HOME"))
	clear_wanted(&"arrest")
	_grace = data.grace_seconds
	arrested.emit(level, bill["fine"])
	await _fade_to(0.0)
	_is_arresting = false


func _hold_player(is_held: bool) -> void:
	player.set_physics_process(not is_held)
	player.set_process_unhandled_input(not is_held)
	if is_held:
		player.velocity = Vector3.ZERO


func _say(lines: Array[String]) -> void:
	for line in lines:
		if line.is_empty():
			continue
		_line.text = line
		_line_left = LINE_SECONDS + line.length() * SECONDS_PER_CHARACTER
		_talk.show()
		await _line_done
	_talk.hide()


func _fade_to(alpha: float) -> void:
	if alpha > 0.0 and not _fade.visible:
		_fade.modulate.a = 0.0
		_fade.show()
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, FADE_SECONDS)
	await tween.finished
	_fade.visible = alpha > 0.0


func _go_to(place: Transform3D) -> void:
	if travel.is_valid():
		await travel.call(place)
	else:
		player.teleport(place.origin + Vector3.UP * 0.1, place.basis.get_euler().y)


func _get_stolen() -> Array[RaycastVehicle]:
	var cars: Array[RaycastVehicle] = []
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and vehicle is StreetCar:
			cars.append(vehicle)
	return cars


## The cars from the traffic go back to their owners.
func _return_cars(cars: Array[RaycastVehicle]) -> void:
	for vehicle in cars:
		if not is_instance_valid(vehicle) or vehicle.has_driver:
			continue
		vehicles.erase(vehicle)
		if traffic != null:
			traffic.stolen.erase(vehicle as StreetCar)
			traffic.vehicles.erase(vehicle)
		EventBus.blip_changed.emit(StringName(vehicle.name), Vector3.INF, Color.WHITE)
		vehicle.queue_free()


## After the lift home Robert drives on from the street in front of it.
func _drive_off(home: Vector3) -> void:
	if car == null:
		return
	officer.retire()
	car.has_driver = true
	car.hurry = 0
	car.quarry = null
	car.halt = false
	car.set_alarm(false)
	car.place_at(Vector2(home.x, home.z), 80.0)
	mode = Mode.PATROL
	_roam_left = 0.0
