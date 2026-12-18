class_name AirGun
extends Node3D
## The air rifle of the player, for rats and tin cans only. Hold "aim", press "attack", and "switch_weapon" puts it
## away. Shots near people, vehicles or farm animals are blocked. Also shows the targets of the missions.
## The player owns it after the rats mission, before that it is only lent by a mission. Every shot takes a pellet.
## Hits give shooting experience: a higher level sways less and reloads faster. From the level in skills.json
## the crate of the seller also has a scope, used with the mouse wheel or the "scope" action while aiming.
## The same hands also hold the pistol ("Glock", traded with Harry): "switch_weapon" goes from the rifle to the pistol
## to empty hands. The pistol aims the same way and also hits cans and rats, and it is the one weapon that hits
## residents (fictional people on the street): they fall over like after a punch, get up and run off. Everybody
## else (friends, children, story people, Robert, every named person) still blocks the shot. Every shot is the crime
## "shooting" when somebody sees it, and takes a round.

enum Weapon { NONE, RIFLE, PISTOL }

const ITEM: StringName = &"air_rifle"
const PISTOL: StringName = &"pistol"
const PISTOL_AMMO: StringName = &"pistol_ammo"
const PISTOL_DATA: String = "res://airgun/data/pistol.tres"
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
## Residents that a pistol shot may pass, at most, before the line counts as blocked.
const MAX_SWEEPS: int = 6
const EMPTY_COLOR := Color(1.0, 0.4, 0.3)

enum ScopeOffer { LOCKED, FOR_SALE, SOLD }


## Result of looking along the line of fire.
class Shot:
	var point: Vector3 = Vector3.ZERO
	var is_blocked: bool = false
	var has_hit: bool = false
	var target: AirgunTarget = null
	var collider: Object = null
	## A resident in the line of fire of the pistol.
	var victim: Resident = null


@export var player: Player
## Knows what a mission step needs and when somebody talks. Without it there are no targets.
@export var missions: Missions
## Lets the rifle be aimed inside shops. Without it the rifle stays away in every interior.
@export var homes: HomeManager
@export var settings: AirGunData
@export var pistol_settings: PistolData

## Without a captured mouse a menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"

var _weapon: Weapon = Weapon.NONE
var _has_explained_pistol: bool = false
var _has_warned_pistol: bool = false
var _pistol: MeshInstance3D = null
var _flash: OmniLight3D = null
var _flash_ball: MeshInstance3D = null
var _bang: AudioStreamPlayer = null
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
	_add_pistol_parts()
	_rifle.hide()
	_tracer.hide()
	_crosshair.hide()
	_pellets.hide()
	_pellets_aim.hide()
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.game_event.connect(_on_game_event)


func _exit_tree() -> void:
	_stop_aiming()


## True when the player has the rifle or the pistol in the hands. The fists must not punch then.
func is_active() -> bool:
	return (_weapon != Weapon.NONE and has_weapon(_weapon) and is_instance_valid(player) and player.can_process()
			and not player.is_driving() and _is_allowed_here())


## The weapon in the hands, also while it is not usable here (in a car, indoors).
func get_weapon() -> Weapon:
	return _weapon if has_weapon(_weapon) else Weapon.NONE


func has_weapon(weapon: Weapon) -> bool:
	match weapon:
		Weapon.RIFLE:
			return has_rifle()
		Weapon.PISTOL:
			return has_pistol()
	return false


## The pistol is the own one as soon as it is carried. One in a safe does nothing.
func has_pistol() -> bool:
	return GameState.count_item(PISTOL) > 0.0


func get_rounds() -> int:
	return floori(GameState.count_item(PISTOL_AMMO) + 0.0001)


## Takes a weapon in the hands, or puts it away with NONE. A weapon that is not carried is not taken.
func select_weapon(weapon: Weapon) -> void:
	_weapon = weapon if has_weapon(weapon) else Weapon.NONE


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
	return _is_aiming and _wants_scope and has_scope() and _weapon == Weapon.RIFLE


func get_crate() -> CrateMenu:
	return _crate


## The rifle in the hands, or nothing at all (also no pistol) with false.
func select(is_on: bool) -> void:
	select_weapon(Weapon.RIFLE if is_on else Weapon.NONE)


## "switch_weapon": the rifle, then the pistol, then empty hands. Weapons that are not carried are skipped.
func switch_weapon() -> void:
	var order: Array[Weapon] = [Weapon.NONE, Weapon.RIFLE, Weapon.PISTOL]
	var at := order.find(get_weapon())
	for step in range(1, order.size() + 1):
		var next := order[(at + step) % order.size()]
		if next == Weapon.NONE or has_weapon(next):
			select_weapon(next)
			return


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
	if item == PISTOL:
		if count > 0.0 and _weapon != Weapon.PISTOL:
			select_weapon(Weapon.PISTOL)
			if not _has_explained_pistol:
				_has_explained_pistol = true
				EventBus.message_requested.emit(tr("PISTOL_HELP"))
		elif count <= 0.0 and _weapon == Weapon.PISTOL:
			select_weapon(Weapon.NONE)
		return
	if item != ITEM:
		return
	if count > 0.0 or _weapon == Weapon.RIFLE:
		select(count > 0.0)
	if _weapon == Weapon.RIFLE and not _has_explained:
		_has_explained = true
		EventBus.message_requested.emit(tr("AIRGUN_HELP"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_weapon"):
		switch_weapon()
	elif event.is_action_pressed("attack") and is_active() and _may_use():
		if _is_aiming:
			_wants_shot = true
		elif not _has_hinted:
			_has_hinted = true
			EventBus.message_requested.emit(tr("AIRGUN_AIM_FIRST"))
	elif _is_aiming and has_scope() and _weapon == Weapon.RIFLE:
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
	var is_pistol := _weapon == Weapon.PISTOL
	if active:
		var ammo := get_rounds() if is_pistol else get_pellets()
		_pellets.text = tr("PISTOL_ROUNDS" if is_pistol else "AIRGUN_PELLETS") % ammo
		_pellets_aim.text = str(ammo)
		_pellets_aim.modulate = EMPTY_COLOR if ammo == 0 else Color.WHITE
	var held := _pistol if is_pistol else _rifle
	var other := _rifle if is_pistol else _pistol
	other.hide()
	if not active:
		_pose = 0.0
		held.hide()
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
	var aim_at := shot.point if shot != null else ahead
	if is_pistol:
		held.global_transform = AirGunPose.apply_pistol(visual, aim_at, _pose)
	else:
		held.global_transform = AirGunPose.apply(visual, aim_at, _pose)
	if not held.visible:
		held.show()
		held.reset_physics_interpolation()
	if shot == null:
		return
	_crosshair.show_state(shot.is_blocked, shot.target != null or shot.victim != null, 1.0 - _reload / _get_reload())
	_crosshair.show_view(_get_sway_on_screen(), is_scoped())
	if _wants_shot:
		_wants_shot = false
		_fire(shot)


## The hands are never quite still. A better shot and a scope make the drift smaller.
func _update_sway(delta: float) -> void:
	_sway_time += delta * settings.sway_speed * TAU
	var degrees := settings.get_sway_degrees(get_level(), is_scoped())
	if _weapon == Weapon.PISTOL:
		degrees *= pistol_settings.sway_degrees / maxf(settings.sway_degrees, 0.001)
	var reach := deg_to_rad(degrees)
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
	if has_targets and not _had_targets and has_rifle():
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
		if not _has_missed_rifle and not (has_pistol() and get_rounds() > 0):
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
	var walk_speed := pistol_settings.aim_walk_speed if _weapon == Weapon.PISTOL else settings.aim_walk_speed
	_slow_data.walk_speed = walk_speed
	_slow_data.sprint_speed = walk_speed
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
	var shot_range := pistol_settings.shot_range if _weapon == Weapon.PISTOL else settings.shot_range
	var length := _check_line(shot, from, from + direction * shot_range)
	var seen := shot.collider
	shot.target = _targets.find_target(from, direction, length)
	var victim := seen as Resident if _weapon == Weapon.PISTOL and shot.target == null else null
	var aim := shot.target.get_center() if shot.target != null else shot.point
	var has_hit := shot.has_hit
	var way := aim - eye
	if way.length() > 0.5:
		# The last bit is left out, the line would touch the surface there.
		if _check_line(shot, eye, aim - way.normalized() * 0.1) < way.length() - 0.3:
			shot.target = null
			victim = null
		else:
			shot.point = aim
			shot.has_hit = has_hit
	if shot.is_blocked:
		shot.target = null
		victim = null
	shot.collider = seen
	shot.victim = victim if victim != null and not victim.is_down() else null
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
	if not _is_way_free(space, from, shot.point):
		shot.is_blocked = true
	return from.distance_to(shot.point)


## Nobody who must not be hit is on or beside the line. For the pistol a resident on the way does not count:
## a ball is swept along the line, and every resident it touches is left out and the sweep is done again.
func _is_way_free(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = settings.safety_radius
	var wide := PhysicsShapeQueryParameters3D.new()
	wide.shape = ball
	wide.collision_mask = BLOCKING
	var exclude: Array[RID] = [player.get_rid()]
	for attempt in MAX_SWEEPS:
		wide.transform.origin = from
		wide.motion = to - from
		wide.exclude = exclude
		var share := space.cast_motion(wide)
		if share[0] >= 1.0:
			return true
		if _weapon != Weapon.PISTOL:
			return false
		wide.transform.origin = from + (to - from) * share[1]
		wide.motion = Vector3.ZERO
		var touched := space.get_rest_info(wide)
		var body := instance_from_id(int(touched.get("collider_id", 0))) as Resident if not touched.is_empty() else null
		if body == null:
			return false
		exclude.append(body.get_rid())
	return false


func _is_protected(collider: Node) -> bool:
	var body := collider as CollisionObject3D
	if _weapon == Weapon.PISTOL and body is Resident:
		return false
	return body == null or body.collision_layer & BLOCKING != 0 or body.get_parent() is Herd


func _fire(shot: Shot) -> void:
	if _weapon == Weapon.PISTOL:
		_fire_pistol(shot)
		return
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
	_reload = _get_reload()
	_play(_pop)
	var muzzle := _rifle.global_transform * AirgunBuilder.MUZZLE
	_show_tracer(muzzle, shot.point)
	AirgunTarget.add_puff(self, muzzle, 0.25, 5)
	if shot.target == null:
		if shot.has_hit:
			AirgunTarget.add_puff(self, shot.point, 0.35, 6)
		_targets.report_miss(shot.point)
		return
	_hit_target(shot, muzzle)


func _hit_target(shot: Shot, muzzle: Vector3) -> void:
	shot.target.hit(shot.point - muzzle)
	_play(_clink if shot.target is TinCan else _poof)
	EventBus.game_event.emit(EVENT, {"target": shot.target.get_kind()})
	var distance := shot.point.distance_to(player.global_position + Vector3.UP * EYE_HEIGHT)
	Skills.add_xp(Skills.SHOOTING, settings.get_hit_xp(shot.target.get_kind(), distance))


# --- The pistol -----------------------------------------------------------------------------

func _get_reload() -> float:
	if _weapon == Weapon.PISTOL:
		return pistol_settings.reload_seconds * maxf(1.0 - settings.reload_less_per_level * (get_level() - 1), 0.1)
	return settings.get_reload_seconds(get_level())


## Loud: a bang and a flash. Residents nearby get a fright, a resident in the line falls over, and whoever sees it
## tells the police. Friends, children, story people and Robert are never hit: they block the shot.
func _fire_pistol(shot: Shot) -> void:
	if shot.is_blocked:
		if not _has_warned_pistol:
			_has_warned_pistol = true
			EventBus.message_requested.emit(tr("PISTOL_BLOCKED"))
		return
	if _reload > 0.0:
		return
	if not GameState.take_item(PISTOL_AMMO):
		_reload = pistol_settings.dry_seconds
		_play(_click)
		EventBus.message_requested.emit(tr("PISTOL_NO_ROUNDS"))
		return
	_reload = _get_reload()
	_play(_bang)
	var muzzle := _pistol.global_transform * PistolBuilder.MUZZLE
	_show_tracer(muzzle, shot.point)
	_show_flash(muzzle)
	AirgunTarget.add_puff(self, muzzle, 0.2, 4)
	var from := player.global_position
	if shot.victim != null:
		shot.victim.take_shot(muzzle, pistol_settings.hit_strength)
		EventBus.crime_committed.emit(pistol_settings.crime, shot.victim.global_position)
	EventBus.crime_committed.emit(pistol_settings.crime, from)
	_startle_residents(from, shot.victim)
	if shot.target != null:
		_hit_target(shot, muzzle)
	elif shot.victim == null:
		if shot.has_hit:
			AirgunTarget.add_puff(self, shot.point, 0.3, 5)
		_targets.report_miss(shot.point)


## Everybody on the street near the shot walks or runs away from it.
func _startle_residents(at: Vector3, victim: Resident) -> void:
	for node in get_tree().get_nodes_in_group(Residents.WITNESS_GROUP):
		var street := node as Residents
		if street == null:
			continue
		for resident in street.get_active():
			if resident != victim and resident.global_position.distance_to(at) < pistol_settings.startle_distance:
				resident.startle(at)


func _show_flash(at: Vector3) -> void:
	_flash.global_position = at
	_flash_ball.global_position = at
	_flash.show()
	_flash_ball.show()
	get_tree().create_timer(pistol_settings.flash_seconds, false).timeout.connect(func() -> void:
		if is_instance_valid(_flash):
			_flash.hide()
			_flash_ball.hide())


## The pistol, its flash and its bang are made in code: a few boxes and one light without shadows.
func _add_pistol_parts() -> void:
	if pistol_settings == null:
		pistol_settings = load(PISTOL_DATA) as PistolData
	_pistol = MeshInstance3D.new()
	_pistol.name = "Pistol"
	_pistol.mesh = PistolBuilder.get_mesh()
	_pistol.hide()
	add_child(_pistol)
	_flash = OmniLight3D.new()
	_flash.name = "Flash"
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.light_energy = pistol_settings.flash_energy
	_flash.omni_range = pistol_settings.flash_range
	_flash.shadow_enabled = false
	_flash.hide()
	add_child(_flash)
	var ball := SphereMesh.new()
	ball.radius = pistol_settings.flash_size
	ball.height = pistol_settings.flash_size * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.85, 0.5)
	ball.material = glow
	_flash_ball = MeshInstance3D.new()
	_flash_ball.name = "FlashBall"
	_flash_ball.mesh = ball
	_flash_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_ball.hide()
	add_child(_flash_ball)
	_bang = AudioStreamPlayer.new()
	_bang.name = "Bang"
	_bang.stream = PistolBuilder.get_bang()
	_bang.volume_db = -6.0
	add_child(_bang)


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
