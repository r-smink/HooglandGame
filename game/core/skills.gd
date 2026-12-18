class_name Skills
extends RefCounted
## Levels of the activities: fitness, shooting and fishing. Experience is kept in GameState.extra["skills"].
## Level 1 is the start. Level n needs step * n * (n - 1) / 2 experience, see core/data/skills.json.
## That file also says what a level gives: "perk" is a line for every level, "perks" a line for one level,
## "unlocks" the level from which something is allowed, and "hint" how the experience is earned.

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


## Translation key of how the experience is earned, or "".
static func get_hint_key(skill: StringName) -> String:
	return str(_get_skill(skill).get("hint", ""))


## Translation key of what every new level gives, or "".
static func get_perk_key(skill: StringName) -> String:
	return str(_get_skill(skill).get("perk", ""))


## Translation key of what only this level gives, or "".
static func get_level_perk_key(skill: StringName, level: int) -> String:
	return str((_get_skill(skill).get("perks", {}) as Dictionary).get(str(level), ""))


## The levels that give something of their own, lowest first.
static func get_perk_levels(skill: StringName) -> Array[int]:
	var result: Array[int] = []
	for level: String in _get_skill(skill).get("perks", {}):
		result.append(int(level))
	result.sort()
	return result


## Translation keys of everything that reaching a level gives. Empty for level 1 and above the highest.
static func get_perk_keys(skill: StringName, level: int) -> PackedStringArray:
	var result := PackedStringArray()
	if level < 2 or level > get_max_level():
		return result
	for key: String in [get_perk_key(skill), get_level_perk_key(skill, level)]:
		if not key.is_empty():
			result.append(key)
	return result


## The level from which something is allowed, for example &"scope" of shooting. 1 when nothing is said about it.
static func get_unlock_level(skill: StringName, unlock: StringName) -> int:
	return int((_get_skill(skill).get("unlocks", {}) as Dictionary).get(String(unlock), 1))


static func is_unlocked(skill: StringName, unlock: StringName) -> bool:
	return get_level(skill) >= get_unlock_level(skill, unlock)


static func _get_skill(skill: StringName) -> Dictionary:
	return _get_skills().get(String(skill), {})


static func _get_skills() -> Dictionary:
	_load()
	return _data.get("skills", {})


static func _load() -> void:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
