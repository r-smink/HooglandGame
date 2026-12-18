class_name AirGun
extends Node3D
## The air rifle of the player, for rats and tin cans only. Hold "aim", press "attack", and "switch_weapon" puts it
## away. Shots near people, vehicles or farm animals are blocked. Also shows the targets of the missions.
## The player owns it after the rats mission, before that it is only lent by a mission. Every shot takes a pellet.
## Hits give shooting experience: a higher level sways less and reloads faster. From the level in skills.json
## the crate of the seller also has a scope, used with the mouse wheel or the "scope" action while aiming.

const ITEM: StringName = &"air_rifle"
const PELLETS: StringName = &"pellets"
const SCOPE: StringName = &"scope"
## Set when the scope was bought, it is sold once. The scope itself is an item and may lie in a safe.
const SCOPE_FLAG: StringName = &"scope_bought"
const SCOPE_ACTION: StringName = &"scope"
## Finishing this mission makes the rifle the player's own.
const UNLOCK_MISSION: StringName = &"rats_01"
## The crate at the home of this person sells the pellets.
const SELLER: StringName = &"roy"
const EVENT: StringName = &"rat_shot"
const GROUP: StringName = &"air_gun"
## Interiors are above this height. The rifle stays away there.
const INDOOR_HEIGHT: float = 100.0
const EYE_HEIGHT: float = 1.5
const BLOCKING: int = PhysicsLayers.CHARACTERS | PhysicsLayers.VEHICLES
const SOLID: int = BLOCKING | PhysicsLayers.WORLD | PhysicsLayers.PROPS
const AIM_POSE_SPEED: float = 14.0
const TURN_SPEED: float = 22.0
const TRACER_SECONDS: float = 0.07
const EMPTY_COLOR := Color(1.0, 0.4, 0.3)

enum ScopeOffer { LOCKED, FOR_SALE, SOLD }


## Result of looking along the line of fire.
class Shot:
	var point: Vector3 = Vector3.ZERO
	var is_blocked: bool = false
	var has_hit: bool = false
	var target: AirgunTarget = null
	var collider: Object = null


@export var player: Player
## Knows what a mission step needs and when somebody talks. Without it there are no targets.
@export var missions: Missions
## Lets the rifle be aimed inside shops. Without it the rifle stays away in every interior.
@export var homes: HomeManager
@export var settings: AirGunData

## Without a captured mouse a menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"

var _is_selected: bool = false
var _is_aiming: bool = false
var _wants_shot: bool = false
var _reload: float = 0.0
var _pose: float = 0.0
var _camera_length: float = 0.0
var _camera_fov: float = 0.0
var _normal_data: PlayerData = null
var _slow_data: PlayerData = null
var _had_targets: bool = false
var _has_explained: bool = false
var _has_warned: bool = false
var _has_hinted: bool = false
var _has_missed_rifle: bool = false
var _aimed_at: Object = null
var _aim_point: Vector3 = Vector3.INF
var _wants_scope: bool = false
var _has_shown_scope: bool = false
var _sway_time: float = 0.0
## How far the line of fire is off the middle of the view, to the right and up, in radians.
var _sway: Vector2 = Vector2.ZERO
var _is_practice: bool = false
var _practice: Dictionary = {}

@onready var _rifle: MeshInstance3D = %Rifle
@onready var _targets: AirgunTargets = %Targets
@onready var _tracer: MeshInstance3D = %Tracer
@onready var _crosshair: AirgunCrosshair = %Crosshair
@onready var _pop: AudioStreamPlayer = %Pop
@onready var _clink: AudioStreamPlayer = %Clink
@onready var _poof: AudioStreamPlayer = %Poof
@onready var _click: AudioStreamPlayer = %Click
@onready var _pellets: Label = %Pellets
@onready var _pellets_aim: Label = %PelletsAim
@onready var _crate: CrateMenu = %CrateMenu


func _ready() -> void:
	add_to_group(GROUP)
	# After the player and the camera have moved.
	process_priority = 10
	process_physics_priority = 10
	_targets.settings = settings
	_targets.player = player
	_crate.gun = self
	_add_scope_action()
	_rifle.hide()
	_tracer.hide()
	_crosshair.hide()
	_pellets.hide()
	_pellets_aim.hide()
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.game_event.connect(_on_game_event)


func _exit_tree() -> void:
	_stop_aiming()


## True when the player has the rifle in the hands. The fists must not punch then.
func is_active() -> bool:
	return (_is_selected and has_rifle() and is_instance_valid(player) and player.can_process()
			and not player.is_driving() and _is_allowed_here())


func is_aiming() -> bool:
	return _is_aiming


## True when the player carries a rifle that may be used: the own one, or one that a running mission lends.
func has_rifle() -> bool:
	if GameState.count_item(ITEM) <= 0.0:
		return false
	return GameState.is_finished(UNLOCK_MISSION) or (missions != null and missions.run != null)


func get_pellets() -> int:
	return floori(GameState.count_item(PELLETS) + 0.0001)


## What the rifle points at while aiming, for example a cashier. Null when not aiming or pointing at nothing.
func get_aimed_collider() -> Object:
	return _aimed_at if _is_aiming and is_instance_valid(_aimed_at) else null


## Where the line of sight ends while aiming, infinite when not aiming.
func get_aim_point() -> Vector3:
	return _aim_point if _is_aiming else Vector3.INF


func get_level() -> int:
	return Skills.get_level(Skills.SHOOTING)


## True when the player carries the scope. One that lies in a safe does nothing.
func has_scope() -> bool:
	return GameState.count_item(SCOPE) > 0.0


## True while the player looks through the scope.
func is_scoped() -> bool:
	return _is_aiming and _wants_scope and has_scope()


func get_crate() -> CrateMenu:
	return _crate


func select(is_on: bool) -> void:
	_is_selected = is_on and has_rifle()


## A tin from the crate at the home of the seller. Somebody who lives there pays less.
func buy_pellets() -> bool:
	if not GameState.is_finished(UNLOCK_MISSION):
		EventBus.message_requested.emit(tr("PELLETS_NOT_YET"))
		return false
	var price := get_tin_price()
	if not GameState.pay(price, tr("ITEM_PELLETS")):
		EventBus.message_requested.emit(tr("PELLETS_TOO_EXPENSIVE") % DutchFormat.euros(price))
		return false
	GameState.add_item(PELLETS, settings.tin_size)
	EventBus.game_event.emit(&"bought", {"item": PELLETS, "count": settings.tin_size, "euros": price})
	EventBus.message_requested.emit(tr("PELLETS_BOUGHT") % [settings.tin_size, DutchFormat.euros(price), get_pellets()])
	return true


## Somebody who lives at the crate pays less.
func get_tin_price() -> float:
	return settings.tin_price_at_home if Cast.get_hero() == SELLER else settings.tin_price


func get_scope_price() -> float:
	return settings.scope_price_at_home if Cast.get_hero() == SELLER else settings.scope_price


func get_scope_offer() -> ScopeOffer:
	if GameState.has_flag(SCOPE_FLAG):
		return ScopeOffer.SOLD
	return ScopeOffer.FOR_SALE if Skills.is_unlocked(Skills.SHOOTING, SCOPE) else ScopeOffer.LOCKED


## The scope from the crate, sold once and only to a good shot.
func buy_scope() -> bool:
	var price := get_scope_price()
	var offer := get_scope_offer()
	if offer == ScopeOffer.LOCKED:
		EventBus.message_requested.emit(tr("SCOPE_LOCKED") % Skills.get_unlock_level(Skills.SHOOTING, SCOPE))
	elif offer == ScopeOffer.SOLD:
		EventBus.message_requested.emit(tr("SCOPE_SOLD"))
	elif not GameState.pay(price, tr("ITEM_SCOPE")):
		EventBus.message_requested.emit(tr("SCOPE_TOO_EXPENSIVE") % DutchFormat.euros(price))
	else:
		GameState.set_flag(SCOPE_FLAG)
		GameState.add_item(SCOPE)
		EventBus.game_event.emit(&"bought", {"item": SCOPE, "count": 1, "euros": price})
		EventBus.message_requested.emit(tr("SCOPE_BOUGHT") % DutchFormat.euros(price))
		return true
	return false


## The menu of the crate at the home of the seller. Returns false while the crate is still closed.
func open_crate() -> bool:
	if not GameState.is_finished(UNLOCK_MISSION):
		EventBus.message_requested.emit(tr("PELLETS_NOT_YET"))
		return false
	_crate.open()
	return true


func _is_allowed_here() -> bool:
	return player.global_position.y < INDOOR_HEIGHT or (homes != null and homes.is_in_shop())


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	if event == &"pellets_requested":
		open_crate()


func _on_inventory_changed(item: StringName, count: float) -> void:
	if item != ITEM:
		return
	select(count > 0.0)
	if _is_selected and not _has_explained:
		_has_explained = true
		EventBus.message_requested.emit(tr("AIRGUN_HELP"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_weapon"):
		select(not _is_selected)
	elif event.is_action_pressed("attack") and is_active() and _may_use():
		if _is_aiming:
			_wants_shot = true
		elif not _has_hinted:
			_has_hinted = true
			EventBus.message_requested.emit(tr("AIRGUN_AIM_FIRST"))
	elif _is_aiming and has_scope():
		var button := event as InputEventMouseButton
		if event.is_action_pressed(SCOPE_ACTION):
			_wants_scope = not _wants_scope
		elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wants_scope = true
		elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wants_scope = false


## Until core/input_settings.gd knows the action.
func _add_scope_action() -> void:
	if InputMap.has_action(SCOPE_ACTION):
		return
	InputMap.add_action(SCOPE_ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Z
	InputMap.action_add_event(SCOPE_ACTION, key)
	var pad := InputEventJoypadButton.new()
	pad.device = -1
	pad.button_index = JOY_BUTTON_DPAD_UP
	InputMap.action_add_event(SCOPE_ACTION, pad)


func _may_use() -> bool:
	if needs_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return missions == null or not missions.is_talking()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_update_targets(delta)
	_reload = maxf(_reload - delta, 0.0)
	var active := is_active()
	var wants_aim := active and _may_use() and Input.is_action_pressed("aim")
	if wants_aim and not _is_aiming:
		_start_aiming()
	elif not wants_aim and _is_aiming:
		_stop_aiming()
	_pellets.visible = active and not _is_aiming
	_pellets_aim.visible = _is_aiming
	if active:
		_pellets.text = tr("AIRGUN_PELLETS") % get_pellets()
		_pellets_aim.text = str(get_pellets())
		_pellets_aim.modulate = EMPTY_COLOR if get_pellets() == 0 else Color.WHITE
	if not active:
		_pose = 0.0
		_rifle.hide()
		return
	var visual := player.get_node("%Visual") as Node3D
	var shot: Shot = null
	if _is_aiming:
		if player.camera != null:
			visual.rotation.y = lerp_angle(visual.rotation.y, player.camera.yaw, 1.0 - exp(-TURN_SPEED * delta))
		_update_sway(delta)
		shot = _look_along()
		_aimed_at = shot.collider
		_aim_point = shot.point
	_pose = lerpf(_pose, 1.0 if _is_aiming else 0.0, 1.0 - exp(-AIM_POSE_SPEED * delta))
	var ahead := player.global_position + Vector3.UP * EYE_HEIGHT - visual.global_basis.z * 10.0
	_rifle.global_transform = AirGunPose.apply(visual, shot.point if shot != null else ahead, _pose)
	if not _rifle.visible:
		_rifle.show()
		_rifle.reset_physics_interpolation()
	if shot == null:
		return
	_crosshair.show_state(shot.is_blocked, shot.target != null, 1.0 - _reload / settings.get_reload_seconds(get_level()))
	_crosshair.show_view(_get_sway_on_screen(), is_scoped())
	if _wants_shot:
		_wants_shot = false
		_fire(shot)


## The hands are never quite still. A better shot and a scope make the drift smaller.
func _update_sway(delta: float) -> void:
	_sway_time += delta * settings.sway_speed * TAU
	var reach := deg_to_rad(settings.get_sway_degrees(get_level(), is_scoped()))
	_sway = Vector2(sin(_sway_time), 0.6 * sin(_sway_time * 1.7 + 1.3)) * reach if player.camera != null else Vector2.ZERO


## The same drift in pixels from the middle of the screen.
func _get_sway_on_screen() -> Vector2:
	if player.camera == null:
		return Vector2.ZERO
	var half := tan(deg_to_rad(_get_lens().fov) * 0.5)
	return Vector2(tan(_sway.x), -tan(_sway.y)) / half * _crosshair.size.y * 0.5


func _update_targets(delta: float) -> void:
	var wanted := missions.get_spawn() if missions != null else {}
	_is_practice = wanted.is_empty() and GameState.is_finished(UNLOCK_MISSION)
	if _is_practice:
		wanted = _get_practice()
	_targets.update(wanted, delta)
	var has_targets := not _targets.get_targets().is_empty() and not _is_practice
	if has_targets and not _had_targets:
		select(true)
	if has_targets:
		_help_with_targets()
	else:
		_has_missed_rifle = false
	_had_targets = has_targets


## The cans of the first lesson stay where they were, to practise on. Pellets are not handed out there.
func _get_practice() -> Dictionary:
	if _practice.is_empty() and missions != null and missions.book != null:
		for step: Dictionary in (missions.book.by_id.get(UNLOCK_MISSION, {}) as Dictionary).get("steps", []):
			if (step.get("spawn", {}) as Dictionary).get("kind", "") == "can":
				_practice = step["spawn"]
				break
	return _practice


## A step with targets can always be finished: the pellets never run out there, and a rifle that was left in a
## safe is pointed out.
func _help_with_targets() -> void:
	if not has_rifle():
		if not _has_missed_rifle:
			_has_missed_rifle = true
			EventBus.message_requested.emit(tr("AIRGUN_NOT_WITH_YOU"))
	elif get_pellets() == 0:
		GameState.add_item(PELLETS, settings.spare_pellets)
		EventBus.message_requested.emit(tr("AIRGUN_SPARE_PELLETS") % settings.spare_pellets)


# --- Aiming ---------------------------------------------------------------------------------

func _start_aiming() -> void:
	_is_aiming = true
	_wants_shot = false
	_normal_data = player.data
	_slow_data = player.data.duplicate()
	_slow_data.walk_speed = settings.aim_walk_speed
	_slow_data.sprint_speed = settings.aim_walk_speed
	player.data = _slow_data
	_crosshair.show()
	if has_scope() and not _has_shown_scope:
		_has_shown_scope = true
		EventBus.message_requested.emit(tr("SCOPE_HELP"))
	if player.camera != null:
		_camera_length = player.camera.spring_length
		_camera_fov = _get_lens().fov


func _stop_aiming() -> void:
	if not _is_aiming:
		return
	_is_aiming = false
	_wants_shot = false
	_crosshair.hide()
	if is_instance_valid(player) and player.data == _slow_data:
		player.data = _normal_data


func _get_lens() -> Camera3D:
	return player.camera.get_node("%Camera") as Camera3D


## Runs after the camera has set its own distance, and takes over while aiming. The camera finds its way back itself.
func _process(delta: float) -> void:
	if not is_instance_valid(player) or player.camera == null:
		return
	var lens := _get_lens()
	var blend := 1.0 - exp(-settings.camera_speed * delta)
	var shoulder := 0.0
	if _is_aiming:
		var scoped := is_scoped()
		_camera_length = lerpf(_camera_length, settings.scope_camera_distance if scoped else settings.camera_distance, blend)
		_camera_fov = lerpf(_camera_fov, settings.scope_fov if scoped else settings.camera_fov, blend)
		player.camera.spring_length = _camera_length
		lens.fov = _camera_fov
		shoulder = _get_free_shoulder(lens)
	lens.h_offset = lerpf(lens.h_offset, shoulder, blend) if absf(lens.h_offset - shoulder) > 0.001 else shoulder


## Keeps the camera out of a wall beside the player.
func _get_free_shoulder(lens: Camera3D) -> float:
	var from := lens.global_position
	var reach := settings.camera_shoulder + 0.25
	var query := PhysicsRayQueryParameters3D.create(from, from + lens.global_basis.x * reach, SOLID, [player.get_rid()])
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	if found.is_empty():
		return settings.camera_shoulder
	return maxf(from.distance_to(found["position"] as Vector3) - 0.25, 0.0)


# --- Shooting -------------------------------------------------------------------------------

## Finds what the crosshair points at, and then checks the way from the shoulder to that point.
func _look_along() -> Shot:
	var shot := Shot.new()
	var eye := player.global_position + Vector3.UP * EYE_HEIGHT
	var from := eye
	var direction := -(player.get_node("%Visual") as Node3D).global_basis.z
	if player.camera != null:
		var view := _get_lens().get_camera_transform()
		direction = (-view.basis.z + view.basis.x * tan(_sway.x) + view.basis.y * tan(_sway.y)).normalized()
		# Whatever is behind the player does not count.
		from = view.origin + direction * maxf((eye - view.origin).dot(direction), 0.0)
	var length := _check_line(shot, from, from + direction * settings.shot_range)
	var seen := shot.collider
	shot.target = _targets.find_target(from, direction, length)
	var aim := shot.target.get_center() if shot.target != null else shot.point
	var has_hit := shot.has_hit
	var way := aim - eye
	if way.length() > 0.5:
		# The last bit is left out, the line would touch the surface there.
		if _check_line(shot, eye, aim - way.normalized() * 0.1) < way.length() - 0.3:
			shot.target = null
		else:
			shot.point = aim
			shot.has_hit = has_hit
	if shot.is_blocked:
		shot.target = null
	shot.collider = seen
	return shot


## Returns how far a pellet gets, and blocks the shot when somebody is on or beside the line.
func _check_line(shot: Shot, from: Vector3, to: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID, [player.get_rid()])
	var found := space.intersect_ray(query)
	shot.has_hit = not found.is_empty()
	shot.point = found["position"] if shot.has_hit else to
	shot.collider = found["collider"] if shot.has_hit else null
	if shot.has_hit and _is_protected(found["collider"] as Node):
		shot.is_blocked = true
	var ball := SphereShape3D.new()
	ball.radius = settings.safety_radius
	var wide := PhysicsShapeQueryParameters3D.new()
	wide.shape = ball
	wide.transform.origin = from
	wide.motion = shot.point - from
	wide.collision_mask = BLOCKING
	wide.exclude = [player.get_rid()]
	if space.cast_motion(wide)[0] < 1.0:
		shot.is_blocked = true
	return from.distance_to(shot.point)


func _is_protected(collider: Node) -> bool:
	var body := collider as CollisionObject3D
	return body == null or body.collision_layer & BLOCKING != 0 or body.get_parent() is Herd


func _fire(shot: Shot) -> void:
	if shot.is_blocked:
		if not _has_warned:
			_has_warned = true
			EventBus.message_requested.emit(tr("AIRGUN_BLOCKED"))
		return
	if _reload > 0.0:
		return
	if not GameState.take_item(PELLETS):
		_reload = settings.dry_seconds
		_play(_click)
		EventBus.message_requested.emit(tr("AIRGUN_NO_PELLETS_AT_HOME" if Cast.get_hero() == SELLER else "AIRGUN_NO_PELLETS"))
		return
	_reload = settings.get_reload_seconds(get_level())
	_play(_pop)
	var muzzle := _rifle.global_transform * AirgunBuilder.MUZZLE
	_show_tracer(muzzle, shot.point)
	AirgunTarget.add_puff(self, muzzle, 0.25, 5)
	if shot.target == null:
		if shot.has_hit:
			AirgunTarget.add_puff(self, shot.point, 0.35, 6)
		_targets.report_miss(shot.point)
		return
	shot.target.hit(shot.point - muzzle)
	_play(_clink if shot.target is TinCan else _poof)
	EventBus.game_event.emit(EVENT, {"target": shot.target.get_kind()})
	var distance := shot.point.distance_to(player.global_position + Vector3.UP * EYE_HEIGHT)
	Skills.add_xp(Skills.SHOOTING, settings.get_hit_xp(shot.target.get_kind(), distance))


func _play(sound: AudioStreamPlayer) -> void:
	# Without a sound card nobody hears it, and the engine reports a leak when the game quits meanwhile.
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()


func _show_tracer(from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.5:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	_tracer.global_transform = Transform3D(Basis.looking_at(way, up), from)
	_tracer.show()
	var tween := create_tween()
	tween.tween_property(_tracer, "global_position", to, TRACER_SECONDS)
	tween.tween_callback(_tracer.hide)
