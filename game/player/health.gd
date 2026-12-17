class_name Health
extends RefCounted
## Health of the player. Comes back by itself up to a limit, food does the rest.

var capacity: float
var recovery_rate: float
var recovery_delay: float
## Health does not come back by itself above this ratio.
var recovery_limit: float

var current: float

var _rest_time: float = 0.0


func _init(data: PlayerData) -> void:
	capacity = data.health_capacity
	recovery_rate = data.health_recovery_rate
	recovery_delay = data.health_recovery_delay
	recovery_limit = data.health_recovery_limit
	current = capacity


func get_ratio() -> float:
	return current / capacity


func is_empty() -> bool:
	return current <= 0.0


func hurt(amount: float) -> void:
	current = maxf(current - maxf(amount, 0.0), 0.0)
	_rest_time = 0.0


func heal(amount: float) -> void:
	current = minf(current + maxf(amount, 0.0), capacity)


func update(delta: float) -> void:
	_rest_time += delta
	var limit := capacity * recovery_limit
	if _rest_time >= recovery_delay and current < limit:
		current = minf(current + recovery_rate * delta, limit)
