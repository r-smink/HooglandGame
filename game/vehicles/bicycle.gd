class_name Bicycle
extends RaycastVehicle
## A city bike. Below the surface it rides on four narrow wheels and never falls over. What is seen has two wheels,
## leans into the bends and carries the hero, who pedals and puts a foot down at standstill. It has no fuel: pedalling
## costs stamina. Crashes and kerbs wear it down until parts break, see BicycleData.

## The condition or the broken parts changed.
signal condition_changed
## A part broke: one of FAULTS.
signal fault_added(fault: StringName)
signal bell_rung

## The broken parts, in the order in which they give way.
const MUDGUARD: StringName = &"mudguard"
const WHEEL: StringName = &"wheel"
const TYRE: StringName = &"tyre"
const CHAIN: StringName = &"chain"
const FAULTS: Array[StringName] = [MUDGUARD, WHEEL, TYRE, CHAIN]
const BELL_ACTION: StringName = &"bike_bell"
const FULL_CONDITION: float = 100.0

const BOONE_SCENE: PackedScene = preload("res://characters/boone.tscn")
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
const GRAVITY: float = 9.8
## Height of the hip joint above the saddle.
const SADDLE_TO_HIPS: float = 0.1
const ANKLE_HEIGHT: float = 0.115
## Length of the forearm up to the fist.
const FOREARM_LENGTH: float = 0.3
## A crash is a change of speed within this many physics steps, while the body touches something.
const IMPACT_STEPS: int = 6
const IMPACT_PAUSE: float = 0.6
const KERB_STEPS: int = 8
const KERB_PAUSE: float = 0.3
## The saddle goes down by this share of what the rider is shorter than the plain body (1.85 m).
const SADDLE_FIT: float = 0.85
## Tilt of a bent wheel on its axle, in radians.
const WHEEL_BEND: float = 0.13
## Loudness of the motor of an electric bike while it helps, and where it fades out. Softer than the freewheel.
const MOTOR_DB: float = -26.0
const MOTOR_SILENT_DB: float = -60.0

@export var paint: Color = Color(0.1, 0.24, 0.2):
	set(value):
		paint = value
		if is_node_ready():
			_build()
## The sprint key and the bell follow the keys of the player. Off for a rider that is steered by code.
@export var reads_input: bool = true
## Rebuilt with a battery and a motor in the rear wheel. The motor only helps while the rider pedals: the bike is
## faster and pedalling costs less, see the group Electric of BicycleData.
@export var is_electric: bool = false:
	set(value):
		if is_electric == value:
			return
		is_electric = value
		if is_node_ready():
			_apply_electric()

@export_group("Leaning")
@export var max_lean_degrees: float = 30.0
@export var lean_speed: float = 7.0
## Lean to the side of the foot on the ground, in degrees.
@export var standing_lean_degrees: float = 5.0
## Below this speed in m/s the rider puts a foot down.
@export var foot_down_speed: float = 1.0

@export_group("Staying upright")
## Torque per kilogram and per radian of roll, and per radian per second.
@export var righting_strength: float = 26.0
@export var righting_damping: float = 3.0
## Seconds on its side before the bike stands up by itself.
@export var stand_up_seconds: float = 1.2

## From 100, as new, to 0.
var condition: float = FULL_CONDITION
var faults: Array[StringName] = []
## The rider stands on the pedals.
var sprint: bool = false
## Set by the owner of the bike: the ground here is no road or path.
var on_rough_ground: bool = false
## The side to which a bent wheel pulls: -1 is left, 1 is right.
var pull_side: float = 1.0
var random := RandomNumberGenerator.new()

var _bike: BicycleData
## The data from the scene, shared with every other bike. An electric bike rides on its own copy with another name.
var _shared_data: BicycleData
var _is_tired: bool = false
var _lean_angle: float = 0.0
var _foot_down: float = 1.0
var _standing: float = 0.0
var _spin: float = 0.0
var _crank_angle: float = -1.0
var _fallen_seconds: float = 0.0
var _rough_meters: float = 0.0
var _recent_velocities: Array[Vector3] = []
var _recent_falls: Array[float] = []
var _past_compression: Array[float] = []
var _steps_since_touch: int = IMPACT_STEPS
var _impact_pause: float = 0.0
var _kerb_pause: float = 0.0
var _rider: Boone = null
var _rider_bones: Dictionary[String, Node3D] = {}

@onready var _lean: Node3D = %Lean
@onready var _fork: Node3D = %Fork
@onready var _fork_rest: Basis = _fork.basis
@onready var _front_wheel: MeshInstance3D = %FrontWheel
@onready var _rear_wheel: MeshInstance3D = %RearWheel
@onready var _mudguard: Node3D = %Mudguard
@onready var _saddle: MeshInstance3D = %Saddle
@onready var _crank: MeshInstance3D = %Crank
@onready var _pedals: Array[MeshInstance3D] = [%PedalRight, %PedalLeft]
@onready var _loose_chain: MeshInstance3D = %LooseChain
@onready var _electric_parts: MeshInstance3D = %ElectricParts
@onready var _electric_display: MeshInstance3D = %ElectricDisplay
@onready var _motor: AudioStreamPlayer3D = %Motor
@onready var _ticking: AudioStreamPlayer3D = %Ticking
@onready var _bell: AudioStreamPlayer3D = %Bell
@onready var _rattle: AudioStreamPlayer3D = %Rattle


func _ready() -> void:
	super()
	_shared_data = data as BicycleData
	_bike = _shared_data
	_build()
	_apply_electric()
	_past_compression.resize(_wheels.size())
	_past_compression.fill(0.0)
	_motor.stream = BikeSounds.get_motor()
	_ticking.stream = BikeSounds.get_ticking()
	_bell.stream = BikeSounds.get_bell()
	_rattle.stream = BikeSounds.get_rattle()
	add_bell_action()
	EventBus.player_exited_vehicle.connect(_on_player_exited)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	_show_faults()


## The bell gets its own key when the input settings do not know it yet.
static func add_bell_action() -> void:
	if InputMap.has_action(BELL_ACTION):
		return
	InputMap.add_action(BELL_ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	InputMap.action_add_event(BELL_ACTION, key)
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = JOY_BUTTON_X
	InputMap.action_add_event(BELL_ACTION, button)


func _build() -> void:
	var meshes := BicycleBuilder.build(paint)
	(%Frame as MeshInstance3D).mesh = meshes["frame"]
	_saddle.mesh = meshes["saddle"]
	(_mudguard.get_node("Mesh") as MeshInstance3D).mesh = meshes["mudguard"]
	(_fork.get_node("Mesh") as MeshInstance3D).mesh = meshes["fork"]
	_front_wheel.mesh = meshes["wheel"]
	_rear_wheel.mesh = meshes["wheel"]
	_crank.mesh = meshes["crank"]
	for pedal in _pedals:
		pedal.mesh = meshes["pedal"]
	_loose_chain.mesh = meshes["chain"]
	_electric_parts.mesh = meshes["electric"]
	_electric_display.mesh = meshes["display"]


## Shows or hides the battery, the motor and the display, and gives the bike its name. The values of the shared data
## stay as they are: an electric bike gets a copy of its own.
func _apply_electric() -> void:
	if is_electric:
		var own: BicycleData = _shared_data.duplicate()
		own.display_name = _shared_data.electric_display_name
		own.top_speed_kmh = _shared_data.electric_sprint_speed_kmh
		data = own
	else:
		data = _shared_data
		_motor.stop()
	_bike = data as BicycleData
	_electric_parts.visible = is_electric
	_electric_display.visible = is_electric


func _unhandled_input(event: InputEvent) -> void:
	if has_driver and reads_input and event.is_action_pressed(BELL_ACTION):
		ring_bell()


func ring_bell() -> void:
	_bell.play()
	bell_rung.emit()


func has_rider() -> bool:
	return _rider != null


## Lean of what is seen, in radians. Positive is to the left.
func get_lean() -> float:
	return _lean_angle


# --- Pedalling ------------------------------------------------------------------------------

func is_tired() -> bool:
	return _is_tired


## The legs push the bike forward.
func is_pedalling() -> bool:
	return has_driver and throttle > 0.0 and not has_fault(CHAIN) and get_forward_speed() > -REVERSE_SWITCH_SPEED


func is_sprinting() -> bool:
	return sprint and not _is_tired and is_pedalling()


## The motor of an electric bike pushes along. It only does so while the legs turn the chain: no pedalling or a
## broken chain means no help.
func is_motor_helping() -> bool:
	return is_electric and is_pedalling()


## The speed the rider can keep up now, with the motor, tired legs and broken parts counted in.
func get_pace_kmh() -> float:
	var pace := _bike.electric_calm_speed_kmh if is_electric else _bike.calm_speed_kmh
	if _is_tired:
		pace = _bike.electric_tired_speed_kmh if is_electric else _bike.tired_speed_kmh
	elif sprint:
		pace = _bike.electric_sprint_speed_kmh if is_electric else _bike.sprint_speed_kmh
	if has_fault(WHEEL):
		pace *= _bike.bent_wheel_speed
	if has_fault(TYRE):
		pace *= _bike.flat_tyre_speed
	return pace


## Stamina per second that pedalling costs now.
func get_effort_rate() -> float:
	if not is_pedalling() or _is_tired:
		return 0.0
	var rate := _bike.sprint_effort
	if not sprint:
		var ratio := clampf(get_forward_speed() * 3.6 / get_pace_kmh(), 0.0, 1.0)
		rate = _bike.calm_effort * lerpf(1.0, _bike.cruise_effort_share, ratio * ratio)
	if has_fault(TYRE):
		rate *= _bike.flat_tyre_effort
	if is_electric:
		rate *= _bike.electric_effort_share
	return rate * throttle


func _on_stamina_changed(ratio: float) -> void:
	if not has_driver:
		_is_tired = false
	elif ratio <= 0.001:
		_is_tired = true
	elif ratio >= _bike.tired_until_ratio:
		_is_tired = false


func _get_drive_force(forward_speed: float) -> float:
	if is_pedalling():
		var force := _bike.sprint_force if is_sprinting() else _bike.calm_force
		if is_electric:
			force = _bike.electric_sprint_force if is_sprinting() else _bike.electric_calm_force
		var ratio := clampf(forward_speed * 3.6 / get_pace_kmh(), 0.0, 1.0)
		return throttle * force * (1.0 - ratio * ratio)
	if has_driver and brake > 0.0 and throttle <= 0.0 and forward_speed < REVERSE_SWITCH_SPEED:
		var ratio := clampf(-forward_speed * 3.6 / _bike.back_speed_kmh, 0.0, 1.0)
		return -brake * _bike.calm_force * 0.5 * (1.0 - ratio * ratio)
	return 0.0


func _get_brake_force(forward_speed: float) -> float:
	var force := super(forward_speed)
	if not has_driver:
		return force
	force += _bike.rolling_force
	if has_fault(TYRE):
		force += _bike.flat_tyre_force
	# Slower legs or a broken part bring the bike back to its pace.
	if throttle > 0.0 and forward_speed * 3.6 > get_pace_kmh() * 1.05:
		force += _bike.pace_brake_force
	return force


func _update_steering(forward_speed: float, delta: float) -> void:
	super(forward_speed, delta)
	if not has_fault(WHEEL) or absf(forward_speed) < 0.5:
		return
	# A bent front wheel pulls to one side and swings with every turn.
	var angle := deg_to_rad(_bike.bent_wheel_pull * pull_side + _bike.bent_wheel_wobble * sin(_spin))
	for wheel in _wheels:
		if wheel.is_front:
			wheel.steer_angle -= angle


func _update_lamp() -> void:
	super()
	if _lamp != null:
		_lamp.light_energy *= 0.5


func _physics_process(delta: float) -> void:
	if not has_driver:
		sprint = false
	elif reads_input:
		sprint = Input.is_action_pressed(&"sprint")
	var effort := get_effort_rate() * delta
	if effort > 0.0:
		EventBus.effort_spent.emit(effort)
	super(delta)
	_stay_upright(delta)
	_check_impact(delta)
	_check_kerbs(delta)
	_ride_rough(delta)
	_update_visual(delta)
	_update_sounds(delta)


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


func reset_upright() -> void:
	super()
	_forget_motion()


func teleport(pose: Transform3D) -> void:
	super(pose)
	_forget_motion()


## A jump to another place is no crash.
func _forget_motion() -> void:
	_recent_velocities.clear()
	_recent_falls.clear()
	_impact_pause = IMPACT_PAUSE
	_kerb_pause = IMPACT_PAUSE


# --- Damage ---------------------------------------------------------------------------------

func has_fault(fault: StringName) -> bool:
	return faults.has(fault)


func is_damaged() -> bool:
	return condition < FULL_CONDITION or not faults.is_empty()


## Wears the bike down. Parts break when the condition gets low enough.
func damage(amount: float) -> void:
	if amount <= 0.0:
		return
	condition = maxf(condition - amount, 0.0)
	var limits: Dictionary[StringName, float] = {
		MUDGUARD: _bike.mudguard_below, WHEEL: _bike.wheel_below, TYRE: _bike.tyre_below, CHAIN: _bike.chain_below}
	for fault in FAULTS:
		if condition <= limits[fault]:
			add_fault(fault)
	condition_changed.emit()


func add_fault(fault: StringName) -> void:
	if has_fault(fault) or not FAULTS.has(fault):
		return
	faults.append(fault)
	_show_faults()
	fault_added.emit(fault)
	condition_changed.emit()


## As new again.
func repair() -> void:
	set_state(FULL_CONDITION, [])
	condition_changed.emit()


## For a saved game: no messages and no signals.
func set_state(new_condition: float, new_faults: Array[StringName]) -> void:
	condition = clampf(new_condition, 0.0, FULL_CONDITION)
	faults.clear()
	for fault in new_faults:
		if FAULTS.has(fault) and not faults.has(fault):
			faults.append(fault)
	_rough_meters = 0.0
	if is_node_ready():
		_show_faults()


func _show_faults() -> void:
	_loose_chain.visible = has_fault(CHAIN)
	if not has_fault(MUDGUARD):
		_mudguard.rotation = Vector3.ZERO


## A hard stop against something, or a push by a car.
func _check_impact(delta: float) -> void:
	_impact_pause -= delta
	_steps_since_touch = 0 if get_contact_count() > 0 else _steps_since_touch + 1
	var velocity := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	_recent_velocities.append(velocity)
	if _recent_velocities.size() > IMPACT_STEPS:
		_recent_velocities.pop_front()
	if freeze or _impact_pause > 0.0 or _steps_since_touch >= IMPACT_STEPS:
		return
	var change := (velocity - _recent_velocities[0]).length()
	if change > _bike.impact_speed:
		_impact_pause = IMPACT_PAUSE
		var factor := _bike.vehicle_hit_factor if _touches_vehicle() else 1.0
		damage((change - _bike.impact_speed) * _bike.impact_damage * factor)


func _touches_vehicle() -> bool:
	for body in get_colliding_bodies():
		var other := body as CollisionObject3D
		if other != null and other.collision_layer & PhysicsLayers.VEHICLES != 0:
			return true
	return false


## A kerb or a stair at speed: a wheel jumps up, or the bike drops and lands.
func _check_kerbs(delta: float) -> void:
	_kerb_pause -= delta
	var jump := 0.0
	var grounded := 0
	for i in _wheels.size():
		var wheel := _wheels[i]
		var now := wheel.compression if wheel.is_grounded else 0.0
		if wheel.is_grounded and _past_compression[i] > 0.0:
			jump = maxf(jump, now - _past_compression[i])
		_past_compression[i] = now
		grounded += 1 if wheel.is_grounded else 0
	_recent_falls.append(linear_velocity.y)
	if _recent_falls.size() > KERB_STEPS:
		_recent_falls.pop_front()
	var jolt := maxf(jump / _bike.kerb_height, (linear_velocity.y - _lowest_fall()) / _bike.kerb_jolt)
	var speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	if freeze or _kerb_pause > 0.0 or grounded == 0 or speed < _bike.kerb_speed or jolt < 1.0:
		return
	_kerb_pause = KERB_PAUSE
	damage(_bike.kerb_damage * minf(jolt, 3.0) * minf(speed / _bike.kerb_speed, 2.5))


func _lowest_fall() -> float:
	var lowest := 0.0
	for fall in _recent_falls:
		lowest = minf(lowest, fall)
	return lowest


## Long rides over rough ground end in a flat tyre now and then.
func _ride_rough(delta: float) -> void:
	if not has_driver or has_fault(TYRE):
		return
	var meters := absf(get_forward_speed()) * delta
	if not on_rough_ground:
		_rough_meters = maxf(_rough_meters - meters, 0.0)
		return
	_rough_meters += meters
	if _rough_meters > _bike.rough_safe_meters and random.randf() < _bike.flat_chance_per_meter * meters:
		_rough_meters = 0.0
		add_fault(TYRE)
		damage(_bike.flat_damage)


# --- What is seen ---------------------------------------------------------------------------

func _update_visual(delta: float) -> void:
	var speed := get_forward_speed()
	var wanted := atan(speed * angular_velocity.dot(global_basis.y) / GRAVITY)
	var is_standing := has_driver and absf(speed) < foot_down_speed
	_foot_down = move_toward(_foot_down, 1.0 if is_standing else 0.0, delta * 4.0)
	_standing = move_toward(_standing, 1.0 if is_sprinting() else 0.0, delta * 3.0)
	if not has_driver:
		wanted = 0.0
	elif get_grounded_wheel_count() > 0:
		wanted += deg_to_rad(standing_lean_degrees) * _foot_down
		# The bike swings below a rider who stands on the pedals.
		wanted += 0.07 * _standing * sin(_crank_angle)
	wanted = clampf(wanted, -deg_to_rad(max_lean_degrees), deg_to_rad(max_lean_degrees))
	_lean_angle = lerpf(_lean_angle, wanted, 1.0 - exp(-lean_speed * delta))
	_lean.rotation.z = _lean_angle

	_spin = wrapf(_spin - speed / BicycleBuilder.WHEEL_RADIUS * delta, -PI, PI)
	if is_pedalling():
		_crank_angle = wrapf(_crank_angle - maxf(speed, 0.7) / BicycleBuilder.WHEEL_RADIUS / _bike.gear_ratio * delta, -PI, PI)
	elif has_driver and throttle > 0.0 and has_fault(CHAIN):
		# Without a chain the pedals spin freely.
		_crank_angle = wrapf(_crank_angle - 11.0 * delta, -PI, PI)
	_fork.basis = _fork_rest * Basis(Vector3.UP, _wheels[0].steer_angle)
	var bend := Basis(Vector3.BACK, WHEEL_BEND) if has_fault(WHEEL) else Basis.IDENTITY
	_front_wheel.basis = Basis(Vector3.RIGHT, _spin) * bend
	_rear_wheel.rotation.x = _spin
	_crank.rotation.x = _crank_angle
	for i in 2:
		_pedals[i].position = _get_pedal_place(i)
	# A flat tyre: the bike sits lower and bumps on the rim.
	var sag := 0.0
	if has_fault(TYRE):
		sag = -0.03 + 0.012 * absf(sin(_spin))
	_lean.position.y = lerpf(_lean.position.y, sag, 1.0 - exp(-20.0 * delta))
	if has_fault(MUDGUARD):
		var shake := clampf(absf(speed) / 4.0, 0.0, 1.0)
		_mudguard.rotation = Vector3(0.05 + 0.03 * shake * sin(_spin * 5.0), 0.0, 0.07 + 0.03 * shake * sin(_spin * 7.0))
	if _rider != null:
		_pose_rider(delta)


## Where a pedal is, as seen from the leaning bike. 0 is the right pedal, 1 the left.
func _get_pedal_place(index: int) -> Vector3:
	var side := 1.0 if index == 0 else -1.0
	var arm := Vector3(side * BicycleBuilder.PEDAL_OUT, -side * BicycleBuilder.CRANK_LENGTH, 0.0)
	return BicycleBuilder.BRACKET + Basis(Vector3.RIGHT, _crank_angle) * arm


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
	_saddle.position.y = (_rider.scale.y - 1.0) * BicycleBuilder.SADDLE.y * SADDLE_FIT
	_foot_down = 1.0
	_standing = 0.0
	_pose_rider(0.01)
	_ticking.play()


func remove_rider() -> void:
	if _rider != null:
		_rider.queue_free()
		_rider = null
		_rider_bones.clear()
	_saddle.position.y = 0.0
	_is_tired = false
	_ticking.stop()


## Angles for a limb of two bones that hangs down along -Y and has to reach offset: the swing forward of the
## straight limb, the angle of the first bone away from that line, the bend of the joint, and the swing sideways.
static func solve_limb(offset: Vector3, first: float, second: float) -> Array[float]:
	var reach := clampf(offset.length(), absf(first - second) + 0.01, (first + second) * 0.999)
	var swing := atan2(-offset.z, -offset.y)
	var inner := acos(clampf((first * first + reach * reach - second * second) / (2.0 * first * reach), -1.0, 1.0))
	var bend := PI - acos(clampf((first * first + second * second - reach * reach) / (2.0 * first * second), -1.0, 1.0))
	var sideways := asin(clampf(offset.x / maxf(offset.length(), 0.01), -1.0, 1.0))
	return [swing, inner, bend, sideways]


## Sits upright with the hands on the handlebar and the feet on the pedals. Standing still, the rider slides off
## the saddle and puts the left foot on the ground. In a sprint the rider stands on the pedals.
func _pose_rider(delta: float) -> void:
	_rider.update_motion(0.0, 0.0, true, delta)
	var size := _rider.scale.y
	var hips := _rider_bones["Hips"]
	var spine := _rider_bones["Spine"]
	var seat := BicycleBuilder.SADDLE + Vector3(0, _saddle.position.y, 0)
	_rider.position = seat + Vector3(0, SADDLE_TO_HIPS - hips.position.y * size, 0)
	_rider.position += Vector3(-0.03, -0.12, -0.2) * _foot_down * size
	_rider.position += Vector3(0.05 * sin(_crank_angle), 0.09, -0.14) * _standing * size
	hips.rotation = Vector3(-0.1 * _standing, 0, 0)
	var pitch := -0.1 - 0.3 * _standing + 0.04 * _foot_down
	spine.rotation = Vector3(pitch, 0, 0)
	_rider_bones["Head"].rotation = Vector3(-pitch * 0.8, -steer * 0.3, -_lean_angle * 0.5)

	var to_hips := (_rider.transform * hips.transform).affine_inverse()
	var to_spine := (_rider.transform * hips.transform * spine.transform).affine_inverse()
	var upright := Basis(Vector3.BACK, -_lean_angle)
	for index in 2:
		var side := "Right" if index == 0 else "Left"
		var out := 1.0 if index == 0 else -1.0
		# The ankle sits above and behind the ball of the foot, which rests on the pedal.
		var ankle := _get_pedal_place(index) + Vector3(0, 0.011 + ANKLE_HEIGHT * size, 0.06 * size)
		var down := _foot_down if index == 1 else 0.0
		if down > 0.0:
			var ground := upright * (Vector3(-0.3, ANKLE_HEIGHT * size, -0.02))
			ankle = ankle.lerp(ground, smoothstep(0.0, 1.0, down))
		var thigh := _rider_bones["Thigh" + side]
		var shin := _rider_bones["Shin" + side]
		var leg := solve_limb(to_hips * ankle - thigh.position, absf(shin.position.y), absf(_rider_bones["Foot" + side].position.y))
		thigh.rotation = Vector3(leg[0] + leg[1], 0, leg[3])
		shin.rotation = Vector3(-leg[2], 0, 0)
		_rider_bones["Foot" + side].rotation = Vector3(
				-(leg[0] + leg[1] - leg[2]) - hips.rotation.x - 0.12 - 0.2 * down, 0, -leg[3])

		var grip := _fork.transform * Vector3(out * BicycleBuilder.GRIP.x, BicycleBuilder.GRIP.y + 0.02, BicycleBuilder.GRIP.z)
		var upper := _rider_bones["Arm" + side]
		var forearm := _rider_bones["Forearm" + side]
		var arm := solve_limb(to_spine * grip - upper.position, forearm.position.length(), FOREARM_LENGTH)
		upper.rotation = Vector3(arm[0] - arm[1], 0, arm[3])
		forearm.rotation = Vector3(arm[2], 0, 0)


# --- Sound ----------------------------------------------------------------------------------

func _update_sounds(delta: float) -> void:
	var speed := absf(get_forward_speed())
	var blend := 1.0 - exp(-9.0 * delta)
	if _ticking.playing:
		# The freewheel ticks loudest while the legs rest.
		var loudness := -40.0
		if speed > 0.4:
			loudness = -24.0 if is_pedalling() else -15.0
		_ticking.pitch_scale = clampf(0.5 + speed / 6.0, 0.5, 2.2)
		_ticking.volume_db = lerpf(_ticking.volume_db, loudness, blend)
	# The motor hums softly while it helps, higher with more speed, and fades out when the legs rest.
	var hums := is_motor_helping()
	if hums and not _motor.playing:
		_motor.volume_db = MOTOR_SILENT_DB
		_motor.play()
	if _motor.playing:
		_motor.pitch_scale = clampf(0.6 + speed / 9.0, 0.6, 1.9)
		_motor.volume_db = lerpf(_motor.volume_db, MOTOR_DB if hums else MOTOR_SILENT_DB, blend)
		if not hums and _motor.volume_db < MOTOR_SILENT_DB + 3.0:
			_motor.stop()
	var rattles := has_fault(MUDGUARD) and speed > 0.8
	if rattles != _rattle.playing:
		if rattles:
			_rattle.play()
		else:
			_rattle.stop()
	if rattles:
		_rattle.pitch_scale = clampf(0.7 + speed / 9.0, 0.7, 1.6)
		_rattle.volume_db = lerpf(-22.0, -9.0, clampf(speed / 7.0, 0.0, 1.0))


## For the spray bays, see VehiclePaint.
func set_paint_color(color: Color) -> void:
	paint = color


func get_paint_color() -> Color:
	return paint
