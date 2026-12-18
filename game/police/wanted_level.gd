class_name WantedLevel
extends RefCounted
## Heat from crimes and the wanted level that follows from it. Every full point of heat is a star.

const MAX_LEVEL: int = 3

var data: PoliceData
var heat: float = 0.0
var level: int = 0

var _time: float = 0.0
## Moment of the last crime per kind.
var _last: Dictionary[StringName, float] = {}


func _init(police_data: PoliceData) -> void:
	data = police_data


## Returns false for a crime that does not count: unknown, or the same one again.
func add_crime(kind: StringName) -> bool:
	var points: float = data.heat.get(kind, 0.0)
	if points <= 0.0 or _time - _last.get(kind, -INF) < data.repeat_seconds:
		return false
	_last[kind] = _time
	heat = minf(heat + points, MAX_LEVEL + 0.9)
	level = mini(floori(heat + 0.001), MAX_LEVEL)
	return true


## Brings the level down to a lower one, never up. Returns whether it changed.
func lower_to(target: int) -> bool:
	if target < 0 or target >= level:
		return false
	level = target
	heat = float(target)
	return true


func clear() -> void:
	heat = 0.0
	level = 0
	_last.clear()


## Small things are forgotten, a star is not.
func update(delta: float) -> void:
	_time += delta
	if level == 0:
		heat = maxf(heat - data.cool_per_second * delta, 0.0)


## What an arrest costs: the loot goes back first, then the fine, never more than there is.
static func settle(level_now: int, euros: float, loot: float, police_data: PoliceData) -> Dictionary[String, float]:
	var cents := roundi(euros * 100.0)
	var loot_cents := clampi(roundi(loot * 100.0), 0, cents)
	var fine := police_data.fines[clampi(level_now, 1, police_data.fines.size()) - 1]
	var fine_cents := clampi(roundi(fine * 100.0), 0, cents - loot_cents)
	return {"loot": loot_cents / 100.0, "fine": fine_cents / 100.0}
