class_name GymGame
extends RefCounted
## One training session on a machine: a small game of about half a minute.
## Gets the buttons every step. The HUD and the pose of the body read the state.

const TREADMILL: StringName = &"treadmill"
const BIKE: StringName = &"bike"
const BENCH: StringName = &"bench"
const BAG: StringName = &"bag"
const KINDS: Array[StringName] = [TREADMILL, BIKE, BENCH, BAG]
const PERFECT: StringName = &"perfect"
const GOOD: StringName = &"good"
const MISS: StringName = &"miss"

var kind: StringName
var data: GymData
var elapsed: float = 0.0
## 0.0 to 1.0, how hard the body works right now.
var effort: float = 0.0
## The last result and how long ago it was.
var feedback: StringName = &""
var feedback_age: float = INF
## Good steps, half turns, repetitions or hits.
var count: int = 0

## Treadmill: the moment of the coming step.
var beat_at: float = 0.0
## Bike: speed of the pedals and the middle of the green band, 0.0 to 1.0.
var speed: float = 0.0
var band_center: float = 0.5
## Bench: height of the bar, 0.0 to 1.0.
var lift: float = 0.0
var is_lowering: bool = false
## Punching bag: the side to hit, -1 left, 1 right, 0 nothing. `punched` is the side hit in this step.
var cue: int = 0
var cue_left: float = 0.0
var punched: int = 0

var _points: float = 0.0
var _total: float = 0.0
var _last_side: int = 0
var _band_seconds: float = 0.0
var _top_seconds: float = 0.0
var _cue_wait: float = 0.0
var _random := RandomNumberGenerator.new()


func _init(machine_kind: StringName, numbers: GymData) -> void:
	kind = machine_kind
	data = numbers
	beat_at = data.beat_seconds * 2.0
	band_center = data.band_low
	_cue_wait = data.cue_pause


func is_over() -> bool:
	return elapsed >= data.session_seconds


func get_time_left() -> float:
	return maxf(data.session_seconds - elapsed, 0.0)


## Share of the session that is done, 0.0 to 1.0.
func get_share() -> float:
	return clampf(elapsed / data.session_seconds, 0.0, 1.0)


## How well it goes so far, 0.0 to 1.0.
func get_quality() -> float:
	match kind:
		BIKE:
			return clampf(_band_seconds / maxf(elapsed - data.band_grace, 0.5), 0.0, 1.0)
		BENCH:
			return clampf(_points / maxf(data.lift_target * get_share(), 1.0), 0.0, 1.0)
	return clampf(_points / maxf(_total, 1.0), 0.0, 1.0)


## Seconds between two steps on the treadmill at this moment.
func get_beat_seconds() -> float:
	return lerpf(data.beat_seconds, data.beat_fastest, get_share())


## `tap` and `hold` are the jump button, `left` and `right` are true in the step they are pressed.
func update(delta: float, tap: bool, hold: bool, left: bool, right: bool) -> void:
	if is_over():
		return
	elapsed += delta
	feedback_age += delta
	punched = 0
	var side := -1 if left else (1 if right else 0)
	match kind:
		TREADMILL:
			_update_treadmill(delta, tap)
		BIKE:
			_update_bike(delta, side)
		BENCH:
			_update_bench(delta, hold)
		BAG:
			_update_bag(delta, side)


func _score(points: float) -> void:
	_points += points
	_total += 1.0
	if points > 0.0:
		count += 1
	feedback = PERFECT if points >= 1.0 else (GOOD if points > 0.0 else MISS)
	feedback_age = 0.0


func _update_treadmill(delta: float, tap: bool) -> void:
	if tap:
		var off := absf(elapsed - beat_at)
		if off <= data.good_window:
			_score(1.0 if off <= data.perfect_window else data.good_points)
			beat_at += get_beat_seconds()
		else:
			_total += data.stray_cost
			feedback = MISS
			feedback_age = 0.0
	elif elapsed - beat_at > data.good_window:
		_score(0.0)
		beat_at += get_beat_seconds()
	effort = lerpf(effort, get_quality(), 1.0 - exp(-2.0 * delta))


func _update_bike(delta: float, side: int) -> void:
	if side != 0 and side != _last_side:
		_last_side = side
		speed = minf(speed + data.pedal_push, 1.0)
		count += 1
	speed = maxf(speed - speed * data.pedal_drag * delta, 0.0)
	band_center = lerpf(data.band_low, data.band_high, 0.5 - 0.5 * cos(TAU * elapsed / data.band_period))
	var is_in_band := absf(speed - band_center) <= data.band_width * 0.5
	if is_in_band and elapsed > data.band_grace:
		_band_seconds += delta
	var result := GOOD if is_in_band else MISS
	if elapsed > data.band_grace and result != feedback:
		feedback = result
		feedback_age = 0.0
	effort = speed


func _update_bench(delta: float, hold: bool) -> void:
	effort = lift
	if is_lowering:
		lift = maxf(lift - data.lift_fall * delta, 0.0)
		is_lowering = lift > 0.0 or hold
		return
	if hold:
		var rise := data.lift_rise * maxf(1.0 - data.lift_fatigue * count, data.lift_slowest)
		lift = minf(lift + rise * delta, 1.0)
		if lift >= 1.0:
			_top_seconds += delta
			if _top_seconds > data.lift_hold_limit:
				_end_repetition(false)
	elif lift > 0.0:
		_end_repetition(lift >= data.lift_zone)


func _end_repetition(is_good: bool) -> void:
	_score(1.0 if is_good else 0.0)
	is_lowering = true
	_top_seconds = 0.0


func _update_bag(delta: float, side: int) -> void:
	effort = maxf(effort - delta * 2.5, 0.0)
	if side != 0:
		punched = side
		effort = 1.0
	if cue == 0:
		_cue_wait -= delta
		if _cue_wait <= 0.0:
			cue = -1 if _random.randf() < 0.5 else 1
			cue_left = data.cue_window
		return
	cue_left -= delta
	if side == 0 and cue_left > 0.0:
		return
	if side == cue:
		_score(1.0 if cue_left > data.cue_window * 0.5 else data.good_points)
	else:
		_score(0.0)
	cue = 0
	_cue_wait = lerpf(data.cue_pause, data.cue_pause_fastest, get_share())
