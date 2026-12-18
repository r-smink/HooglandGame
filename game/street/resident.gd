class_name Resident
extends AnimatableBody3D
## Somebody without a name on the street. Walks over the network, chats, jumps aside and gets up after every fall.
## Residents moves all residents, so this script has no _physics_process of its own.

signal was_hit(resident: Resident)

enum State { WALK, STAND, TALK, STAGGER, LEAP, FALL, LIE, GET_UP, ANGRY, PUSH }

const ARRIVE_DISTANCE: float = 0.3
const TURN_SPEED: float = 6.0
const GRAVITY: float = 12.0
const RADIUS: float = 0.28
## From the hips to the top of the head.
const BODY_REACH: float = 0.95
## Height of the hips when standing, squatting and lying, in the size of the body before it is scaled.
const HIP_HEIGHT: float = 0.95
const SQUAT_HEIGHT: float = 0.42
const LIE_HEIGHT: float = 0.16
## Length of a straight leg, and the rest between it and the hips.
const LEG_LENGTH: float = 0.785
const LEG_REST: float = 0.165
const GET_UP_SECONDS: float = 1.3
const STAGGER_SECONDS: float = 0.65
const LEAP_SECONDS: float = 0.42
const LEAP_HEIGHT: float = 0.35
const PUSH_SECONDS: float = 0.9
const PUSH_MOMENT: float = 0.35
const PUSH_REACH: float = 1.7
const GROUND_INTERVAL: float = 0.35
const LOOK_INTERVAL: float = 0.25
const LOOK_AHEAD: float = 1.6
const LOOK_DISTANCE: float = 70.0
const PERSONAL_SPACE: float = 0.85
const NOTICE_DISTANCE: float = 5.5
## Seconds that somebody waits behind an obstacle before turning around.
const PATIENCE: float = 2.0
const CROSSING_PATIENCE: float = 9.0
const SPEECH_SECONDS: float = 3.2
const SPEECH_DISTANCE: float = 16.0
const SMALL_PARTS_DISTANCE: float = 30.0
const MEMORY: int = 6
const EYES: float = 1.6

const ANGRY_LINES: Array[String] = ["RESIDENT_ANGRY_1", "RESIDENT_ANGRY_2", "RESIDENT_ANGRY_3", "RESIDENT_ANGRY_4"]
const FLEE_LINES: Array[String] = ["RESIDENT_FLEE_1", "RESIDENT_FLEE_2", "RESIDENT_FLEE_3"]
const PUSH_LINES: Array[String] = ["RESIDENT_PUSH_1", "RESIDENT_PUSH_2"]
const DODGE_LINES: Array[String] = ["RESIDENT_DODGE_1", "RESIDENT_DODGE_2", "RESIDENT_DODGE_3"]

var data: ResidentData
var network: WalkNetwork
var player: Player = null
var random: RandomNumberGenerator
var state: State = State.STAND
var is_active: bool = false
var is_on_screen: bool = true
var player_distance: float = INF

## Position on the map. The height is in _ground and _height.
var _at: Vector3 = Vector3.ZERO
var _ground: float = 0.0
var _height: float = 0.0
var _yaw: float = 0.0
## Seconds left in this state.
var _seconds: float = 0.0
var _speed: float = 0.0
var _pace: float = 1.2
## Seconds of movement that the body still has to show.
var _unseen_seconds: float = 0.0

var _from: int = -1
var _next: int = -1
var _recent: PackedInt32Array = []
var _lane: float = 0.0
## 1 is the right hand side.
var _lane_side: float = 1.0
var _is_held_up: bool = false
var _blocked_seconds: float = 0.0
var _crossing_wait: float = 0.0
var _since_look: float = 0.0
var _since_ground: float = 0.0
var _partner: Resident = null
var _talk_rest: float = 0.0
var _has_waved: bool = false
var _speech_left: float = 0.0

## What somebody walks away from, and for how long.
var _danger: Vector3 = Vector3.INF
var _danger_seconds: float = 0.0
var _is_fleeing: bool = false
var _recent_hits: int = 0
var _hit_rest: float = 0.0
var _was_hit_by_player: bool = false
## Hit by the pistol: runs off after getting up.
var _was_shot: bool = false
var _has_pushed: bool = false
var _has_landed_push: bool = false
## Seconds until a threat is noticed, negative without a threat.
var _reaction: float = -1.0
var _motion: Vector3 = Vector3.ZERO
## Backwards is positive, a quarter turn is flat on the back.
var _tilt: float = 0.0
var _tilt_goal: float = 0.0
var _roll: float = 0.0
var _roll_speed: float = 0.0

var _size: float = 1.0
var _shadow_parts: Array[MeshInstance3D] = []
var _small_parts: Array[MeshInstance3D] = []
var _has_shadow: bool = true
var _has_small_parts: bool = true

@onready var _visual: PersonVisual = $Visual
@onready var _speech: Label3D = $Speech


## Call this before it enters the tree.
func setup(look: Dictionary) -> void:
	var visual: PersonVisual = get_node("Visual")
	visual.setup(look)
	_size = visual.scale.y
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_shadow_parts.append(part)
		else:
			_small_parts.append(part)


func _ready() -> void:
	retire()


## Appears between two points of the network and walks to the second one. Without points it looks for the network.
func appear(at: Vector3, from: int, next: int) -> void:
	is_active = true
	_at = Vector3(at.x, 0.0, at.z)
	_ground = at.y
	_height = 0.0
	_from = from
	_next = next
	_recent.clear()
	_speed = 0.0
	_pace = random.randf_range(data.walk_speed_min, data.walk_speed_max)
	_lane_side = 1.0
	_lane = data.lane
	_is_held_up = false
	_blocked_seconds = 0.0
	_crossing_wait = 0.0
	_since_look = random.randf() * LOOK_INTERVAL
	_since_ground = random.randf() * GROUND_INTERVAL
	_partner = null
	_talk_rest = random.randf_range(0.0, 10.0)
	_has_waved = random.randf() < 0.6
	_danger = Vector3.INF
	_danger_seconds = 0.0
	_is_fleeing = false
	_recent_hits = 0
	_was_hit_by_player = false
	_has_pushed = false
	_reaction = -1.0
	_tilt = 0.0
	_roll = 0.0
	player_distance = player.global_position.distance_to(at) if player != null else INF
	_visual.stop_gestures()
	_visual.limpness = 0.0
	_set_state(State.WALK)
	if next >= 0:
		_yaw = _yaw_to(network.get_position(next))
	collision_layer = PhysicsLayers.CHARACTERS
	show()
	_place()
	_unseen_seconds = 0.01
	animate()
	reset_physics_interpolation()


## Leaves the street and waits for the next time.
func retire() -> void:
	is_active = false
	collision_layer = 0
	_partner = null
	_speech_left = 0.0
	_speech.hide()
	hide()


func is_down() -> bool:
	return state in [State.FALL, State.LIE, State.GET_UP]


## Somebody who can be greeted or start a conversation.
func is_calm() -> bool:
	return is_active and state in [State.WALK, State.STAND, State.TALK] and _danger_seconds <= 0.0


func is_on_crossing() -> bool:
	return _from >= 0 and _next >= 0 and network.is_crossing(_from, _next)


func get_yaw() -> float:
	return _yaw


func _set_state(next: State, seconds: float = 0.0) -> void:
	state = next
	_seconds = seconds


# --- Every step -----------------------------------------------------------------------------

func step(delta: float) -> void:
	_seconds -= delta
	_talk_rest -= delta
	_hit_rest -= delta
	if _hit_rest < 0.0:
		_recent_hits = 0
	if _danger_seconds > 0.0:
		_danger_seconds -= delta
		if _danger_seconds <= 0.0:
			_danger = Vector3.INF
			_is_fleeing = false
	var before := _at
	match state:
		State.WALK:
			_walk(delta)
		State.STAND, State.TALK:
			_stand(delta)
		State.STAGGER:
			_stagger(delta)
		State.LEAP:
			_leap(delta)
		State.FALL:
			_fall(delta)
		State.LIE:
			if _seconds <= 0.0:
				_set_state(State.GET_UP, GET_UP_SECONDS)
		State.GET_UP:
			_get_up()
		State.ANGRY:
			_be_angry(delta)
		State.PUSH:
			_push_back(delta)
	if state != State.FALL:
		_find_ground(delta)
	_place()
	if _speech_left > 0.0:
		_speech_left -= delta
		_speech.visible = _speech_left > 0.0
	_unseen_seconds += delta
	_speed = Vector2(_at.x - before.x, _at.z - before.z).length() / delta


func _place() -> void:
	transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(_at.x, _ground + _height, _at.z))


## Moves the limbs for all steps since the last time.
func animate() -> void:
	_pose()
	_visual.attention = Vector3.INF
	if _is_player_close():
		_visual.attention = player.global_position + Vector3.UP * EYES
	elif _partner != null:
		_visual.attention = _partner.global_position + Vector3.UP * EYES
	var speed := _speed if state in [State.WALK, State.STAGGER] else 0.0
	_visual.animate(minf(speed, 6.0), minf(_unseen_seconds, 0.15))
	_unseen_seconds = 0.0


## Turns the body around the hips, so it can fall, roll and get up.
func _pose() -> void:
	var hips := lerpf(HIP_HEIGHT, LIE_HEIGHT, sin(absf(_tilt)))
	_visual.squat = 0.0
	if state == State.GET_UP:
		var share := 1.0 - _seconds / GET_UP_SECONDS
		hips = lerpf(LIE_HEIGHT, SQUAT_HEIGHT, smoothstep(0.0, 0.5, share))
		hips = lerpf(hips, HIP_HEIGHT, smoothstep(0.5, 1.0, share))
		_visual.squat = acos(clampf((hips - LEG_REST) / LEG_LENGTH, 0.0, 1.0)) * smoothstep(0.1, 0.5, share)
	var turn := Basis(Vector3.RIGHT, _tilt) * Basis(Vector3.UP, _roll)
	_visual.transform = Transform3D(turn.scaled(Vector3.ONE * _size),
			(Vector3.UP * hips - turn * (Vector3.UP * HIP_HEIGHT)) * _size)


## Far away the shadow and the eyes are left out.
func set_detail(distance: float, has_shadow: bool) -> void:
	player_distance = distance
	if has_shadow != _has_shadow:
		_has_shadow = has_shadow
		for part in _shadow_parts:
			part.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if has_shadow
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var has_small_parts := distance < SMALL_PARTS_DISTANCE
	if has_small_parts != _has_small_parts:
		_has_small_parts = has_small_parts
		for part in _small_parts:
			part.visible = has_small_parts


## Pavements are higher than the road.
func _find_ground(delta: float) -> void:
	_since_ground += delta
	if _since_ground < GROUND_INTERVAL or player_distance > 60.0:
		return
	_since_ground = 0.0
	var ground := get_ground(get_world_3d(), _at + Vector3.UP * _ground)
	if is_finite(ground):
		_ground = ground


## Height of the ground around this position, INF when the world is not loaded there.
static func get_ground(world: World3D, at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 1.8, PhysicsLayers.WORLD)
	var hit := world.direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else INF


func _is_blocked(step_by: Vector3) -> bool:
	var chest := Vector3(_at.x, _ground + 0.6, _at.z)
	var query := PhysicsRayQueryParameters3D.create(chest, chest + Vector3(step_by.x, 0, step_by.z), PhysicsLayers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _yaw_to(at: Vector3) -> float:
	var offset := Vector2(at.x - _at.x, at.z - _at.z)
	return atan2(-offset.x, -offset.y) if offset.length() > 0.05 else _yaw


func _turn_to(yaw: float, delta: float, speed: float = TURN_SPEED) -> void:
	_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-speed * delta))


func _is_player_close() -> bool:
	return player != null and player_distance < NOTICE_DISTANCE and not is_down() and not player.is_driving()


# --- Walking --------------------------------------------------------------------------------

func _walk(delta: float) -> void:
	if _next < 0:
		_find_network()
		return
	_look_ahead(delta)
	if _is_held_up:
		return
	var corner := network.get_position(_next)
	var way := corner - _at
	if _from >= 0 and _from != _next:
		var ahead := (corner - network.get_position(_from)).normalized()
		_lane = move_toward(_lane, data.lane * _lane_side, 0.5 * delta)
		way += Vector3(-ahead.z, 0, ahead.x) * _lane
	var distance := way.length()
	if distance < ARRIVE_DISTANCE:
		_arrive()
		return
	var heading := atan2(-way.x, -way.z)
	_turn_to(heading, delta)
	var pace := _pace
	if _danger_seconds > 0.0:
		pace = data.flee_speed if _is_fleeing else data.angry_speed
	elif absf(angle_difference(_yaw, heading)) > 0.9:
		pace *= 0.4
	_at += way / distance * minf(pace * delta, distance)


func _arrive() -> void:
	var before := _from
	_from = _next
	_recent.append(_from)
	if _recent.size() > MEMORY:
		_recent.remove_at(0)
	_next = network.choose_next(_from, before, _recent, random, _danger)
	if _next < 0:
		_next = _from
	if (_danger_seconds <= 0.0 and random.randf() < data.stand_chance and not network.is_crossing(_from, _next)
			and not (before >= 0 and network.is_crossing(before, _from))):
		_set_state(State.STAND, random.randf_range(3.0, 11.0))


## Goes to a point of the network without a wall in between.
func _find_network() -> void:
	for point: int in network.get_nearest(_at, 60.0).slice(0, 12):
		if not _is_blocked(network.get_position(point) - _at):
			_from = point
			_next = point
			return
	_set_state(State.STAND, 5.0)


func _turn_around() -> void:
	if _from >= 0:
		var next := _next
		_next = _from
		_from = next


## Passes others, and turns around when there is no way.
func _look_ahead(delta: float) -> void:
	_since_look += delta
	if _since_look < LOOK_INTERVAL:
		return
	_since_look = 0.0
	_is_held_up = false
	if _danger_seconds > 0.0 or player_distance > LOOK_DISTANCE:
		return
	var way := (network.get_position(_next) - _at).normalized()
	var chest := Vector3(_at.x, _ground + 0.9, _at.z)
	var query := PhysicsRayQueryParameters3D.create(chest, chest + way * LOOK_AHEAD,
			PhysicsLayers.PLAYER | PhysicsLayers.VEHICLES | PhysicsLayers.CHARACTERS | PhysicsLayers.PROPS)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_blocked_seconds = 0.0
		_lane_side = move_toward(_lane_side, 1.0, 0.1)
		return
	if _blocked_seconds == 0.0:
		_lane_side = -1.5 if _lane_side > 0.0 else 1.5
	_blocked_seconds += LOOK_INTERVAL
	_is_held_up = chest.distance_to(hit["position"]) < PERSONAL_SPACE
	if _blocked_seconds > PATIENCE:
		_is_held_up = false
		_blocked_seconds = 0.0
		_lane_side = 1.0
		_turn_around()


## Stops at the curb as long as a vehicle comes. delta is the time since the last call.
func wait_for_traffic(vehicles: Array[StreetVehicle], delta: float) -> void:
	if state != State.WALK or _danger_seconds > 0.0 or not is_on_crossing():
		_crossing_wait = 0.0
		return
	# Whoever is on the road already goes on.
	if Vector2(_at.x, _at.z).distance_to(network.points[_from]) > 0.7 or _crossing_wait > CROSSING_PATIENCE:
		return
	var middle := (network.get_position(_from) + network.get_position(_next)) * 0.5 + Vector3.UP * _ground
	for vehicle in vehicles:
		if vehicle.is_coming(middle, 1.8, 3.5):
			_crossing_wait += delta
			_is_held_up = true
			_since_look = 0.0
			return


# --- Standing and talking -------------------------------------------------------------------

func _stand(delta: float) -> void:
	if state == State.TALK and _partner != null:
		if _partner.is_active and _partner.state == State.TALK:
			_turn_to(_yaw_to(_partner._at), delta, 4.0)
		else:
			_seconds = 0.0
	elif _is_player_close() and player_distance < 3.0:
		_turn_to(_yaw_to(player.global_position), delta, 4.0)
	if _seconds <= 0.0:
		_partner = null
		_talk_rest = random.randf_range(20.0, 40.0)
		_set_state(State.WALK)


func can_chat() -> bool:
	return state == State.WALK and is_calm() and _talk_rest <= 0.0 and not _is_held_up and not is_on_crossing()


## Stops for a conversation with somebody else.
func chat_with(other: Resident, seconds: float) -> void:
	_partner = other
	_set_state(State.TALK, seconds)


## Says something in a conversation, without words on the screen.
func take_turn(seconds: float) -> void:
	_visual.talk(seconds)


## Answers the player.
func greet(line: String) -> void:
	_partner = null
	_has_waved = true
	_set_state(State.STAND, 3.0)
	_visual.wave(1.6)
	_visual.talk(2.4)
	say(line)


func notice_player() -> void:
	if _has_waved or not _is_player_close() or not is_calm():
		return
	if absf(angle_difference(_yaw, _yaw_to(player.global_position))) < 1.0:
		_has_waved = true
		_visual.wave(1.8)


func say(line: String) -> void:
	if player_distance < SPEECH_DISTANCE:
		_speech.text = line
		_speech_left = SPEECH_SECONDS
		_speech.show()


func _pick_line(keys: Array[String]) -> String:
	return tr(keys[random.randi() % keys.size()])


# --- Hits and falls -------------------------------------------------------------------------

## A punch from a position. Strength goes from 0 to 1. A hard hit, or a few light ones, knock somebody over.
func take_hit(from: Vector3, strength: float) -> void:
	if not is_active or is_down():
		return
	var away := Vector3(_at.x - from.x, 0.0, _at.z - from.z)
	var back := Basis(Vector3.UP, _yaw).z
	away = away.normalized() if away.length() > 0.05 else back
	_recent_hits += 1
	_hit_rest = 6.0
	_was_hit_by_player = true
	_alarm(from, 12.0)
	if strength >= data.knock_strength or _recent_hits >= data.hits_to_fall:
		_start_fall(away * (1.6 + 2.2 * clampf(strength, 0.0, 1.5)), 1.9, 0.0)
	else:
		_motion = away * 1.5
		_tilt_goal = 0.28 if back.dot(away) > 0.0 else -0.28
		_height = 0.0
		_set_state(State.STAGGER, STAGGER_SECONDS)
	was_hit.emit(self)


## Hit by the pistol of the player: falls over like after a hard punch, cartoonish and without blood, gets up and
## runs off. Nobody is hurt for longer than the fall.
func take_shot(from: Vector3, strength: float) -> void:
	if not is_active or is_down():
		return
	_was_shot = true
	take_hit(from, maxf(strength, data.knock_strength))


## Touched by a vehicle: rolls out of its way.
func tumble(vehicle: StreetVehicle) -> void:
	var local := vehicle.get_local(_at)
	var side := vehicle.body.global_basis.x * (1.0 if local.x >= 0.0 else -1.0)
	var motion := (vehicle.velocity * 0.75 + side * 3.0) * Vector3(1, 0, 1)
	motion = motion.limit_length(maxf(data.max_tumble_speed, vehicle.velocity.length() * 0.5))
	_was_hit_by_player = false
	_alarm(vehicle.body.global_position, 8.0)
	_start_fall(motion, 3.4, 9.0)
	was_hit.emit(self)
	var driven := vehicle.body as RaycastVehicle
	if driven != null and driven.has_driver:
		EventBus.crime_committed.emit(&"hit_and_run", _at)


## Stops everything because of a danger.
func _alarm(from: Vector3, seconds: float) -> void:
	_danger = from
	_danger_seconds = seconds
	_is_fleeing = false
	_is_held_up = false
	_reaction = -1.0
	_partner = null
	_visual.stop_gestures()


func _start_fall(motion: Vector3, up_speed: float, roll_speed: float) -> void:
	if absf(_tilt) > 1.0:
		# Lies down already and only moves on.
		_tilt_goal = PI * 0.5 * signf(_tilt)
	elif Basis(Vector3.UP, _yaw).z.dot(motion) >= 0.0:
		# On the back when the push comes from the front, otherwise on the belly.
		_yaw = atan2(motion.x, motion.z)
		_tilt_goal = PI * 0.5
	else:
		_yaw = atan2(-motion.x, -motion.z)
		_tilt_goal = -PI * 0.5
	_motion = motion + Vector3.UP * up_speed
	_roll_speed = roll_speed * (1.0 if random.randf() < 0.5 else -1.0)
	_height = maxf(_height, 0.01)
	_visual.limpness = 1.0
	# The player and the next punch go over somebody who lies down.
	collision_layer = 0
	_set_state(State.FALL)


func _fall(delta: float) -> void:
	_tilt = move_toward(_tilt, _tilt_goal, 5.0 * delta)
	_roll += _roll_speed * delta
	_motion.y -= GRAVITY * delta
	_height += _motion.y * delta
	var flat := Vector3(_motion.x, 0, _motion.z)
	if _height <= 0.0:
		_height = 0.0
		_motion.y = -_motion.y * 0.3 if _motion.y < -2.0 else 0.0
		flat = flat.move_toward(Vector3.ZERO, 9.0 * delta)
		_roll_speed = move_toward(_roll_speed, 0.0, 16.0 * delta)
	if flat.length() > 0.05:
		flat = _slide(flat, delta)
	# The head needs room on the ground, so whoever falls against something ends in front of it.
	var ahead := Basis(Vector3.UP, _yaw).z * signf(_tilt_goal)
	if absf(_tilt) < absf(_tilt_goal):
		_at -= ahead * minf(BODY_REACH - _get_room(ahead, BODY_REACH), 3.0 * delta)
	_motion.x = flat.x
	_motion.z = flat.z
	if _height > 0.0 or flat.length() > 0.05 or not is_equal_approx(_tilt, _tilt_goal):
		return
	# Ends flat on the back or the belly.
	_roll_speed = 0.0
	var flat_roll := roundf(_roll / PI) * PI
	_roll = move_toward(_roll, flat_roll, 5.0 * delta)
	if is_equal_approx(_roll, flat_roll):
		if absi(roundi(_roll / PI)) % 2 == 1:
			# Half a roll on the back is the belly, with the head on the same side.
			_tilt = -_tilt
			_tilt_goal = _tilt
			_yaw += PI
		_roll = 0.0
		_set_state(State.LIE, random.randf_range(data.lie_seconds_min, data.lie_seconds_max))


## Free space in a direction, up to the reach.
func _get_room(direction: Vector3, reach: float) -> float:
	var waist := Vector3(_at.x, _ground + 0.5, _at.z)
	var query := PhysicsRayQueryParameters3D.create(waist, waist + direction * reach,
			PhysicsLayers.WORLD | PhysicsLayers.PROPS | PhysicsLayers.VEHICLES)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return waist.distance_to(hit["position"]) if not hit.is_empty() else reach


## Moves over the ground, but not through walls and not into a ditch. Returns the speed that is left.
func _slide(flat: Vector3, delta: float) -> Vector3:
	var direction := flat.normalized()
	if _get_room(direction, BODY_REACH) < BODY_REACH:
		return Vector3.ZERO
	var next := _at + flat * delta
	var ground := get_ground(get_world_3d(), next + direction * RADIUS + Vector3.UP * _ground)
	if is_finite(ground):
		if ground < _ground - 0.25:
			return Vector3.ZERO
		_height = maxf(_height + _ground - ground, 0.0)
		_ground = ground
	_at = next
	return flat


func _get_up() -> void:
	var share := clampf(1.0 - _seconds / GET_UP_SECONDS, 0.0, 1.0)
	_tilt = _tilt_goal * (1.0 - smoothstep(0.0, 0.6, share))
	_visual.limpness = 1.0 - smoothstep(0.0, 0.45, share)
	if share >= 1.0:
		_tilt = 0.0
		_visual.limpness = 0.0
		collision_layer = PhysicsLayers.CHARACTERS
		_react()


func _stagger(delta: float) -> void:
	var share := clampf(1.0 - _seconds / STAGGER_SECONDS, 0.0, 1.0)
	_tilt = _tilt_goal * sin(share * PI)
	if not _is_blocked(_motion.normalized() * 0.4):
		_at += _motion * (1.0 - share) * delta
	if share >= 1.0:
		_tilt = 0.0
		_react()


## Chooses between pushing back, running away and being angry.
func _react() -> void:
	var choice := random.randf()
	if _was_shot:
		# After a shot nobody stays to argue.
		_was_shot = false
		choice = data.push_chance
	if choice < data.push_chance and _was_hit_by_player and not _has_pushed and _is_player_in_reach(PUSH_REACH + 0.6):
		_has_pushed = true
		_has_landed_push = false
		_set_state(State.PUSH, PUSH_SECONDS)
		_visual.push(0.5)
		say(_pick_line(PUSH_LINES))
	elif choice < data.push_chance + data.flee_chance:
		_danger_seconds = 9.0
		_is_fleeing = true
		_leave()
		say(_pick_line(FLEE_LINES))
	else:
		be_angry(random.randf_range(2.0, 3.0), _pick_line(ANGRY_LINES))


func _is_player_in_reach(reach: float) -> bool:
	return player != null and not player.is_driving() and player.global_position.distance_to(global_position) < reach


## Shakes a fist at the danger, and then walks off.
func be_angry(seconds: float, line: String) -> void:
	_set_state(State.ANGRY, seconds)
	_visual.shake_fist(seconds - 0.3)
	say(line)


## Stands next to a taken car and shouts, and looks for the pavement after that.
func start_as_driver(yaw: float, seconds: float, line: String) -> void:
	_yaw = yaw
	_danger = player.global_position
	_place()
	reset_physics_interpolation()
	be_angry(seconds, line)


func _be_angry(delta: float) -> void:
	if _danger.is_finite():
		_turn_to(_yaw_to(_danger), delta)
	if _seconds <= 0.0:
		_danger_seconds = 14.0
		_is_fleeing = false
		_leave()


func _push_back(delta: float) -> void:
	_turn_to(_yaw_to(player.global_position), delta, 12.0)
	if not _has_landed_push and _seconds < PUSH_SECONDS - PUSH_MOMENT:
		_has_landed_push = true
		if _is_player_in_reach(PUSH_REACH):
			EventBus.player_hurt.emit(data.push_damage, &"punch")
	if _seconds <= 0.0:
		_set_state(State.ANGRY, 1.6)
		_visual.shake_fist(1.3)


## Something happened nearby: walks or runs away from it.
func startle(from: Vector3) -> void:
	if not is_calm():
		return
	_alarm(from, random.randf_range(6.0, 10.0))
	_is_fleeing = random.randf() < 0.35
	_leave()


## Takes the end of the link that is away from the danger.
func _leave() -> void:
	_is_held_up = false
	_set_state(State.WALK)
	if _from < 0 or _next < 0 or not _danger.is_finite():
		return
	var away := _at - _danger
	if (network.get_position(_next) - _at).dot(away) < (network.get_position(_from) - _at).dot(away):
		_turn_around()


# --- Vehicles -------------------------------------------------------------------------------

## Jumps aside, or gets hit when there was no time. delta is the time since the last call.
func watch_vehicles(vehicles: Array[StreetVehicle], delta: float) -> void:
	var threat: StreetVehicle = null
	for vehicle in vehicles:
		if vehicle.is_touching(global_position, RADIUS * 0.6):
			_touch(vehicle, delta)
			return
		if absf(vehicle.speed) > 1.0 and vehicle.is_threatening(global_position, data.dodge_margin, data.dodge_seconds):
			threat = vehicle
	if threat == null or state == State.LEAP or is_down():
		_reaction = -1.0
	elif _reaction < 0.0:
		_reaction = random.randf() * data.reaction_seconds
	else:
		_reaction -= delta
		if _reaction <= 0.0:
			_jump_aside(threat)


func _touch(vehicle: StreetVehicle, delta: float) -> void:
	if vehicle.velocity.length() > data.tumble_speed:
		if state != State.FALL:
			tumble(vehicle)
		return
	# A slow or parked vehicle only moves people.
	var out := (vehicle.body.global_basis.x * Vector3(1, 0, 1)).normalized()
	if vehicle.get_local(global_position).x < 0.0:
		out = -out
	if _is_blocked(out * 0.6):
		out = -out
	_at += out * 2.5 * delta


func _jump_aside(vehicle: StreetVehicle) -> void:
	var local := vehicle.get_local(_at)
	var right := (vehicle.body.global_basis.x * Vector3(1, 0, 1)).normalized()
	var side := 1.0 if local.x >= 0.0 else -1.0
	var room := vehicle.half.x + data.dodge_margin + RADIUS + 0.3
	var way := right * side * maxf(room - absf(local.x), 0.9)
	if _is_blocked(way * 1.2):
		var other := -right * side * (room + absf(local.x))
		if not _is_blocked(other * 1.1):
			way = other
	_alarm(vehicle.body.global_position, 2.0)
	_motion = way / LEAP_SECONDS
	_tilt = 0.0
	_visual.push(0.3)
	_set_state(State.LEAP, LEAP_SECONDS)


func _leap(delta: float) -> void:
	var share := clampf(1.0 - _seconds / LEAP_SECONDS, 0.0, 1.0)
	_height = LEAP_HEIGHT * 4.0 * share * (1.0 - share)
	if not _is_blocked(_motion.normalized() * 0.4):
		_at += _motion * delta
	if share < 1.0:
		return
	_height = 0.0
	if random.randf() < 0.5:
		be_angry(1.8, _pick_line(DODGE_LINES))
	else:
		_set_state(State.WALK)
