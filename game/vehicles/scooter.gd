class_name Scooter
extends RaycastVehicle
## A scooter. Below the surface it drives on four narrow wheels and never falls over. What is seen has two wheels,
## leans into the bends and carries the hero, who puts a foot down at standstill.

const BOONE_SCENE: PackedScene = preload("res://characters/boone.tscn")
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
const GRAVITY: float = 9.8
## Height of the hip joint above the saddle.
const SADDLE_TO_HIPS: float = 0.1
const ENGINE_RATE: int = 22050
const ENGINE_HERTZ: float = 62.0

@export var paint: Color = Color(0.45, 0.68, 0.62)
## Carries the box of the cafetaria.
@export var has_box: bool = false

@export_group("Leaning")
@export var max_lean_degrees: float = 38.0
@export var lean_speed: float = 7.0
## Lean to the side of the foot on the ground, in degrees.
@export var standing_lean_degrees: float = 4.0
## Below this speed in m/s the rider puts a foot down.
@export var foot_down_speed: float = 1.6

@export_group("Staying upright")
## Torque per kilogram and per radian of roll, and per radian per second.
@export var righting_strength: float = 26.0
@export var righting_damping: float = 3.0
## Seconds on its side before the scooter stands up by itself.
@export var stand_up_seconds: float = 1.2

static var _engine_sound: AudioStreamWAV = null

var _lean_angle: float = 0.0
var _foot_down: float = 1.0
var _spin: float = 0.0
var _fallen_seconds: float = 0.0
var _rider: Boone = null
var _rider_bones: Dictionary[String, Node3D] = {}

@onready var _lean: Node3D = %Lean
@onready var _fork: Node3D = %Fork
@onready var _fork_rest: Basis = _fork.basis
@onready var _front_wheel: MeshInstance3D = %FrontWheel
@onready var _rear_wheel: MeshInstance3D = %RearWheel
@onready var _seat: Marker3D = %Seat
@onready var _engine: AudioStreamPlayer3D = %Engine
@onready var _sign: Label3D = %Sign


func _ready() -> void:
	super()
	var meshes := ScooterBuilder.build(paint, has_box)
	(%Body as MeshInstance3D).mesh = meshes["body"]
	(_fork.get_node("Mesh") as MeshInstance3D).mesh = meshes["fork"]
	_front_wheel.mesh = meshes["wheel"]
	_rear_wheel.mesh = meshes["wheel"]
	_sign.visible = has_box
	_sign.text = tr("SCOOTER_BOX_SIGN")
	_sign.position = ScooterBuilder.BOX_CENTER + Vector3(0, 0, ScooterBuilder.BOX_SIZE.z * 0.5 + 0.004)
	_engine.stream = get_engine_sound()
	EventBus.player_exited_vehicle.connect(_on_player_exited)


func has_rider() -> bool:
	return _rider != null


## Lean of what is seen, in radians. Positive is to the left.
func get_lean() -> float:
	return _lean_angle


func _physics_process(delta: float) -> void:
	super(delta)
	_stay_upright(delta)
	_update_visual(delta)
	_update_engine(delta)


## Wheels this narrow would tip over in every bend, so the body is held level.
func _stay_upright(delta: float) -> void:
	var forward := global_basis.z
	var roll := asin(clampf(global_basis.x.y, -1.0, 1.0))
	if global_basis.y.y < 0.0:
		roll = PI * signf(roll) - roll
	apply_torque(forward * -(roll * righting_strength + angular_velocity.dot(forward) * righting_damping) * mass)
	_fallen_seconds = _fallen_seconds + delta if global_basis.y.y < 0.5 else 0.0
	if _fallen_seconds > stand_up_seconds:
		_fallen_seconds = 0.0
		reset_upright()


func _update_visual(delta: float) -> void:
	var speed := get_forward_speed()
	var wanted := atan(speed * angular_velocity.dot(global_basis.y) / GRAVITY)
	wanted = clampf(wanted, -deg_to_rad(max_lean_degrees), deg_to_rad(max_lean_degrees))
	var is_standing := has_driver and absf(speed) < foot_down_speed
	_foot_down = move_toward(_foot_down, 1.0 if is_standing else 0.0, delta * 4.0)
	if not has_driver:
		wanted = 0.0
	elif get_grounded_wheel_count() > 0:
		wanted += deg_to_rad(standing_lean_degrees) * _foot_down
	_lean_angle = lerpf(_lean_angle, wanted, 1.0 - exp(-lean_speed * delta))
	_lean.rotation.z = _lean_angle

	_spin = wrapf(_spin - speed / ScooterBuilder.WHEEL_RADIUS * delta, -PI, PI)
	_fork.basis = _fork_rest * Basis(Vector3.UP, _wheels[0].steer_angle)
	_front_wheel.rotation.x = _spin
	_rear_wheel.rotation.x = _spin
	if _rider != null:
		_pose_rider(delta)


# --- Rider ----------------------------------------------------------------------------------

func _on_player_entered(entered: RaycastVehicle) -> void:
	super(entered)
	if entered == self:
		seat_rider(GameState.hero, HeroSelect.get_look(GameState.hero, PeopleManager.load_people()))


func _on_player_exited(left: RaycastVehicle) -> void:
	if left == self:
		remove_rider()


## Puts the body of a hero on the saddle. look comes from the people data; when it is empty the look of the hero
## is read from there, and somebody without any look rides with the plain body of the scenes.
func seat_rider(hero: StringName, look: Dictionary) -> void:
	remove_rider()
	if look.is_empty():
		look = HeroSelect.get_look(hero, PeopleManager.load_people())
	if look.is_empty():
		_rider = BOONE_SCENE.instantiate()
	else:
		var person: PersonVisual = PERSON_SCENE.instantiate()
		person.setup(look)
		_rider = person
	_lean.add_child(_rider)
	for bone: String in ["Hips", "Hips/Spine", "Hips/Spine/Head"]:
		_rider_bones[bone.get_file()] = _rider.get_node(bone)
	for side: String in ["Right", "Left"]:
		_rider_bones["Arm" + side] = _rider.get_node("Hips/Spine/Arm" + side)
		_rider_bones["Forearm" + side] = _rider.get_node("Hips/Spine/Arm%s/Forearm%s" % [side, side])
		_rider_bones["Thigh" + side] = _rider.get_node("Hips/Thigh" + side)
		_rider_bones["Shin" + side] = _rider.get_node("Hips/Thigh%s/Shin%s" % [side, side])
		_rider_bones["Foot" + side] = _rider.get_node("Hips/Thigh%s/Shin%s/Foot%s" % [side, side, side])
	_foot_down = 1.0
	_pose_rider(0.01)
	_engine.play()


func remove_rider() -> void:
	if _rider != null:
		_rider.queue_free()
		_rider = null
		_rider_bones.clear()
	_engine.stop()


## Sits on the saddle with the hands on the handlebar and the feet on the floor of the scooter.
func _pose_rider(delta: float) -> void:
	_rider.update_motion(0.0, 0.0, true, delta)
	var size := _rider.scale.y
	var hips := _rider_bones["Hips"]
	_rider.position = _seat.position + Vector3(0, SADDLE_TO_HIPS - hips.position.y * size, 0)
	var forward_speed := get_forward_speed()
	# Leans forward at speed, and against the bend with the head.
	var tuck := clampf(forward_speed / 26.0, 0.0, 1.0)
	_rider_bones["Spine"].rotation = Vector3(-0.1 - 0.16 * tuck, 0, 0)
	_rider_bones["Head"].rotation = Vector3(0.08 + 0.12 * tuck, -steer * 0.25, -_lean_angle * 0.6)
	for side: String in ["Right", "Left"]:
		var out := 1.0 if side == "Right" else -1.0
		# The left foot stands on the ground when the scooter stands still.
		var down := _foot_down if side == "Left" else 0.0
		var turn := _wheels[0].steer_angle * out
		_rider_bones["Arm" + side].rotation = Vector3(0.98 + 0.1 * tuck + turn * 0.35, 0, out * 0.2)
		_rider_bones["Forearm" + side].rotation = Vector3(0.42 - turn * 0.5, 0, out * -0.12)
		_rider_bones["Thigh" + side].rotation = Vector3(1.32, 0, out * 0.1).lerp(Vector3(0.5, 0, out * 0.42), down)
		_rider_bones["Shin" + side].rotation = Vector3(-1.3, 0, 0).lerp(Vector3(-0.3, 0, 0), down)
		_rider_bones["Foot" + side].rotation = Vector3(0.0, 0, 0).lerp(Vector3(-0.2, 0, -out * 0.3), down)


# --- Sound ----------------------------------------------------------------------------------

func _update_engine(delta: float) -> void:
	if not _engine.playing:
		return
	var revs := clampf(absf(get_forward_speed()) * 3.6 / data.top_speed_kmh, 0.0, 1.0)
	var wanted := 0.75 + 1.5 * revs + 0.25 * throttle
	_engine.pitch_scale = lerpf(_engine.pitch_scale, wanted, 1.0 - exp(-9.0 * delta))
	_engine.volume_db = lerpf(_engine.volume_db, -15.0 + 7.0 * maxf(throttle, revs), 1.0 - exp(-9.0 * delta))


## One second of two-stroke buzz that loops: sharp bangs with a rattle that changes from bang to bang.
static func get_engine_sound() -> AudioStreamWAV:
	if _engine_sound != null:
		return _engine_sound
	var count := ENGINE_RATE
	var data_bytes := PackedByteArray()
	data_bytes.resize(count * 2)
	var bangs := roundi(ENGINE_HERTZ)
	var random := RandomNumberGenerator.new()
	random.seed = 180
	var strengths := PackedFloat32Array()
	for i in bangs:
		strengths.append(random.randf_range(0.7, 1.0))
	for i in count:
		var time := float(i) / count
		var cycle := time * bangs
		var phase := fposmod(cycle, 1.0)
		var bang := strengths[floori(cycle) % bangs]
		var value := bang * exp(-phase * 7.0) * sin(TAU * phase * 3.0)
		value += 0.35 * exp(-phase * 3.0) * sin(TAU * phase * 7.0 + 1.0)
		value += 0.2 * sin(TAU * phase)
		data_bytes.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 0.55 * 32767.0))
	_engine_sound = AudioStreamWAV.new()
	_engine_sound.format = AudioStreamWAV.FORMAT_16_BITS
	_engine_sound.mix_rate = ENGINE_RATE
	_engine_sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_engine_sound.loop_end = count
	_engine_sound.data = data_bytes
	return _engine_sound
