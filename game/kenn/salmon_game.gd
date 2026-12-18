class_name SalmonGame
extends RefCounted
## Smoking salmon: a small game of under a minute. The heat of the smoker must stay in the green band while the
## fire dies down and gusts of wind push it around, and the fillets are turned once at the right moment.
## Gets the buttons every step. The HUD reads the state.

const GOOD: StringName = &"good"
const HOT: StringName = &"hot"
const COLD: StringName = &"cold"

## The numbers, from "game" in salmon_evenings.json.
var numbers: Dictionary
var elapsed: float = 0.0
## Heat in the smoker, 0.0 to 1.0.
var heat: float = 0.0
## Wood that still has to catch fire, as the heat it will give.
var fuel: float = 0.0
## What the wind does to the fire now: -1.0 blows it down, 1.0 fans it, 0.0 no wind.
var gust: float = 0.0
var is_flap_open: bool = false
var is_turned: bool = false
## GOOD, HOT or COLD.
var feedback: StringName = GOOD
## Logs put on the fire.
var logs: int = 0

var _band_seconds: float = 0.0
var _hot_seconds: float = 0.0
var _cold_seconds: float = 0.0
var _turn_points: float = 0.0
var _wood_wait: float = 0.0
var _gust_wait: float = 0.0
var _gust_left: float = 0.0
var _random := RandomNumberGenerator.new()


func _init(game_numbers: Dictionary, random_seed: int = 0) -> void:
	numbers = game_numbers
	heat = _number("start_heat")
	if random_seed != 0:
		_random.seed = random_seed
	else:
		_random.randomize()
	_gust_wait = _pick("gust_every")


func get_seconds() -> float:
	return _number("seconds")


func is_over() -> bool:
	return elapsed >= get_seconds()


func get_time_left() -> float:
	return maxf(get_seconds() - elapsed, 0.0)


## Share of the session that is done, 0.0 to 1.0.
func get_share() -> float:
	return clampf(elapsed / get_seconds(), 0.0, 1.0)


func get_band_low() -> float:
	return _number("band_low")


func get_band_high() -> float:
	return _number("band_high")


## The moment to turn the fillets, in seconds from the start.
func get_turn_moment() -> float:
	return get_seconds() * _number("turn_at")


## Seconds until the moment to turn: negative when it has passed.
func get_turn_wait() -> float:
	return get_turn_moment() - elapsed


func is_turn_time() -> bool:
	return not is_turned and absf(get_turn_wait()) <= _number("turn_window")


## The moment to turn comes soon: time to tell the player.
func is_turn_near() -> bool:
	return not is_turned and get_turn_wait() > _number("turn_window") and get_turn_wait() <= _number("turn_window") + _number("turn_notice")


func has_missed_turn() -> bool:
	return not is_turned and get_turn_wait() < -_number("turn_window")


## Share of the time that the heat was right, 0.0 to 1.0.
func get_heat_share() -> float:
	return clampf(_band_seconds / maxf(elapsed - _number("grace"), 0.5), 0.0, 1.0)


## How well it goes so far, 0.0 to 1.0.
func get_score() -> float:
	return clampf(get_heat_share() * _number("heat_weight") + _turn_points * _number("turn_weight"), 0.0, 1.0)


## What went wrong most: true for too hot, false for too cold.
func is_mostly_hot() -> bool:
	return _hot_seconds > _cold_seconds


## `wood` and `turn` are true in the step that the button is pressed, `flap` as long as it is held.
func update(delta: float, wood: bool, flap: bool, turn: bool) -> void:
	if is_over():
		return
	elapsed += delta
	_wood_wait = maxf(_wood_wait - delta, 0.0)
	if wood and _wood_wait <= 0.0:
		fuel = minf(fuel + _number("wood_push"), _number("most_fuel"))
		_wood_wait = _number("wood_pause")
		logs += 1
	if turn and not is_turned:
		_turn_points = 1.0 if is_turn_time() else _number("stray_turn_points")
		is_turned = true
	is_flap_open = flap
	_update_gust(delta)
	var burnt := minf(fuel, _number("burn_rate") * delta)
	fuel -= burnt
	# A hot fire loses its heat faster than a low one.
	var change := burnt - _number("cool_rate") * (0.5 + heat) * delta + gust * _number("gust_push") * delta
	if flap:
		change -= _number("flap_rate") * delta
	heat = clampf(heat + change, 0.0, 1.0)
	feedback = HOT if heat > get_band_high() else (COLD if heat < get_band_low() else GOOD)
	if elapsed <= _number("grace"):
		return
	match feedback:
		GOOD:
			_band_seconds += delta
		HOT:
			_hot_seconds += delta
		COLD:
			_cold_seconds += delta


func _update_gust(delta: float) -> void:
	if _gust_left > 0.0:
		_gust_left -= delta
		if _gust_left <= 0.0:
			gust = 0.0
			_gust_wait = _pick("gust_every")
		return
	_gust_wait -= delta
	if _gust_wait <= 0.0:
		gust = -1.0 if _random.randf() < 0.5 else 1.0
		_gust_left = _pick("gust_seconds")


func _number(key: String) -> float:
	return float(numbers.get(key, 0.0))


## A number between the two of a pair in the data.
func _pick(key: String) -> float:
	var pair: Variant = numbers.get(key)
	if pair is Array and (pair as Array).size() == 2:
		return _random.randf_range(float((pair as Array)[0]), float((pair as Array)[1]))
	return 1.0
