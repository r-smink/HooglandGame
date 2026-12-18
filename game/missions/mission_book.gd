class_name MissionBook
extends RefCounted
## Loads all missions from missions/data and knows which ones can be started.

const FOLDER: String = "res://missions/data"
const STEP_FIELDS: Dictionary[String, Array] = {
	"goto": ["at"], "talk": ["person"], "collect": ["item", "at"], "deliver": ["item", "at"],
	"work": ["at", "seconds"], "event": ["event"], "pay": ["euros"], "race": ["points", "seconds"],
	"call": ["person", "lines"],
}
const EVENTS: Array[String] = [
	"cow_milked", "grass_mown", "crop_harvested", "sold", "bought", "fuel_bought", "vehicle_entered", "home_entered",
	"rat_shot", "fish_caught", "worms_dug", "minigame_won", "kenn_escorted",
]
const SPAWN_KINDS: Array[String] = ["can", "rat"]
## Parts of a mission that can be different for a hero who would otherwise give it to himself.
const OWN_FIELDS: Array[String] = ["start", "summary", "intro", "outro", "steps"]
## Parts of a repeatable mission that can be different from the second time on.
const AGAIN_FIELDS: Array[String] = ["summary", "intro", "outro", "steps", "reward", "seconds"]
## The game day on which a repeatable mission was last finished, in GameState.extra.
const DAYS_KEY: String = "mission_days"
const VEHICLES: Array[String] = ["", "any", "foot", "car", "tractor", "scooter"]
## A step can be different for one hero: {"if_hero": {"colin": {"person": "jorrit", "text": "...", "lines": [...]}}}.
## A call step needs it when the friend to call can be the hero, because nobody calls himself.
const IF_HERO: String = "if_hero"
## The tag of the message that announces a mission, see get_message_tag().
const MESSAGE_TAG: String = "mission_"

static var _people: Dictionary[StringName, Dictionary] = {}

## Missions per chain, in playing order.
var chains: Dictionary[String, Array] = {}
var by_id: Dictionary[StringName, Dictionary] = {}


static func load_all(folder: String = FOLDER) -> MissionBook:
	var book := MissionBook.new()
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".json"):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(file)))
			if data is Dictionary:
				var content: Dictionary = data
				book.add(content.get("missions", []))
			else:
				push_error("Broken mission file: " + file)
	return book


func add(missions: Array) -> void:
	for mission: Dictionary in missions:
		var chain: String = mission.get("chain", "")
		if not chains.has(chain):
			chains[chain] = []
		chains[chain].append(mission)
		by_id[StringName(str(mission.get("id", "")))] = mission
		chains[chain].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])


## Gives the hero the own version of every mission that he would otherwise ask for himself.
func use_own_versions(hero: StringName) -> void:
	for id in by_id:
		var mission := by_id[id]
		if mission.has("own") and StringName(str(mission["start"].get("person", ""))) == hero:
			mission.merge(mission["own"], true)
			mission.erase("own")
			mission["is_own"] = true
		_use_hero_steps(mission, hero)
		_use_hero_message(mission, hero)


## Gives every step the version for this hero, when it has one.
static func _use_hero_steps(mission: Dictionary, hero: StringName) -> void:
	var versions: Array = [mission, mission.get("again", {})]
	for version: Dictionary in versions:
		for step: Dictionary in version.get("steps", []):
			var changes: Dictionary = step.get(IF_HERO, {})
			if changes.has(String(hero)):
				step.merge(changes[String(hero)], true)
			step.erase(IF_HERO)


## Nobody sends a message to himself: somebody else writes when the sender is the hero.
static func _use_hero_message(mission: Dictionary, hero: StringName) -> void:
	var message: Dictionary = mission.get("start", {}).get("message", {})
	if StringName(str(message.get("from", ""))) != hero or not message.has("from_if_hero"):
		return
	message["from"] = message["from_if_hero"]
	message["text"] = message.get("text_if_hero", message["text"])


## The message that announces a mission: {"from", "text"}, empty when it starts without one.
static func get_message(mission: Dictionary) -> Dictionary:
	return mission.get("start", {}).get("message", {})


## The tag of that message on the phone, so it arrives once.
static func get_message_tag(mission: Dictionary) -> String:
	return MESSAGE_TAG + str(mission.get("id", ""))


static func is_own(mission: Dictionary) -> bool:
	return mission.get("is_own", false)


static func is_repeatable(mission: Dictionary) -> bool:
	return mission.get("repeat", false)


## The mission as it is played now: a repeatable mission can have another version from the second time on.
static func get_version(mission: Dictionary) -> Dictionary:
	if not mission.has("again") or not GameState.is_finished(StringName(str(mission["id"]))):
		return mission
	var version := mission.merged(mission["again"], true)
	version.erase("again")
	version.erase("first_reward")
	return version


## What finishing pays now: "first_reward" the first time, when the mission has one.
static func get_reward(mission: Dictionary) -> Dictionary:
	if mission.has("first_reward") and not GameState.is_finished(StringName(str(mission["id"]))):
		return mission["first_reward"]
	return mission["reward"]


## A repeatable mission can be played once per game day.
static func can_repeat_today(mission: Dictionary) -> bool:
	var days: Dictionary = GameState.extra.get(DAYS_KEY, {})
	return is_repeatable(mission) and int(days.get(str(mission["id"]), 0)) != DayNight.get_day()


static func note_finished(mission: Dictionary) -> void:
	if is_repeatable(mission):
		var days: Dictionary = GameState.extra.get_or_add(DAYS_KEY, {})
		days[str(mission["id"])] = DayNight.get_day()


## The next mission of every chain whose requirements are met. Chains are played one by one.
## A finished repeatable mission is offered again the next day, in its version for that time.
func get_available() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for chain in chains:
		for mission: Dictionary in chains[chain]:
			if GameState.is_finished(StringName(str(mission["id"]))):
				if can_repeat_today(mission) and _meets_requirements(mission):
					result.append(get_version(mission))
				continue
			if _meets_requirements(mission):
				result.append(mission)
			break
	return result


func _meets_requirements(mission: Dictionary) -> bool:
	for id: String in mission.get("requires", []):
		if not GameState.is_finished(StringName(id)):
			return false
	for flag: String in mission.get("requires_flags", []):
		if not GameState.has_flag(StringName(flag)):
			return false
	return true


## Returns a readable list of mistakes in a mission, empty when it is fine.
static func find_mistakes(mission: Dictionary) -> PackedStringArray:
	var mistakes := PackedStringArray()
	var id := str(mission.get("id", "?"))
	for field: String in ["id", "chain", "order", "title", "summary", "start", "reward", "intro", "outro", "steps"]:
		if not mission.has(field):
			mistakes.append("%s: missing %s" % [id, field])
	if not mistakes.is_empty():
		return mistakes
	var start: Dictionary = mission["start"]
	if not start.has("person") and not start.has("at"):
		mistakes.append(id + ": start needs person or at")
	if start.has("at"):
		_check_point(start["at"], id + ": start", mistakes)
	if start.has("message"):
		_check_message(start["message"], id + ": start message", mistakes)
	for line: Dictionary in mission["intro"] + mission["outro"]:
		_check_line(line, id, mistakes)
	var steps: Array = mission["steps"]
	if steps.is_empty():
		mistakes.append(id + ": no steps")
	for index in steps.size():
		var step: Dictionary = steps[index]
		_check_step(step, "%s step %d" % [id, index + 1], mistakes)
	if mission.has("own"):
		_check_own(mission, mistakes)
	for reward: Variant in [mission["reward"], mission.get("first_reward", {})]:
		if not reward is Dictionary:
			mistakes.append(id + ": a reward is a dictionary")
	if (mission.has("again") or mission.has("first_reward")) and not is_repeatable(mission):
		mistakes.append(id + ": only a repeatable mission has again or first_reward")
	if mission.has("again"):
		_check_again(mission, mistakes)
	return mistakes


static func _check_again(mission: Dictionary, mistakes: PackedStringArray) -> void:
	var again: Dictionary = mission["again"]
	var label := str(mission["id"]) + " again"
	for field: String in again:
		if not AGAIN_FIELDS.has(field):
			mistakes.append("%s: cannot replace %s" % [label, field])
	var version := mission.merged(again, true)
	version.erase("again")
	version.erase("first_reward")
	version.erase("own")
	version["id"] = label
	mistakes.append_array(find_mistakes(version))


static func _check_own(mission: Dictionary, mistakes: PackedStringArray) -> void:
	var own: Dictionary = mission["own"]
	var label := str(mission["id"]) + " own"
	var giver := str(mission["start"].get("person", ""))
	for field: String in own:
		if not OWN_FIELDS.has(field):
			mistakes.append("%s: cannot replace %s" % [label, field])
	if giver.is_empty():
		mistakes.append(label + ": the mission has no giver")
	var version := mission.duplicate()
	version.erase("own")
	version.merge(own, true)
	version["id"] = label
	# Nobody can talk to himself.
	if str(version["start"].get("person", "")) == giver:
		mistakes.append(label + ": starts with the hero himself")
	for step: Dictionary in version["steps"]:
		if str(step.get("person", "")) == giver:
			mistakes.append(label + ": has to talk to the hero himself")
	mistakes.append_array(find_mistakes(version))


## A message that announces a mission comes from somebody who exists, and never from the hero himself.
static func _check_message(message: Variant, label: String, mistakes: PackedStringArray) -> void:
	if not message is Dictionary or str(message.get("from", "")).is_empty() or str(message.get("text", "")).is_empty():
		mistakes.append(label + ": needs from and text")
		return
	var from := str(message["from"])
	if not _is_person(from):
		mistakes.append("%s: unknown person '%s'" % [label, from])
	elif _is_playable(from):
		var other := str(message.get("from_if_hero", ""))
		if not _is_person(other) or other == from:
			mistakes.append("%s: %s can be the hero, from_if_hero names somebody else" % [label, from])
	elif message.has("from_if_hero") or message.has("text_if_hero"):
		mistakes.append("%s: %s is never the hero" % [label, from])


## The other versions of a step, and what only a call step has. A version for one hero has no versions itself.
static func _check_call(step: Dictionary, label: String, mistakes: PackedStringArray, is_version: bool) -> void:
	var type := str(step.get("type", ""))
	var changes: Variant = step.get(IF_HERO, {})
	if not changes is Dictionary:
		mistakes.append(label + ": if_hero is a dictionary of heroes")
		return
	for hero: String in changes:
		var change: Variant = changes[hero]
		var hero_label := "%s if_hero %s" % [label, hero]
		if not _is_playable(hero) or not change is Dictionary or change.is_empty():
			mistakes.append(hero_label + ": needs a hero and what is different")
			continue
		if change.has("type") or change.has(IF_HERO):
			mistakes.append(hero_label + ": cannot replace the type")
			continue
		var version := step.merged(change, true)
		version.erase(IF_HERO)
		_check_step(version, hero_label, mistakes, true)
		if type == "call" and str(version.get("person", "")) == hero:
			mistakes.append(hero_label + ": has to call the hero himself")
	if step.has("meet") and type != "call":
		mistakes.append(label + ": only a call step has meet")
	if type != "call":
		return
	var person := str(step["person"])
	if not _is_person(person):
		mistakes.append("%s: unknown person '%s'" % [label, person])
	elif _is_playable(person) and not is_version and not changes.has(person):
		mistakes.append("%s: %s can be the hero, if_hero needs somebody else to call" % [label, person])
	if (step["lines"] as Array).is_empty():
		mistakes.append(label + ": a call needs lines")
	if step.has("meet"):
		_check_point(step["meet"], label + " meet", mistakes)


static func _is_person(id: String) -> bool:
	if _people.is_empty():
		_people = PeopleManager.load_people()
	return _people.has(StringName(id))


static func _is_playable(id: String) -> bool:
	return _is_person(id) and bool(_people[StringName(id)].get("playable", false))


static func _check_step(step: Dictionary, label: String, mistakes: PackedStringArray, is_version: bool = false) -> void:
	var type := str(step.get("type", ""))
	if not STEP_FIELDS.has(type):
		mistakes.append("%s: unknown type '%s'" % [label, type])
		return
	if str(step.get("text", "")).is_empty():
		mistakes.append(label + ": missing text")
	for field: String in STEP_FIELDS[type]:
		if not step.has(field):
			mistakes.append("%s: %s needs %s" % [label, type, field])
			return
	if type == "event" and not EVENTS.has(str(step["event"])):
		mistakes.append("%s: unknown event '%s'" % [label, step["event"]])
	if not VEHICLES.has(str(step.get("vehicle", ""))):
		mistakes.append("%s: unknown vehicle '%s'" % [label, step["vehicle"]])
	var points: Array = []
	if type == "race":
		points = step["points"]
	elif type == "collect":
		# One point, or a list of points.
		var spots: Variant = step["at"]
		points = spots if spots is Array and not spots.is_empty() and not (spots[0] is float or spots[0] is int) else [spots]
	elif step.has("at"):
		points = [step["at"]]
	for point: Variant in points:
		_check_point(point, label, mistakes)
	if step.has("spawn"):
		_check_spawn(step["spawn"], label, mistakes)
	for field: String in ["give", "gift", "take"]:
		if not step.has(field):
			continue
		var goods: Variant = step[field]
		if not goods is Dictionary or goods.is_empty() or goods.values().any(func(count: Variant) -> bool:
				return not (count is float or count is int) or count <= 0):
			mistakes.append("%s: %s needs items with a count" % [label, field])
	if step.has("take") and type != "talk":
		mistakes.append(label + ": only a talk step can take items")
	if step.has("tally") and type != "event":
		mistakes.append(label + ": only an event step has a tally")
	for line: Dictionary in step.get("lines", []):
		_check_line(line, label, mistakes)
	_check_call(step, label, mistakes, is_version)


static func _check_spawn(spawn: Dictionary, label: String, mistakes: PackedStringArray) -> void:
	if str(spawn.get("kind", "")) not in SPAWN_KINDS:
		mistakes.append("%s: unknown spawn kind '%s'" % [label, spawn.get("kind", "")])
	if not spawn.has("at") or spawn.get("points", []).is_empty():
		mistakes.append(label + ": spawn needs at and points")
		return
	for point: Variant in [spawn["at"]] + spawn["points"]:
		_check_point(point, label + " spawn", mistakes)


static func _check_point(point: Variant, label: String, mistakes: PackedStringArray) -> void:
	# Spots inside homes are registered when the homes are built.
	if point is String and str(point).begins_with("home_"):
		return
	if not WorldPoints.resolve(point).origin.is_finite():
		mistakes.append("%s: unknown point %s" % [label, point])


static func _check_line(line: Dictionary, label: String, mistakes: PackedStringArray) -> void:
	if not line.has("who") or not line.has("text"):
		mistakes.append(label + ": a line needs who and text")
