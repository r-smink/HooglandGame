class_name Drunk
extends Node
## How much the player has drunk, in glasses, and what that does: a swaying screen, wobbly legs and a drifting
## steering wheel. Kept in GameState.extra["drunk"], so it is saved. Played for laughs: nobody gets hurt.

const KEY: String = "drunk"
const DATA: DrunkData = preload("res://drunk/data/drunk.tres")
const SOBER: int = 0
const TIPSY: int = 1
const WOBBLY: int = 2
const VERY: int = 3
const STAGE_LINES: Dictionary[int, String] = {TIPSY: "DRUNK_TIPSY", WOBBLY: "DRUNK_WOBBLY", VERY: "DRUNK_VERY"}
## The level is told again after this much change.
const SHARE_STEP: float = 0.004

## Swaps the sway, the turn and the double image for blur only.
static var reduced_motion: bool = false

@export var player: Player

var _stage: int = SOBER
var _shown_amount: float = -1.0
var _time: float = 0.0
var _phase: float = 0.0
var _stumble_wait: float = 0.0
var _stumble_left: float = 0.0
var _stumble_side: float = 1.0
var _is_ride_reported: bool = false
var _is_out: bool = false
var _headache_left: float = 0.0
var _last_hour: float = -1.0
var _random := RandomNumberGenerator.new()

@onready var _blur: ColorRect = %Blur
@onready var _blur_material: ShaderMaterial = _blur.material
@onready var _gauge: Control = %Gauge
@onready var _glass: DrunkGlass = %Glass
@onready var _text: Label = %Text


static func get_glasses() -> float:
	var value: Variant = GameState.extra.get(KEY)
	return maxf(float(value), 0.0) if value is float or value is int else 0.0


static func set_glasses(glasses: float) -> void:
	GameState.extra[KEY] = clampf(glasses, 0.0, DATA.pass_out_from * 2.0)


## 0.0 sober to 1.0 lights out.
static func get_amount() -> float:
	return clampf(get_glasses() / DATA.pass_out_from, 0.0, 1.0)


## How strong the screen and the legs are affected, 0.0 to 1.0. Nothing while tipsy.
static func get_effect() -> float:
	return clampf((get_glasses() - DATA.effects_from) / (DATA.pass_out_from - DATA.effects_from), 0.0, 1.0)


static func get_stage() -> int:
	var glasses := get_glasses()
	if glasses >= DATA.very_from:
		return VERY
	if glasses >= DATA.effects_from:
		return WOBBLY
	return TIPSY if glasses >= DATA.tipsy_from else SOBER


## The bar serves no more alcohol.
static func is_cut_off() -> bool:
	return get_glasses() >= DATA.refuse_from


static func is_over_drive_limit() -> bool:
	return get_glasses() >= DATA.drive_limit


## Glasses that eating or drinking an item takes away. The good itself may say so with "sober".
static func get_sobering(item: StringName) -> float:
	var good := PriceList.get_good(item)
	if float(good.get("alcohol", 0.0)) > 0.0:
		return 0.0
	if float(good.get("sober", 0.0)) > 0.0:
		return float(good["sober"])
	if DATA.sober_items.has(item):
		return DATA.sober_items[item]
	return DATA.sober_food if PriceList.is_old_food(item) or PriceList.is_new_food(item) else 0.0


## True for a drink that is only good for sobering up, like water.
static func is_sobering_drink(item: StringName) -> bool:
	var good := PriceList.get_good(item)
	return float(good.get("alcohol", 0.0)) <= 0.0 and (float(good.get("sober", 0.0)) > 0.0 or DATA.sober_items.has(item))


## Share of the steering wheel that moves by itself, -1.0 to 1.0. Player adds it; other drivers may too.
func get_steer_drift() -> float:
	var swing := sin(_time * TAU / DATA.steer_seconds) * 0.7 + sin(_time * TAU / (DATA.steer_seconds * 0.37) + 1.0) * 0.3
	return swing * DATA.steer_drift * get_effect()


func _ready() -> void:
	_random.seed = 7
	_blur.hide()
	_gauge.hide()
	EventBus.game_event.connect(_on_game_event)
	EventBus.time_changed.connect(_on_time_changed)
	_stage = get_stage()
	_reset_stumble()


func _exit_tree() -> void:
	if player != null:
		_set_legs(0.0, 1.0, 1.0, 0.0)


func _physics_process(delta: float) -> void:
	_time += delta
	if get_glasses() > 0.0:
		set_glasses(get_glasses() - delta / DATA.glass_seconds)
	_update_stage()
	_share()
	if player == null:
		return
	_update_legs(delta)
	_update_ride()
	_update_pass_out(delta)


func _process(delta: float) -> void:
	var effect := get_effect()
	_blur.visible = effect > 0.001
	if not _blur.visible:
		return
	_phase += delta * DATA.sway_speed
	var motion := 0.0 if reduced_motion else effect
	_blur_material.set_shader_parameter("blur", DATA.blur_share * effect * (DATA.reduced_blur if reduced_motion else 1.0))
	_blur_material.set_shader_parameter("sway", DATA.sway_share * motion)
	_blur_material.set_shader_parameter("turn", deg_to_rad(DATA.turn_degrees) * motion)
	_blur_material.set_shader_parameter("double_vision", DATA.double_share * motion)
	_blur_material.set_shader_parameter("phase", _phase)


func _update_stage() -> void:
	var stage := get_stage()
	if stage > _stage:
		EventBus.message_requested.emit(tr(STAGE_LINES[stage]))
	elif stage == SOBER and _stage != SOBER and not _is_out and _headache_left <= 0.0:
		EventBus.message_requested.emit(tr("DRUNK_SOBER"))
	_stage = stage


func _share() -> void:
	var amount := get_amount()
	if absf(amount - _shown_amount) < SHARE_STEP and (amount > 0.0) == (_shown_amount > 0.0):
		return
	_shown_amount = amount
	_gauge.visible = amount > 0.0
	_glass.amount = amount
	_text.text = tr("DRUNK_GLASSES") % DutchFormat.number(get_glasses(), 1)
	EventBus.drunk_changed.emit(amount)


# --- Walking and driving --------------------------------------------------------------------

func _update_legs(delta: float) -> void:
	var effect := get_effect()
	if effect <= 0.0:
		_stumble_left = 0.0
		_set_legs(0.0, 1.0, 1.0, 0.0)
		return
	var swing := sin(_time * TAU / DATA.swing_seconds) * 0.65 + sin(_time * TAU / (DATA.swing_seconds * 2.7) + 1.3) * 0.35
	var offset := swing * DATA.drift_radians * effect
	var speed := 1.0
	var is_walking := not player.is_driving() and player.can_act() and Vector2(player.velocity.x, player.velocity.z).length() > 0.5
	if _stumble_left > 0.0:
		_stumble_left -= delta
		var bump := sin(PI * clampf(1.0 - _stumble_left / DATA.stumble_seconds, 0.0, 1.0))
		offset += _stumble_side * DATA.stumble_radians * bump
		speed = lerpf(1.0, DATA.stumble_speed, bump)
	elif is_walking:
		_stumble_wait -= delta * effect
		if _stumble_wait <= 0.0:
			_stumble_left = DATA.stumble_seconds
			_stumble_side = -1.0 if _random.randf() < 0.5 else 1.0
			_reset_stumble()
	_set_legs(offset, speed, lerpf(1.0, DATA.sprint_factor, effect), get_steer_drift())


func _reset_stumble() -> void:
	_stumble_wait = DATA.stumble_every * _random.randf_range(0.6, 1.4)


func is_stumbling() -> bool:
	return _stumble_left > 0.0


func _set_legs(offset: float, speed: float, sprint: float, steer: float) -> void:
	player.steer_offset = offset
	player.speed_factor = speed
	player.sprint_factor = sprint
	player.drive_steer_offset = steer


## Driving with a drink too many is reported once per ride. The police decides whether anybody saw it.
func _update_ride() -> void:
	if not player.is_driving():
		_is_ride_reported = false
		return
	if _is_ride_reported or not is_over_drive_limit() or absf(player.vehicle.get_speed_kmh()) < DATA.drive_speed_kmh:
		return
	_is_ride_reported = true
	EventBus.message_requested.emit(tr("DRUNK_DRIVING"))
	EventBus.crime_committed.emit(&"reckless", player.vehicle.global_position)


# --- Lights out -----------------------------------------------------------------------------

## The existing pass out brings the player home. Nothing else is hurt.
func _update_pass_out(delta: float) -> void:
	if _headache_left > 0.0:
		_headache_left -= delta
		if _headache_left <= 0.0:
			EventBus.message_requested.emit(tr("DRUNK_HEADACHE"))
	if _is_out:
		if not player.is_down:
			_is_out = false
			set_glasses(DATA.wake_glasses)
			_stage = get_stage()
			_headache_left = DATA.headache_seconds
		return
	if get_glasses() < DATA.pass_out_from or player.is_down:
		return
	EventBus.player_hurt.emit(player.health.capacity * 2.0, &"drunk")
	if player.is_down:
		_is_out = true
		EventBus.message_requested.emit(tr("DRUNK_LIGHTS_OUT"))


# --- Drinking, eating and sleeping ----------------------------------------------------------

func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == &"drank":
		set_glasses(get_glasses() + float(data.get("alcohol", 0.0)))
	elif event == &"ate":
		set_glasses(get_glasses() - get_sobering(StringName(str(data.get("item", "")))))
	elif event == &"slept":
		set_glasses(0.0)
		_stage = SOBER


## A night of sleep makes the clock jump.
func _on_time_changed(hour: float) -> void:
	if _last_hour >= 0.0 and fposmod(hour - _last_hour, 24.0) >= DATA.sleep_hours and get_glasses() > 0.0:
		set_glasses(0.0)
		_stage = SOBER
	_last_hour = hour
