class_name FestivalEscort
extends RefCounted
## Somebody who walks along with the hero, without physics: on night 1 Willem as second guard, and Kenn on his way
## out, wobbling. Kenn walks behind the hero over the path the hero took, sways from side to side, and now and then
## turns back towards the tables. Staying close keeps him on course. He never falls.
## Knows nothing about the scene: the festival moves the body to `position` after every update().

## Kenn turns back to the tables. The festival can let him shout something.
signal drifted
## A moment for a line, every "shout_every" seconds.
signal shouted

var position: Vector3 = Vector3.ZERO
## The direction he walks in, as a yaw like a Person.
var heading: float = 0.0
## Meters per second of the last update, for the walking animation.
var speed: float = 0.0
var is_drifting: bool = false
## The goal of an escort, INF to follow the hero forever.
var goal: Vector3 = Vector3.INF
## Where he wants to go back to.
var home: Vector3 = Vector3.INF

var numbers: Dictionary = {}
var _trail: Array[Vector3] = []
var _time: float = 0.0
var _drift_left: float = 0.0
var _since_shout: float = 0.0
var _random := RandomNumberGenerator.new()


func _init(start: Vector3, escort_numbers: Dictionary, seed_value: int = -1) -> void:
	position = start
	numbers = escort_numbers
	_random.seed = seed_value if seed_value >= 0 else int(numbers.get("seed", 1))


func get_number(key: String) -> float:
	return float(numbers.get(key, 0.0))


## True when he stands at the goal.
func is_there() -> bool:
	return goal.is_finite() and _flat(position, goal) <= get_number("exit_radius")


## One step. `hero` is where the hero is now.
func update(delta: float, hero: Vector3) -> void:
	_time += delta
	_note_trail(hero)
	var before := position
	var to_hero := _flat(position, hero)
	var keep_close := get_number("keep_close")
	if is_drifting:
		_drift_left -= delta
		if to_hero <= keep_close * 0.6 or _drift_left <= 0.0 or not home.is_finite():
			is_drifting = false
			_trail.clear()
		else:
			_walk_to(home, get_number("drift_speed"), delta)
	elif to_hero > keep_close and get_number("drift_chance") > 0.0 and home.is_finite() \
			and _random.randf() < get_number("drift_chance") * delta:
		is_drifting = true
		_drift_left = get_number("drift_seconds")
		drifted.emit()
	if not is_drifting and to_hero > get_number("follow_distance") and to_hero < get_number("wait_distance"):
		var walk := get_number("walk_speed") if to_hero < keep_close * 1.5 else get_number("catch_up_speed")
		_walk_to(_next_target(hero), walk, delta)
	_sway(delta)
	var moved := Vector2(position.x - before.x, position.z - before.z)
	speed = moved.length() / delta if delta > 0.0 else 0.0
	if moved.length() > 0.001:
		heading = atan2(-moved.x, -moved.y)
	_since_shout += delta
	var every := get_number("shout_every")
	if every > 0.0 and _since_shout >= every:
		_since_shout = 0.0
		shouted.emit()


## The path the hero walked, so he goes around tables and tents just like the hero.
func _note_trail(hero: Vector3) -> void:
	if _trail.is_empty() or _flat(_trail.back(), hero) >= get_number("trail_step"):
		_trail.append(hero)
	# The hero does not walk in circles forever.
	while _trail.size() > 200:
		_trail.pop_front()


func _next_target(hero: Vector3) -> Vector3:
	# Points he already passed, or that are behind him, do not matter.
	while _trail.size() > 1 and _flat(position, _trail[0]) < get_number("trail_step"):
		_trail.pop_front()
	return _trail[0] if not _trail.is_empty() else hero


func _walk_to(target: Vector3, walk_speed: float, delta: float) -> void:
	var flat := Vector3(target.x, position.y, target.z)
	position = position.move_toward(flat, walk_speed * delta)


## A sway from side to side across the way he walks.
func _sway(delta: float) -> void:
	var width := get_number("wobble_width")
	if width <= 0.0:
		return
	var way := Vector2(sin(-heading), -cos(heading))
	var across := Vector2(-way.y, way.x)
	var speed_of_sway := get_number("wobble_speed")
	var step := (sin(_time * speed_of_sway) - sin((_time - delta) * speed_of_sway)) * width * 0.5
	position += Vector3(across.x, 0.0, across.y) * step


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
