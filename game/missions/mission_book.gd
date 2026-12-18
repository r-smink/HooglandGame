class_name MissionBook
extends RefCounted
## Loads all missions from missions/data and knows which ones can be started.

const FOLDER: String = "res://missions/data"
const STEP_FIELDS: Dictionary[String, Array] = {
	"goto": ["at"], "talk": ["person"], "collect": ["item", "at"], "deliver": ["item", "at"],
	"work": ["at", "seconds"], "event": ["event"], "pay": ["euros"], "race": ["points", "seconds"],
}
const EVENTS: Array[String] = [
	"cow_milked", "grass_mown", "crop_harvested", "sold", "bought", "fuel_bought", "vehicle_entered", "home_entered",
	"rat_shot",
]
const SPAWN_KINDS: Array[String] = ["can", "rat"]
## Parts of a mission that can be different for a hero who would otherwise give it to himself.
const OWN_FIELDS: Array[String] = ["start", "summary", "intro", "outro", "steps"]
const VEHICLES: Array[String] = ["", "any", "foot", "car", "tractor", "scooter"]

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


static func is_own(mission: Dictionary) -> bool:
	return mission.get("is_own", false)


## The next mission of every chain whose requirements are met. Chains are played one by one.
func get_available() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for chain in chains:
		for mission: Dictionary in chains[chain]:
			if GameState.is_finished(StringName(str(mission["id"]))):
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
	return mistakes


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


static func _check_step(step: Dictionary, label: String, mistakes: PackedStringArray) -> void:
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
	if step.has("give"):
		var goods: Variant = step["give"]
		if not goods is Dictionary or goods.is_empty() or goods.values().any(func(count: Variant) -> bool:
				return not (count is float or count is int) or count <= 0):
			mistakes.append(label + ": give needs items with a count")
	for line: Dictionary in step.get("lines", []):
		_check_line(line, label, mistakes)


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
