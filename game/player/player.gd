class_name Player
extends CharacterBody3D
## Third-person player. Walks, sprints, jumps, punches and drives vehicles.

## The health is gone. PassOut brings the player home and calls wake_up().
signal passed_out

## Exit spots in vehicle space, as multiples of the vehicle half size plus a margin.
const EXIT_DIRECTIONS: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]
const EXIT_MARGIN: float = 0.55
const EXIT_DROP_CHECK: float = 2.0
## The plain body of the scenes (the farmer model), for a player who has no hero with a look yet.
const BOONE_SCENE: PackedScene = preload("res://characters/boone.tscn")
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
## The shape, reach and camera in the scenes fit this height in meters.
const BOONE_HEIGHT: float = 1.85
const MIN_HEIGHT: float = 1.3
const MAX_HEIGHT: float = 2.0
## Keys in GameState.extra, as ratios.
const HEALTH_KEY: String = "health"
const STAMINA_KEY: String = "stamina"
const FALL_OVER_SECONDS: float = 0.6
const GET_UP_SECONDS: float = 1.1
## Keeps the back above the ground.
const LYING_HEIGHT: float = 0.13
## The player wakes up anyway when nobody else takes care of it.
const MAX_DOWN_SECONDS: float = 20.0

@export var data: PlayerData
@export var camera: FollowCamera

var vehicle: RaycastVehicle = null
var stamina: Stamina
var health: Health
## Lies on the ground without health.
var is_down: bool = false
## Optional, returns false while something else uses the attack button or a dialogue is open.
var can_punch: Callable = Callable()
## Set by other systems. An angle in radians that is added to the direction of walking.
var steer_offset: float = 0.0
## Shares of the normal speed on foot, and of the sprint alone.
var speed_factor: float = 1.0
var sprint_factor: float = 1.0
## Added to the steering wheel while driving, -1.0 to 1.0.
var drive_steer_offset: float = 0.0

var _time_since_floor: float = 0.0
var _time_since_jump_press: float = INF
var _current_interactable: Interactable = null
var _current_prompt: String = ""
## Empty until set_hero(): the player then keeps the plain body of the scene.
var _hero: StringName = &""
var _look: Dictionary = {}
var _is_restored: bool = false
var _shown_health: float = -1.0
var _safe_seconds: float = 0.0
var _down_seconds: float = 0.0
## 1 when the body lies flat on the ground.
var _lying: float = 0.0

@onready var _visual: Node3D = %Visual
## The PersonVisual of the hero, or the plain body of the scene.
@onready var _body: Boone = %Boone
@onready var _shape: CollisionShape3D = %Shape
@onready var _reach: Area3D = %Reach
@onready var _punch: Punch = %Punch
@onready var _base_capsule: CapsuleShape3D = _shape.shape
@onready var _base_camera_height: float = camera.foot_height if camera != null else 0.0


func _ready() -> void:
	stamina = Stamina.new(data)
	health = Health.new(data)
	_punch.data = data
	EventBus.player_hurt.connect(_on_hurt)
	EventBus.effort_spent.connect(_on_effort_spent)
	if not _hero.is_empty():
		_change_body()


## Gives the player the body of a hero. look comes from the people data; without one the body stays plain.
func set_hero(id: StringName, look: Dictionary) -> void:
	_hero = id
	_look = look
	if is_node_ready():
		_change_body()


func _change_body() -> void:
	_visual.remove_child(_body)
	_body.queue_free()
	var height := BOONE_HEIGHT
	if _look.is_empty():
		_body = BOONE_SCENE.instantiate()
	else:
		var person: PersonVisual = PERSON_SCENE.instantiate()
		person.setup(_look)
		height = clampf(PersonVisual.get_height(_look, "adult"), MIN_HEIGHT, MAX_HEIGHT)
		_body = person
	_visual.add_child(_body)
	_body.update_motion(0.0, 0.0, true, 0.01)
	_fit_to(height / BOONE_HEIGHT)
	reset_physics_interpolation()


## The feet stay at the origin, so nobody sinks into the floor.
func _fit_to(size: float) -> void:
	var capsule: CapsuleShape3D = _base_capsule.duplicate()
	capsule.height = _base_capsule.height * size
	_shape.shape = capsule
	_shape.position.y = capsule.height * 0.5
	_reach.position.y = capsule.height * 0.5
	if camera != null:
		camera.foot_height = _base_camera_height * size


func is_driving() -> bool:
	return vehicle != null


## False while lying on the ground or getting up.
func can_act() -> bool:
	return not is_down and _lying <= 0.0


## Share of the normal speed at which hard work goes.
func get_work_pace() -> float:
	return data.tired_work_factor if stamina.is_exhausted else 1.0


func _unhandled_input(event: InputEvent) -> void:
	if not can_act():
		return
	if event.is_action_pressed("interact"):
		if is_driving():
			exit_vehicle()
		elif _current_interactable != null:
			_current_interactable.interact(self)
	elif event.is_action_pressed("vehicle_reset") and is_driving():
		vehicle.reset_upright()
	elif event.is_action_pressed("jump") and not is_driving():
		_time_since_jump_press = 0.0
	elif event.is_action_pressed("attack") and not is_driving():
		# A click without a captured mouse is for a menu, or captures the mouse again.
		var is_button := event is InputEventMouseButton or event is InputEventJoypadButton
		if not is_button or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_try_punch()


func _physics_process(delta: float) -> void:
	if not _is_restored:
		_restore_vitals()
	_update_down(delta)
	if is_driving():
		_drive()
		_update_stamina(delta, false)
	else:
		_move(delta)
	if not is_down:
		health.update(delta)
	_share_health()
	_update_interactable()


func _drive() -> void:
	global_position = vehicle.global_position
	if is_down:
		vehicle.throttle = 0.0
		vehicle.brake = 0.0
		vehicle.steer = 0.0
		vehicle.handbrake = true
		return
	vehicle.throttle = Input.get_action_strength("vehicle_accelerate")
	vehicle.brake = Input.get_action_strength("vehicle_brake")
	vehicle.steer = clampf(Input.get_axis("vehicle_left", "vehicle_right") + drive_steer_offset, -1.0, 1.0)
	vehicle.handbrake = Input.is_action_pressed("vehicle_handbrake")


func _move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can_act() else Vector2.ZERO
	var camera_yaw := camera.yaw if camera != null else 0.0
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, camera_yaw + steer_offset)

	var wants_sprint := Input.is_action_pressed("sprint") and not direction.is_zero_approx()
	var sprinting := _update_stamina(delta, wants_sprint)
	var speed := (data.sprint_speed * sprint_factor if sprinting else data.walk_speed) * speed_factor
	if stamina.is_exhausted and not sprinting:
		speed *= data.tired_walk_factor

	var acceleration := data.air_acceleration
	if is_on_floor():
		acceleration = data.ground_deceleration if direction.is_zero_approx() else data.ground_acceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	_update_jump(delta)
	var was_falling := not is_on_floor()
	var fall_speed := -velocity.y
	move_and_slide()
	if was_falling and is_on_floor():
		_land(fall_speed)
	_body.is_tired = stamina.is_exhausted
	_body.lying = _lying
	_body.update_motion(Vector2(velocity.x, velocity.z).length(), velocity.y, is_on_floor(), delta)

	if _punch.is_busy():
		direction = _punch.get_facing()
	if not direction.is_zero_approx():
		var target_yaw := atan2(-direction.x, -direction.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 1.0 - exp(-data.turn_speed * delta))


func _update_jump(delta: float) -> void:
	_time_since_jump_press += delta
	if is_on_floor():
		_time_since_floor = 0.0
	else:
		_time_since_floor += delta
		velocity.y -= (data.rise_gravity if velocity.y > 0.0 else data.fall_gravity) * delta
	if _time_since_jump_press <= data.jump_buffer_time and _time_since_floor <= data.coyote_time:
		velocity.y = sqrt(2.0 * data.rise_gravity * data.jump_height)
		_time_since_jump_press = INF
		_time_since_floor = INF


func _update_stamina(delta: float, wants_sprint: bool) -> bool:
	var sprinting := stamina.update(delta, wants_sprint)
	EventBus.stamina_changed.emit(stamina.get_ratio())
	GameState.extra[STAMINA_KEY] = stamina.get_ratio()
	return sprinting


func _on_effort_spent(amount: float) -> void:
	stamina.spend(amount)


# --- Health ---------------------------------------------------------------------------------

## The saved game is loaded after the player enters the tree, so this happens in the first step.
func _restore_vitals() -> void:
	_is_restored = true
	health.current = health.capacity * _get_saved_ratio(HEALTH_KEY)
	stamina.current = stamina.capacity * _get_saved_ratio(STAMINA_KEY)


## Old saves, and a game that was left without health, start full.
static func _get_saved_ratio(key: String) -> float:
	var value: Variant = GameState.extra.get(key)
	if not (value is float or value is int):
		return 1.0
	var ratio := float(value)
	return minf(ratio, 1.0) if ratio > 0.0 else 1.0


func _share_health() -> void:
	if health.current == _shown_health:
		return
	_shown_health = health.current
	GameState.extra[HEALTH_KEY] = health.get_ratio()
	EventBus.health_changed.emit(health.get_ratio())


func _on_hurt(amount: float, _cause: StringName) -> void:
	# Nothing happens during loading, in a menu or just after waking up.
	if is_down or amount <= 0.0 or _safe_seconds > 0.0 or not can_process():
		return
	health.hurt(amount)
	_share_health()
	if health.is_empty():
		_pass_out()


## Hurts after a fall, by the height that belongs to the speed.
func _land(fall_speed: float) -> void:
	var height := fall_speed * fall_speed / (2.0 * data.fall_gravity) if fall_speed > 0.0 else 0.0
	if height > data.safe_fall_height:
		EventBus.player_hurt.emit((height - data.safe_fall_height) * data.fall_damage_per_meter, &"fall")


## Food gives health and stamina back.
func feed() -> void:
	health.heal(data.food_health)
	stamina.refill()


func _pass_out() -> void:
	is_down = true
	_down_seconds = 0.0
	_time_since_jump_press = INF
	_punch.stop()
	passed_out.emit()


## Full of energy again, at the place where the player is now.
func wake_up() -> void:
	is_down = false
	_lying = 0.0 if is_driving() else 1.0
	_safe_seconds = data.safe_seconds
	health.heal(health.capacity)
	stamina.refill()
	_share_health()


func _update_down(delta: float) -> void:
	_safe_seconds = maxf(_safe_seconds - delta, 0.0)
	if is_down:
		_down_seconds += delta
		if _down_seconds > MAX_DOWN_SECONDS:
			wake_up()
	if is_down and not is_driving():
		_lying = minf(_lying + delta / FALL_OVER_SECONDS, 1.0)
	else:
		_lying = maxf(_lying - delta / GET_UP_SECONDS, 0.0)
	var flat := smoothstep(0.0, 1.0, _lying)
	_body.rotation.x = flat * PI * 0.5
	_body.position.y = flat * LYING_HEIGHT


# --- Punching -------------------------------------------------------------------------------

func _try_punch() -> void:
	if _punch.is_busy() or (can_punch.is_valid() and not can_punch.call()) or _punch.is_child_near():
		return
	var facing := -_visual.global_basis.z
	var ways: Array[Vector3] = [facing]
	if camera != null:
		ways.append(Vector3.FORWARD.rotated(Vector3.UP, camera.yaw))
	var target := _punch.find_target(ways)
	if target != null:
		var offset := target.global_position - global_position
		offset.y = 0.0
		if offset.length() > 0.05:
			facing = offset.normalized()
	_punch.start(_body, facing, data.tired_punch_strength if stamina.is_exhausted else data.punch_strength)
	EventBus.effort_spent.emit(data.punch_effort)


# --- Interaction and vehicles ---------------------------------------------------------------


func _update_interactable() -> void:
	var nearest: Interactable = null
	if not is_driving() and can_act():
		var nearest_distance := INF
		for area in _reach.get_overlapping_areas():
			var candidate := area as Interactable
			if candidate == null or not candidate.enabled:
				continue
			var distance := global_position.distance_squared_to(candidate.global_position)
			if distance < nearest_distance:
				nearest = candidate
				nearest_distance = distance
	var prompt := nearest.prompt_key if nearest != null else ""
	if nearest != _current_interactable or prompt != _current_prompt:
		_current_interactable = nearest
		_current_prompt = prompt
		EventBus.interaction_prompt_changed.emit(prompt)


func enter_vehicle(target: RaycastVehicle) -> void:
	if is_driving() or target.has_driver or not can_act():
		return
	_punch.stop()
	vehicle = target
	vehicle.has_driver = true
	velocity = Vector3.ZERO
	_visual.hide()
	_shape.disabled = true
	if camera != null:
		camera.follow_vehicle(vehicle)
	EventBus.player_entered_vehicle.emit(vehicle)


func teleport(at: Vector3, yaw: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_visual.rotation.y = yaw
	reset_physics_interpolation()


## Leaves the vehicle at a free spot. Returns false when everything is blocked.
func exit_vehicle() -> bool:
	var spot := _find_exit_spot()
	if not spot.is_finite():
		return false
	_step_out(spot)
	return true


## Always works, also with every side blocked. For when the player goes somewhere else right after it.
func leave_vehicle() -> void:
	if is_driving() and not exit_vehicle():
		_step_out(vehicle.global_position + Vector3.UP * (vehicle.data.body_size.y + 0.3))


func _step_out(spot: Vector3) -> void:
	var left := vehicle
	vehicle = null
	left.release_controls()
	global_position = spot
	velocity = Vector3(left.linear_velocity.x, 0.0, left.linear_velocity.z)
	_visual.rotation.y = left.global_rotation.y
	_visual.show()
	_shape.disabled = false
	reset_physics_interpolation()
	if camera != null:
		camera.follow_player(self)
	EventBus.player_exited_vehicle.emit(left)


func _find_exit_spot() -> Vector3:
	var yaw := Basis(Vector3.UP, vehicle.global_rotation.y)
	var center := vehicle.global_position
	var half := vehicle.data.body_size * 0.5
	for direction in EXIT_DIRECTIONS:
		var offset := direction * (half + Vector3.ONE * EXIT_MARGIN)
		var spot := _snap_to_ground(center + yaw * offset)
		if spot.is_finite() and _is_free(spot):
			return spot
	var roof := center + Vector3.UP * (vehicle.data.body_size.y + 0.3)
	return roof if _is_free(roof) else Vector3.INF


func _snap_to_ground(spot: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP, spot + Vector3.DOWN * EXIT_DROP_CHECK, PhysicsLayers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.INF
	var ground: Vector3 = hit["position"]
	return ground + Vector3.UP * 0.05


func _is_free(spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape.shape
	query.transform = Transform3D(Basis.IDENTITY, spot + _shape.position)
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.VEHICLES | PhysicsLayers.PROPS
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
