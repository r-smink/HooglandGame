class_name Skills
extends RefCounted
## Levels of the activities: fitness, shooting and fishing. Experience is kept in GameState.extra["skills"].
## Level 1 is the start. Level n needs step * n * (n - 1) / 2 experience, see core/data/skills.json.

const FILE: String = "res://core/data/skills.json"
const KEY: String = "skills"
const FITNESS: StringName = &"fitness"
const SHOOTING: StringName = &"shooting"
const FISHING: StringName = &"fishing"

static var _data: Dictionary = {}


static func get_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _get_skills():
		result.append(StringName(id))
	return result


static func get_max_level() -> int:
	_load()
	return int(_data.get("max_level", 10))


## Translation key of the name of a skill.
static func get_name_key(skill: StringName) -> String:
	return str((_get_skills().get(String(skill), {}) as Dictionary).get("name", String(skill)))


static func get_xp(skill: StringName) -> float:
	var stored: Dictionary = GameState.extra.get(KEY, {})
	return float(stored.get(String(skill), 0.0))


static func get_level(skill: StringName) -> int:
	return get_level_at(skill, get_xp(skill))


static func get_level_at(skill: StringName, xp: float) -> int:
	var level := 1
	while level < get_max_level() and xp >= get_xp_for(skill, level + 1):
		level += 1
	return level


## Experience needed in total to reach a level.
static func get_xp_for(skill: StringName, level: int) -> float:
	var step := float((_get_skills().get(String(skill), {}) as Dictionary).get("step", 100.0))
	return step * level * (level - 1) / 2.0


## Share of the way to the next level, 0.0 to 1.0. 1.0 at the highest level.
static func get_progress(skill: StringName) -> float:
	var level := get_level(skill)
	if level >= get_max_level():
		return 1.0
	var from := get_xp_for(skill, level)
	return clampf((get_xp(skill) - from) / (get_xp_for(skill, level + 1) - from), 0.0, 1.0)


## Adds experience. Returns true when a level was gained, and tells everybody through the event bus.
static func add_xp(skill: StringName, amount: float) -> bool:
	if amount <= 0.0 or not _get_skills().has(String(skill)):
		return false
	var before := get_level(skill)
	var stored: Dictionary = GameState.extra.get(KEY, {})
	stored[String(skill)] = get_xp(skill) + amount
	GameState.extra[KEY] = stored
	var level := get_level(skill)
	if level != before:
		EventBus.skill_changed.emit(skill, level)
	return level != before


static func _get_skills() -> Dictionary:
	_load()
	return _data.get("skills", {})


static func _load() -> void:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
