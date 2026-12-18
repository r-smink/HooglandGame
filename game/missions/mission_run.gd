class_name MissionRun
extends RefCounted
## Progress of one mission. Knows nothing about the scene: the runner reports what happens.

signal step_started(step: Dictionary)
signal progress_changed
signal finished
signal failed(reason_key: String)

var mission: Dictionary
var step_index: int = -1
## Count, seconds of work or index of the next checkpoint, depending on the step.
var progress: float = 0.0
## Seconds left for the mission or the race, INF without a limit.
var mission_seconds: float = INF
var race_seconds: float = INF
## Pickups of the current step that are already taken.
var taken: Dictionary[int, bool] = {}
## Sums of a data field over the counted events of steps with "tally", for a reward per kilo.
var tallies: Dictionary[String, float] = {}


func _init(source: Dictionary) -> void:
	mission = source
	if source.has("seconds"):
		mission_seconds = float(source["seconds"])


func get_step() -> Dictionary:
	var steps: Array = mission["steps"]
	return steps[step_index] if step_index >= 0 and step_index < steps.size() else {}


func get_type() -> String:
	return str(get_step().get("type", ""))


## Positions of the current step, names not resolved yet.
func get_points() -> Array:
	var step := get_step()
	if step.has("points"):
		return step["points"]
	if not step.has("at"):
		return []
	var at: Variant = step["at"]
	if get_type() == "collect" and at is Array and not at.is_empty() and not (at[0] is float or at[0] is int):
		return at
	return [at]


func get_target() -> float:
	var step := get_step()
	match get_type():
		"collect", "race":
			return get_points().size()
		"work":
			return float(step["seconds"])
		"event", "deliver":
			return float(step.get("count", 1))
	return 1.0


## True when the current step waits for a call to this person.
func wants_call(person: StringName) -> bool:
	return get_type() == "call" and StringName(str(get_step().get("person", ""))) == person


func next_step() -> void:
	for flag: String in get_step().get("flags", []):
		GameState.set_flag(StringName(flag))
	step_index += 1
	progress = 0.0
	race_seconds = INF
	taken.clear()
	if get_step().is_empty():
		finished.emit()
	else:
		step_started.emit(get_step())


## Adds to the count of the step and goes on when it is complete.
func advance(amount: float = 1.0) -> void:
	progress += amount
	progress_changed.emit()
	if progress + 0.0001 >= get_target():
		next_step()


func report_event(event: StringName, data: Dictionary) -> void:
	var step := get_step()
	if get_type() != "event" or StringName(str(step["event"])) != event:
		return
	var wanted: Dictionary = step.get("match", {})
	for key: String in wanted:
		if str(data.get(key, "")) != str(wanted[key]):
			return
	if step.has("tally"):
		var field := str(step["tally"])
		tallies[field] = tallies.get(field, 0.0) + float(data.get(field, 0.0))
	advance(float(data.get(step["sum"], 0.0)) if step.has("sum") else 1.0)


func take_pickup(index: int) -> void:
	if get_type() == "collect" and not taken.has(index):
		taken[index] = true
		advance()


## The race clock starts at the first checkpoint. Too late means starting that race again.
func pass_checkpoint() -> void:
	if progress == 0.0:
		race_seconds = float(get_step()["seconds"])
	advance()


func tick(delta: float) -> void:
	if is_finite(mission_seconds):
		mission_seconds -= delta
		if mission_seconds <= 0.0:
			failed.emit("MISSION_TOO_LATE")
			return
	if is_finite(race_seconds):
		race_seconds -= delta
		if race_seconds <= 0.0:
			race_seconds = INF
			progress = 0.0
			progress_changed.emit()
			EventBus.message_requested.emit(TranslationServer.translate("RACE_AGAIN"))
