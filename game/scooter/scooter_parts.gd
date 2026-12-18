class_name ScooterParts
extends Node
## The broken scooter of Ali and its five parts. Knows which parts are fitted (flags scooter_part_<n>), what the
## checklist on the scooter says, and who helps with it: Colin, or Roy when Colin is the hero. The last mission
## (tuning) has no message: calling the helper with the phone starts it. A part of GameParts.
## Texts and the list of parts are in FILE.

const FILE: String = "res://scooter/data/scooter_parts.json"
## The broken scooter stands at home (reward of story_toetje).
const WRECK_FLAG: StringName = &"scooter_wreck"
## The working scooter, as before. Old saves have only this one.
const FLAG: StringName = &"scooter"
const PART_FLAG_PREFIX: String = "scooter_part_"
## Runtime point of the scooter in the garden of the hero, and the spot where the helper waits beside it.
const POINT: StringName = &"hero_scooter"
const HELPER_POINT: StringName = &"scooter_helper"

static var _data: Dictionary = {}

var missions: Missions = null
var _handler: Callable = Callable()


## The file with the parts and the checklist. Read once.
static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a scooter parts file: " + FILE)
	return _data


## The parts in fitting order: [{"item", "name"}].
static func get_parts() -> Array:
	return get_data().get("parts", [])


static func get_part_count() -> int:
	return get_parts().size()


## The flag of part number `number`, counted from 1.
static func get_part_flag(number: int) -> StringName:
	return StringName(PART_FLAG_PREFIX + str(number))


static func is_fitted(number: int) -> bool:
	return GameState.has_flag(get_part_flag(number))


static func count_fitted() -> int:
	var count := 0
	for number in range(1, get_part_count() + 1):
		if is_fitted(number):
			count += 1
	return count


static func are_all_fitted() -> bool:
	return count_fitted() == get_part_count()


## The broken scooter stands at home. An old save with the working scooter never sees it.
static func has_wreck() -> bool:
	return GameState.has_flag(WRECK_FLAG) and not GameState.has_flag(FLAG)


## The working scooter is the tuned 180cc one when it came from the wreck.
static func is_tuned() -> bool:
	return GameState.has_flag(FLAG) and GameState.has_flag(WRECK_FLAG)


## Who finds the parts and tunes the scooter: Colin, or somebody else when Colin is the hero.
static func get_helper(hero: StringName) -> StringName:
	var others: Dictionary = get_data().get("helper_if_hero", {})
	if others.has(String(hero)):
		return StringName(str(others[String(hero)]))
	return StringName(str(get_data().get("helper", "colin")))


static func get_tune_mission() -> StringName:
	return StringName(str(get_data().get("tune_mission", "scooter_06")))


## What the checklist on the scooter says, as lines for Missions.say_lines(): every part fitted or missing, then a hint.
static func get_checklist_lines() -> Array[Dictionary]:
	var texts: Dictionary = get_data().get("checklist", {})
	var who := str(texts.get("who", "Checklist"))
	var list := PackedStringArray([str(texts.get("title", ""))])
	var parts := get_parts()
	for index in parts.size():
		var key := "fitted" if is_fitted(index + 1) else "missing"
		list.append(str(texts.get(key, "%s")) % str((parts[index] as Dictionary).get("name", "")))
	var lines: Array[Dictionary] = [{"who": who, "text": "\n".join(list)}]
	var hint := "needs_tuning" if are_all_fitted() else "not_running"
	lines.append({"who": who, "text": str(texts.get(hint, ""))})
	return lines


# --- Part of the game -------------------------------------------------------------------------

func setup(parts: GameParts) -> void:
	missions = parts.missions


func _ready() -> void:
	_handler = take_call
	PhoneCalls.handlers.append(_handler)


func _exit_tree() -> void:
	PhoneCalls.handlers.erase(_handler)
	_handler = Callable()


## True when calling this person starts the tuning: no mission runs, the tuning can be played and the person is
## the helper of this hero.
func can_start_by_call(person: StringName) -> bool:
	if missions == null or not is_instance_valid(missions) or missions.run != null or missions.book == null:
		return false
	if person != get_helper(Cast.get_hero()):
		return false
	return not _get_available_tuning().is_empty()


## A handler of PhoneCalls. Starts the tuning when the helper is called for it, and answers the call at once.
func take_call(person: StringName) -> bool:
	if not can_start_by_call(person):
		return false
	missions.start_mission(_get_available_tuning())
	return missions.answer_call(person)


func _get_available_tuning() -> Dictionary:
	var id := String(get_tune_mission())
	for mission in missions.book.get_available():
		if str(mission["id"]) == id:
			return mission
	return {}
