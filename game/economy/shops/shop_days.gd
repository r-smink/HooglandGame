class_name ShopDays
extends RefCounted
## Remembers which shops were robbed today. A game day ends when the clock of the game jumps back past midnight,
## and at the latest after one game day of playing, so it also works when no clock runs.
## Saved in GameState.extra["shops"].

const KEY: String = "shops"
const CLOCK_KEY: String = "clock"
## One game day in seconds of playing.
const DAY_SECONDS: float = 2880.0
## The clock went back by more than this many hours: a new day.
const BACK_HOURS: float = 0.5


## Call every physics step.
static func advance(delta: float) -> void:
	var state := _get_state()
	state["seconds"] = float(state["seconds"]) + delta
	var clock: Variant = GameState.extra.get(CLOCK_KEY)
	if not (clock is float or clock is int):
		return
	var hour := float(clock)
	var before := float(state["hour"])
	if before >= 0.0 and hour < before - BACK_HOURS:
		state["day"] = int(state["day"]) + 1
	state["hour"] = hour


static func mark_robbed(shop: StringName) -> void:
	var state := _get_state()
	var robbed: Dictionary = state["robbed"]
	robbed[String(shop)] = {"day": int(state["day"]), "until": float(state["seconds"]) + DAY_SECONDS}


static func is_robbed_today(shop: StringName) -> bool:
	var state := _get_state()
	var entry: Variant = (state["robbed"] as Dictionary).get(String(shop))
	if not entry is Dictionary:
		return false
	var robbery: Dictionary = entry
	return int(robbery.get("day", -1)) == int(state["day"]) and float(state["seconds"]) < float(robbery.get("until", 0.0))


## A broken or old save starts clean.
static func _get_state() -> Dictionary:
	var state: Variant = GameState.extra.get(KEY)
	if not state is Dictionary or not (state as Dictionary).get("robbed") is Dictionary:
		state = {"day": 0, "seconds": 0.0, "hour": -1.0, "robbed": {}}
		GameState.extra[KEY] = state
	var result: Dictionary = state
	for key: String in ["day", "seconds", "hour"]:
		if not (result.get(key) is float or result.get(key) is int):
			result[key] = -1.0 if key == "hour" else 0.0
	return result
