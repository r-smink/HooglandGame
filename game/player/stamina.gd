class_name Stamina
extends RefCounted
## Energy for sprinting and hard work. Recovers after a short delay.
## A fitter player loses it slower: every fitness level above the first saves a share of the drain.

var capacity: float
var drain_rate: float
var recovery_rate: float
var recovery_delay: float
## After running empty, the player is tired until this ratio is reached.
var restart_ratio: float
var fitness_saving: float
var lowest_drain: float

var current: float
var is_exhausted: bool = false

var _rest_time: float = 0.0
var _factor_xp: float = -1.0
var _factor: float = 1.0


func _init(data: PlayerData) -> void:
	capacity = data.stamina_capacity
	drain_rate = data.stamina_drain_rate
	recovery_rate = data.stamina_recovery_rate
	recovery_delay = data.stamina_recovery_delay
	restart_ratio = data.stamina_restart_ratio
	fitness_saving = data.stamina_fitness_saving
	lowest_drain = data.stamina_lowest_drain
	current = capacity


## Energy for hard work. When empty this costs nothing, so the player recovers while working slowly.
func spend(amount: float) -> void:
	if is_exhausted or amount <= 0.0:
		return
	_rest_time = 0.0
	current = maxf(current - amount * get_drain_factor(), 0.0)
	is_exhausted = is_zero_approx(current)


func refill() -> void:
	current = capacity
	is_exhausted = false


func get_ratio() -> float:
	return current / capacity


## Share of the normal drain at the fitness level of now: 1.0 at level 1.
func get_drain_factor() -> float:
	var xp := Skills.get_xp(Skills.FITNESS)
	if xp != _factor_xp:
		_factor_xp = xp
		_factor = get_drain_factor_at(Skills.get_level_at(Skills.FITNESS, xp))
	return _factor


func get_drain_factor_at(level: int) -> float:
	return maxf(1.0 - fitness_saving * (level - 1), lowest_drain)


## Advances time and returns whether the player sprints this step.
func update(delta: float, wants_sprint: bool) -> bool:
	if wants_sprint and not is_exhausted:
		_rest_time = 0.0
		current = maxf(current - drain_rate * get_drain_factor() * delta, 0.0)
		is_exhausted = is_zero_approx(current)
		return true
	_rest_time += delta
	if _rest_time >= recovery_delay:
		current = minf(current + recovery_rate * delta, capacity)
	if is_exhausted and get_ratio() >= restart_ratio:
		is_exhausted = false
	return false
