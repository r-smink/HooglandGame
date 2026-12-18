class_name PoliceHack
extends RefCounted
## The game of a hack on the police system: a dot runs around a ring, and a press while it is in the opening of the
## ring opens that lock. All locks open before the trace is complete wins. A press beside the opening costs time.
## Rules only, the phone app draws it. Angles are radians, 0 is up and it grows clockwise.

enum State { RUNNING, WON, LOST }

const HIT: StringName = &"hit"
const MISS: StringName = &"miss"
## The opening of a new lock is at least this share of a turn ahead of the dot, and at most the other.
const NEAREST: float = 0.3
const FURTHEST: float = 0.85

var data: PoliceData
## The wanted level this hack was started at, 1 to 3. Higher is harder.
var level: int = 1
var state: State = State.RUNNING
var lock_count: int = 0
## Locks that are open. Also the number of the lock that turns now.
var opened: int = 0
## Where the dot is and where the middle of the opening is.
var angle: float = 0.0
var gap_angle: float = 0.0
## 1 is clockwise, -1 the other way.
var direction: int = 1
## Seconds of the trace that are used, with the cost of misses.
var trace: float = 0.0
## Presses beside the opening.
var misses: int = 0
## The last thing that happened, HIT or MISS, and how long ago.
var feedback: StringName = &""
var feedback_age: float = INF

var _random := RandomNumberGenerator.new()
var _pause_left: float = 0.0


## A fixed seed gives the same game every time, for tests.
func _init(police_data: PoliceData, wanted_level: int, random_seed: int = -1) -> void:
	data = police_data
	level = clampi(wanted_level, 1, WantedLevel.MAX_LEVEL)
	lock_count = data.hack_locks[level - 1]
	if random_seed >= 0:
		_random.seed = random_seed
	else:
		_random.randomize()
	angle = _random.randf() * TAU
	direction = 1 if _random.randf() < 0.5 else -1
	_place_gap()


func is_running() -> bool:
	return state == State.RUNNING


func update(delta: float) -> void:
	feedback_age += delta
	if state != State.RUNNING:
		return
	trace += delta
	if trace >= get_trace_seconds():
		trace = get_trace_seconds()
		state = State.LOST
		return
	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left <= 0.0:
			_next_lock()
		return
	angle = fposmod(angle + direction * get_turn_speed() * delta, TAU)


## The player presses. Returns true when the lock opened.
func press() -> bool:
	if state != State.RUNNING or _pause_left > 0.0:
		return false
	feedback_age = 0.0
	if not is_in_gap():
		feedback = MISS
		misses += 1
		trace += data.hack_miss_seconds[level - 1]
		if trace >= get_trace_seconds():
			trace = get_trace_seconds()
			state = State.LOST
		return false
	feedback = HIT
	opened += 1
	if opened >= lock_count:
		state = State.WON
	else:
		_pause_left = data.hack_pause_seconds
	return true


func is_in_gap() -> bool:
	return absf(angle_difference(angle, gap_angle)) <= get_gap_size() * 0.5


## An opened lock is shown for a moment before the next one turns.
func is_pausing() -> bool:
	return _pause_left > 0.0


## Radians per second of the dot on the lock that turns now.
func get_turn_speed() -> float:
	return data.hack_turns_per_second[level - 1] * TAU * (1.0 + data.hack_speed_gain * opened)


## The size of the opening in radians.
func get_gap_size() -> float:
	return data.hack_gap_share[level - 1] * TAU


func get_trace_seconds() -> float:
	return data.hack_trace_seconds[level - 1]


## 0.0 at the start, 1.0 when the trace is complete.
func get_trace_share() -> float:
	return clampf(trace / get_trace_seconds(), 0.0, 1.0)


func get_time_left() -> float:
	return maxf(get_trace_seconds() - trace, 0.0)


## The next lock turns the other way, with its opening somewhere ahead of the dot.
func _next_lock() -> void:
	_pause_left = 0.0
	direction = -direction
	_place_gap()


func _place_gap() -> void:
	gap_angle = fposmod(angle + direction * _random.randf_range(NEAREST, FURTHEST) * TAU, TAU)
