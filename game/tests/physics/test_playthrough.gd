extends GutTest
## A robot plays every mission in the real main scene, from the first to the last.
## It jumps to the goals and fakes farm work and shopping, the mission system itself is real.

const MAX_FRAMES_PER_STEP: int = 4000
const WORK_STEP_SECONDS: float = 0.5
## Besides every mission that starts with the hero or has the hero in it.
const ALWAYS_PLAYED: Array[StringName] = [&"story_01", &"tolsma_04"]

var _main: Node = null
var _player: Player = null
var _missions: Missions = null
var _shown: Array[PackedStringArray] = []
## A vehicle that stands in for a kind that the scene does not have, and its real data.
var _stand_in: RaycastVehicle = null
var _stand_in_data: VehicleData = null


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.action_release("interact")
	_leave_vehicle()
	get_tree().paused = false
	GameState.reset()


func test_all_missions_can_be_finished() -> void:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return
	await _start_main()
	var total := _missions.book.by_id.size()
	var finished := 0
	var order: Array[String] = []
	while finished < total:
		var available := _missions.book.get_available()
		if available.is_empty():
			fail_test("No mission available after %d" % finished)
			return
		for mission in available:
			# A repeatable mission comes back when the night passes during the test: once is enough here.
			if GameState.is_finished(StringName(str(mission["id"]))):
				continue
			order.append(str(mission["id"]))
			if str(mission["id"]) != "rats_01":
				assert_eq(GameState.count_item(&"air_rifle") > 0.0, GameState.is_finished(&"rats_01"),
						"%s: the air rifle belongs to who finished the rats mission" % mission["id"])
			if not await _play(mission):
				return
			finished += 1
	assert_eq(GameState.finished_missions.size(), total)
	assert_true(GameState.has_flag(&"red_diesel"))
	assert_eq(order.slice(0, 5), ["story_01", "story_bike", "story_toetje", "rats_01", "story_02"] as Array[String],
			"Teun, the bike, the scooter, the rats, and then the farm")
	assert_eq(GameState.count_item(&"air_rifle"), 1.0)
	assert_gt(GameState.count_item(&"pellets"), 0.0)
	if not await _play_again():
		return
	gut.p("Finished %d missions, %.2f euros left" % [finished, GameState.get_euros()])


## The owner of Happy Garden wants carp again the next day, and pays per kilo.
func _play_again() -> bool:
	assert_eq(GameState.count_item(&"fishing_rod"), 1.0, "The rod is a gift of the first time")
	assert_eq(GameState.count_item(&"spade"), 1.0)
	assert_true(GameState.has_flag(&"fishing"))
	assert_eq(GameState.count_item(&"carp"), 0.0, "The carp went to the restaurant")
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	var again := _missions.book.get_available().filter(func(mission: Dictionary) -> bool:
		return MissionBook.is_repeatable(mission))
	assert_eq(again.map(func(mission: Dictionary) -> String: return mission["id"]), ["fishing_01"])
	if again.is_empty():
		return false
	var euros := GameState.get_euros()
	if not await _play(again[0]):
		return false
	# Three carp of two kilos, see _do_event().
	assert_almost_eq(GameState.get_euros(), euros + 15.0 + 6.0 * 5.0, 0.001)
	assert_false(_missions.book.get_available().any(MissionBook.is_repeatable), "Once per day")
	return true


func _start_main() -> void:
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	_player = _main.get_node("%Player")
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	_missions = _main.get("_missions")
	# Side activities that answer a talk first (chess, the salmon evening) would stop the robot. A player talks again.
	_missions.talk_handlers.clear()
	# The robot jumps around and takes cars: Robert looks the other way.
	var police := _main.get_node_or_null("Police") as Police
	if police != null:
		police.is_excused = func(_kind: StringName) -> bool: return true
	assert_not_null(_missions)
	_main.set_physics_process(false)
	_player.process_mode = Node.PROCESS_MODE_DISABLED


func test_missions_as_jorrit() -> void:
	await _play_as(&"jorrit")


func test_missions_as_kenn() -> void:
	await _play_as(&"kenn")


func test_missions_as_roy() -> void:
	await _play_as(&"roy")


## Plays the missions that have the hero in them, with Henk in that place, and checks every name on screen.
func _play_as(hero: StringName) -> void:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return
	GameState.hero = hero
	await _start_main()
	var people := _missions.people
	var names := people.get_hero_names()
	assert_false(names.has("Boone") or names.has("Henk"), "The hero has an own name")
	assert_eq(people.get_display_name(hero), "Henk")
	var home := _missions.homes.get_entrance(StringName(str(people.get_person(hero)["household"])))
	var at := people.get_person_position(hero)
	assert_lt(Vector2(at.x - home.x, at.z - home.z).length(), 20.0, "Henk is at the home of the hero")
	_missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void:
		_shown.append(PackedStringArray([who, text])))
	var played := 0
	var started_by_talking := 0
	for id in _missions.book.by_id:
		var mission := _missions.book.by_id[id]
		if id not in ALWAYS_PLAYED and not _has_hero(mission, hero, names):
			continue
		_check_label(str(mission["title"]), _missions.get_text(str(mission["title"]), mission), names)
		_check_label(str(mission["summary"]), _missions.get_text(str(mission["summary"]), mission), names)
		_shown.clear()
		for earlier: String in mission.get("requires", []):
			GameState.finished_missions[StringName(earlier)] = true
		# The giver is Henk now, talking to him still starts the missions of the hero.
		var is_next := _missions.book.get_available().has(mission)
		var start: Dictionary = _get_version(mission)["start"]
		started_by_talking += int(is_next and StringName(str(start.get("person", ""))) == hero)
		if not await _play(mission, not is_next):
			return
		if _is_own(mission):
			_check_own_dialogue(mission)
		else:
			_check_dialogue(mission, hero, names)
		played += 1
	assert_gt(played, 5)
	assert_gt(started_by_talking, 0, "Henk gives a mission in the place of the hero")
	gut.p("Played %d missions as %s" % [played, names[0]])


## Missions with "own" are told in another way when the hero is the one who normally gives them.
func _is_own(mission: Dictionary) -> bool:
	return Cast.is_swapped() and mission.has("own") \
			and StringName(str(mission["start"].get("person", ""))) == GameState.hero


## The mission as this hero plays it.
func _get_version(mission: Dictionary) -> Dictionary:
	return mission.merged(mission["own"], true) if _is_own(mission) else mission


## Henk does not stand in for the hero in these, and "Boone" is never on screen.
func _check_own_dialogue(mission: Dictionary) -> void:
	assert_eq(_shown.size(), _get_lines(_get_version(mission)).size(), "%s: all lines are shown" % mission["id"])
	for line in _shown:
		assert_ne(line[0], "Boone", str(mission["id"]))
		assert_eq(_count(line[1], ["Boone"]), 0, line[1])


func _has_hero(mission: Dictionary, hero: StringName, names: PackedStringArray) -> bool:
	if StringName(str(mission["start"].get("person", ""))) == hero:
		return true
	for step: Dictionary in mission["steps"]:
		if StringName(str(step.get("person", ""))) == hero or _count(str(step["text"]), names) > 0:
			return true
	return _get_lines(mission).any(func(line: Dictionary) -> bool:
		return StringName(str(line["who"])) == hero or _count(str(line["text"]), names) > 0)


## All dialogue of a mission, in the order in which it is shown.
func _get_lines(mission: Dictionary) -> Array:
	var lines: Array = mission["intro"].duplicate()
	for step: Dictionary in mission["steps"]:
		lines.append_array(step.get("lines", []))
	return lines + mission["outro"]


func _check_dialogue(mission: Dictionary, hero: StringName, names: PackedStringArray) -> void:
	var lines := _get_lines(mission)
	assert_eq(_shown.size(), lines.size(), "%s: all lines are shown" % mission["id"])
	for index in mini(_shown.size(), lines.size()):
		var who := str(lines[index]["who"])
		if who == "boone":
			assert_eq(_shown[index][0], names[0], str(mission["id"]))
		elif StringName(who) == hero:
			assert_eq(_shown[index][0], "Henk", str(mission["id"]))
		_check_label(str(lines[index]["text"]), _shown[index][1], names)


## Where the data says Boone the screen says the hero, where it says the hero the screen says Henk, and Henk in the
## data stays Henk. "Boone" is never on screen.
func _check_label(source: String, shown: String, names: PackedStringArray) -> void:
	var henk := _count(source, names) + _count(source, ["Henk", "Henkie"])
	if _count(shown, names) != _count(source, ["Boone"]) or _count(shown, ["Henk", "Henkie"]) != henk \
			or _count(shown, ["Boone"]) > 0:
		fail_test("Wrong names in '%s', from '%s'" % [shown, source])


## Splits into words without the code under test.
func _count(text: String, names: PackedStringArray) -> int:
	var found := 0
	for word in text.replace("-", " ").split(" ", false):
		var plain := ""
		for character in word:
			if character.to_lower() != character.to_upper():
				plain += character
		for person_name in names:
			if plain == person_name or plain == person_name + "s" or plain == person_name + "dag":
				found += 1
	return found


func _play(mission: Dictionary, skips_order: bool = false) -> bool:
	var id := str(mission["id"])
	_leave_vehicle()
	var start: Dictionary = _get_version(mission)["start"]
	if start.has("person"):
		var at := _missions.people.get_person_position(StringName(str(start["person"])))
		if not at.is_finite():
			fail_test(id + ": giver has no position")
			return false
		_player.global_position = at
		if skips_order or _get_offered_by(str(start["person"])) != mission:
			_missions.start_mission(mission)
		else:
			EventBus.person_talked.emit(StringName(str(start["person"])))
	else:
		_missions.start_mission(mission)
	if _missions.run == null or str(_missions.run.mission["id"]) != id:
		fail_test("%s: did not start, but %s" % [id, _missions.run.mission["id"] if _missions.run != null else "nothing"])
		return false
	var run := _missions.run
	var frames := 0
	var last_step := -1
	while _missions.run == run:
		if run.step_index != last_step:
			last_step = run.step_index
			frames = 0
		frames += 1
		if frames > MAX_FRAMES_PER_STEP:
			fail_test("%s: stuck in step %d %s, goal %s, player %s" % [
				id, run.step_index + 1, run.get_step(), _missions.call("_get_goal_at"), _player.global_position])
			return false
		_missions.hud.dialogue.set("_seconds_left", 0.0)
		if not _missions.get("_is_talking"):
			_do_step(run, id)
			if Cast.is_swapped() and not _is_own(mission) and _missions.run == run and not run.get_step().is_empty():
				var goal_text: String = _missions.call("_get_goal_text")
				_check_label(str(run.get_step()["text"]), goal_text, _missions.people.get_hero_names())
		await get_tree().process_frame
	Input.action_release("interact")
	if not GameState.is_finished(StringName(id)):
		fail_test(id + ": failed")
		return false
	return true


## Somebody with more than one mission gives the first one.
func _get_offered_by(person: String) -> Dictionary:
	for mission in _missions.book.get_available():
		var start: Dictionary = _get_version(mission)["start"]
		if str(start.get("person", "")) == person:
			return mission
	return {}


func _do_step(run: MissionRun, id: String) -> void:
	var step := run.get_step()
	if step.is_empty():
		return
	Input.action_release("interact")
	# The player stands still for the robot, so nothing brings the energy back.
	_player.stamina.refill()
	_use_vehicle(str(step.get("vehicle", "any")))
	var goal: Vector3 = _missions.call("_get_goal_at")
	if run.get_type() == "talk" and not _missions.people.get_person_position(StringName(str(step["person"]))).is_finite():
		fail_test("%s: nobody knows where %s is" % [id, step["person"]])
	if goal.is_finite():
		_player.global_position = goal
	elif run.get_type() not in ["pay", "event", "call"]:
		# An event can happen anywhere, the robot fakes it.
		fail_test("%s: no goal position for step %s" % [id, step])
	match run.get_type():
		"talk":
			EventBus.person_talked.emit(StringName(str(step["person"])))
		"call":
			PhoneCalls.call_person(StringName(str(step["person"])), null)
		"work":
			Input.action_press("interact")
			# The real check, with a bigger step to save time.
			_missions.call("_check_step", WORK_STEP_SECONDS)
		"pay":
			if not GameState.can_pay(float(step["euros"])):
				fail_test("%s: cannot pay %s" % [id, step["euros"]])
				GameState.earn(float(step["euros"]))
		"event":
			_do_event(step)


func _do_event(step: Dictionary) -> void:
	var event := str(step["event"])
	var data: Dictionary = {"liters": 25.0, "m2": 50.0, "kg": 50.0, "count": 1.0, "euros": 1.0, "kilos": 2.0}
	var wanted: Dictionary = step.get("match", {})
	data.merge(wanted, true)
	match event:
		"cow_milked":
			GameState.add_item(&"milk", 25.0)
		"grass_mown":
			GameState.add_item(&"grass", 50.0)
		"crop_harvested":
			GameState.add_item(StringName(str(wanted.get("crop", "maize"))), 50.0)
		"bought":
			if wanted.has("item"):
				GameState.add_item(StringName(str(wanted["item"])))
		"fuel_bought":
			if wanted.get("vehicle", "") == "jerrycan":
				GameState.add_item(&"diesel_can")
		"fish_caught":
			GameState.add_item(StringName(str(wanted.get("fish", "carp"))))
	EventBus.game_event.emit(StringName(event), data)


func _use_vehicle(type: String) -> void:
	_leave_vehicle()
	if type == "car" or type == "tractor":
		_player.vehicle = _main.get_node("%Tractor" if type == "tractor" else "%Hatchback")
	elif type not in ["", "any", "foot"]:
		_player.vehicle = _find_vehicle(_main, StringName(type))
		if _player.vehicle == null:
			# The scene has no vehicle of this kind (yet): the car plays it.
			_stand_in = _main.get_node("%Hatchback")
			_stand_in_data = _stand_in.data
			_stand_in.data = _stand_in_data.duplicate()
			_stand_in.data.type_id = StringName(type)
			_player.vehicle = _stand_in


func _find_vehicle(node: Node, type: StringName) -> RaycastVehicle:
	var vehicle := node as RaycastVehicle
	if vehicle != null and vehicle.data != null and vehicle.data.type_id == type:
		return vehicle
	for child in node.get_children():
		var found := _find_vehicle(child, type)
		if found != null:
			return found
	return null


func _leave_vehicle() -> void:
	if is_instance_valid(_player):
		_player.vehicle = null
	if is_instance_valid(_stand_in):
		_stand_in.data = _stand_in_data
	_stand_in = null


func test_friends_are_at_home() -> void:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	var homes: HomeManager = _main.get("_homes")
	_missions = _main.get("_missions")
	# Side activities that answer a talk first (chess, the salmon evening) would stop the robot. A player talks again.
	_missions.talk_handlers.clear()
	var friends: Array = JSON.parse_string(FileAccess.get_file_as_string("res://people/data/friends.json"))["people"]
	assert_gt(friends.size(), 13)
	var player: Player = _main.get_node("%Player")
	for friend: Dictionary in friends:
		var household := StringName(str(friend["household"]))
		if homes.get_current_home() != household:
			if homes.is_inside():
				await homes.leave()
			player.global_position = homes.get_entrance(household) + Vector3.UP * 0.3
			await homes.enter(household)
			await wait_seconds(1.5)
		assert_true(homes.is_inside(), household)
		var person := _missions.people.get_present(StringName(str(friend["id"])))
		assert_not_null(person, str(friend["id"]) + " is at home")
		if person != null:
			assert_lt(person.global_position.distance_to(player.global_position), 20.0, str(friend["id"]))
