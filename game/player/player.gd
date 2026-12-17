class_name Player
extends CharacterBody3D
## Third-person player. Walks, sprints, jumps and drives vehicles.

## Exit spots in vehicle space, as multiples of the vehicle half size plus a margin.
const EXIT_DIRECTIONS: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]
const EXIT_MARGIN: float = 0.55
const EXIT_DROP_CHECK: float = 2.0
const BOONE_SCENE: PackedScene = preload("res://characters/boone.tscn")
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
## The shape, reach and camera in the scenes fit this height in meters.
const BOONE_HEIGHT: float = 1.85
const MIN_HEIGHT: float = 1.3
const MAX_HEIGHT: float = 2.0

@export var data: PlayerData
@export var camera: FollowCamera

var vehicle: RaycastVehicle = null
var stamina: Stamina

var _time_since_floor: float = 0.0
var _time_since_jump_press: float = INF
var _current_interactable: Interactable = null
var _current_prompt: String = ""
var _hero: StringName = Cast.BOONE
var _look: Dictionary = {}

@onready var _visual: Node3D = %Visual
## Boone himself, or the PersonVisual of another hero.
@onready var _body: Boone = %Boone
@onready var _shape: CollisionShape3D = %Shape
@onready var _reach: Area3D = %Reach
@onready var _base_capsule: CapsuleShape3D = _shape.shape
@onready var _base_camera_height: float = camera.foot_height if camera != null else 0.0


func _ready() -> void:
	stamina = Stamina.new(data)
	if _hero != Cast.BOONE:
		_change_body()


## Gives the player the body of a hero. look comes from the people data and is not used for Boone.
func set_hero(id: StringName, look: Dictionary) -> void:
	_hero = id
	_look = look
	if is_node_ready():
		_change_body()


func _change_body() -> void:
	_visual.remove_child(_body)
	_body.queue_free()
	var height := BOONE_HEIGHT
	if _hero == Cast.BOONE:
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if is_driving():
			exit_vehicle()
		elif _current_interactable != null:
			_current_interactable.interact(self)
	elif event.is_action_pressed("vehicle_reset") and is_driving():
		vehicle.reset_upright()
	elif event.is_action_pressed("jump") and not is_driving():
		_time_since_jump_press = 0.0


func _physics_process(delta: float) -> void:
	if is_driving():
		_drive()
		_update_stamina(delta, false)
	else:
		_move(delta)
	_update_interactable()


func _drive() -> void:
	global_position = vehicle.global_position
	vehicle.throttle = Input.get_action_strength("vehicle_accelerate")
	vehicle.brake = Input.get_action_strength("vehicle_brake")
	vehicle.steer = Input.get_axis("vehicle_left", "vehicle_right")
	vehicle.handbrake = Input.is_action_pressed("vehicle_handbrake")


func _move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera_yaw := camera.yaw if camera != null else 0.0
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, camera_yaw)

	var wants_sprint := Input.is_action_pressed("sprint") and not direction.is_zero_approx()
	var sprinting := _update_stamina(delta, wants_sprint)
	var speed := data.sprint_speed if sprinting else data.walk_speed

	var acceleration := data.air_acceleration
	if is_on_floor():
		acceleration = data.ground_deceleration if direction.is_zero_approx() else data.ground_acceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	_update_jump(delta)
	move_and_slide()
	_body.update_motion(Vector2(velocity.x, velocity.z).length(), velocity.y, is_on_floor(), delta)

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
	return sprinting


func _update_interactable() -> void:
	var nearest: Interactable = null
	if not is_driving():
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
	if is_driving() or target.has_driver:
		return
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
	return true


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
