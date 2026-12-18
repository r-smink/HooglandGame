class_name Punch
extends Node3D
## Timing, target and effect of a punch. Only bodies with take_hit() are hit, friends step back.

const MAX_FOUND: int = 16
const CHEST_HEIGHT: float = 1.1
## How far a target may be to the side, as the cosine of the angle.
const MIN_FACING: float = 0.35
## Nobody punches with a child this close.
const CHILD_DISTANCE: float = 5.0
const VOLUME_DB: float = -6.0
const MIX_RATE: int = 22050
const SOUND_SECONDS: float = 0.17

static var _sound: AudioStreamWAV = null

var data: PlayerData

var _time: float = INF
var _has_struck: bool = true
var _is_left: bool = true
var _strength: float = 1.0
var _facing: Vector3 = Vector3.FORWARD

@onready var _puncher: CollisionObject3D = get_parent()


func is_busy() -> bool:
	return _time < data.punch_seconds


## Punches to one side, left and right in turn.
func start(body: Boone, direction: Vector3, strength: float) -> void:
	_time = 0.0
	_has_struck = false
	_is_left = not _is_left
	_strength = strength
	_facing = direction
	body.punch(_is_left, data.punch_hit_seconds, data.punch_seconds)


func stop() -> void:
	_time = INF
	_has_struck = true


## Direction of the current punch.
func get_facing() -> Vector3:
	return _facing


func _physics_process(delta: float) -> void:
	if not is_busy():
		return
	_time += delta
	if not _has_struck and _time >= data.punch_hit_seconds:
		_has_struck = true
		_strike()


func _strike() -> void:
	var target := find_target([_facing])
	if target == null:
		return
	if target.has_method("take_hit"):
		var at := target.global_position.lerp(_puncher.global_position, 0.3)
		at.y = _puncher.global_position.y + CHEST_HEIGHT + 0.15
		target.call("take_hit", _puncher.global_position, _strength)
		if target is Resident:
			EventBus.crime_committed.emit(&"assault", target.global_position)
		_show_effect(at)
	elif target.has_method("shy_away"):
		target.call("shy_away", _puncher.global_position)


## The nearest person in reach in front of one of the directions, or null.
func find_target(directions: Array[Vector3]) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := data.punch_reach
	for body in _find_bodies(data.punch_reach):
		if not body is Person and not body.has_method("take_hit"):
			continue
		var offset := body.global_position - _puncher.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > nearest_distance:
			continue
		var way := offset.normalized()
		var is_in_front := directions.any(func(direction: Vector3) -> bool: return direction.dot(way) > MIN_FACING)
		if (is_in_front or distance < 0.2) and not _is_behind_wall(body):
			nearest = body
			nearest_distance = distance
	return nearest


func is_child_near() -> bool:
	return _find_bodies(CHILD_DISTANCE).any(func(body: Node3D) -> bool:
		var person := body as Person
		return person != null and person._kind != "adult")


func _find_bodies(radius: float) -> Array[Node3D]:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = _puncher.global_position + Vector3.UP * CHEST_HEIGHT
	query.collision_mask = PhysicsLayers.CHARACTERS
	query.exclude = [_puncher.get_rid()]
	var bodies: Array[Node3D] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, MAX_FOUND):
		var body := hit["collider"] as Node3D
		if body != null:
			bodies.append(body)
	return bodies


func _is_behind_wall(body: Node3D) -> bool:
	var up := Vector3.UP * CHEST_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(
			_puncher.global_position + up, body.global_position + up, PhysicsLayers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _show_effect(at: Vector3) -> void:
	var dust := CPUParticles3D.new()
	dust.top_level = true
	dust.emitting = false
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.amount = 12
	dust.lifetime = 0.45
	dust.direction = _facing + Vector3.UP * 0.4
	dust.spread = 75.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.6
	dust.damping_min = 2.0
	dust.damping_max = 3.0
	dust.gravity = Vector3(0, 0.3, 0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.93, 0.88, 0.78, 0.75))
	fade.set_color(1, Color(0.93, 0.88, 0.78, 0.0))
	dust.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.07
	puff.height = 0.14
	puff.radial_segments = 8
	puff.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	puff.material = material
	dust.mesh = puff
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.finished.connect(dust.queue_free)
	add_child(dust)
	dust.global_position = at
	dust.emitting = true
	# Without sound nobody hears it, and the engine reports a leak if the game quits while it plays.
	if AudioServer.get_driver_name() == "Dummy":
		return
	var speaker := AudioStreamPlayer3D.new()
	speaker.stream = get_sound()
	speaker.volume_db = VOLUME_DB
	speaker.pitch_scale = randf_range(0.9, 1.1)
	speaker.finished.connect(speaker.queue_free)
	add_child(speaker)
	speaker.global_position = at
	speaker.play()


## A soft "pof": a low thump with some dull noise.
static func get_sound() -> AudioStreamWAV:
	if _sound != null:
		return _sound
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var count := int(SOUND_SECONDS * MIX_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var noise := 0.0
	for i in count:
		var share := float(i) / count
		phase += TAU * lerpf(170.0, 65.0, sqrt(share)) / MIX_RATE
		noise = lerpf(noise, random.randf_range(-1.0, 1.0), 0.12)
		var fade_in := minf(i / 40.0, 1.0)
		var value := sin(phase) * exp(-share * 5.0) * 0.6 + noise * exp(-share * 9.0) * 1.1
		# Ends at exactly zero, so it does not click.
		bytes.encode_s16(i * 2, int(clampf(value * fade_in * (1.0 - share), -1.0, 1.0) * 30000.0))
	_sound = AudioStreamWAV.new()
	_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_sound.mix_rate = MIX_RATE
	_sound.data = bytes
	return _sound
