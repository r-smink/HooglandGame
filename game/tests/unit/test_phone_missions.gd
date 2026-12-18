extends GutTest
## The missions app on the phone: what runs, what can be started, the progress and the waypoint buttons.

const GIVER_AT := Vector3(120, 0, -40)


class FakePeople:
	extends PeopleManager


	func get_person_position(_id: StringName) -> Vector3:
		return GIVER_AT


var _missions: Missions = null
var _app: MissionsApp = null


func before_each() -> void:
	GameState.reset()
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	var people := FakePeople.new()
	root.add_child(people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = player
	_missions.homes = homes
	_missions.people = people
	root.add_child(_missions)
	player.global_position = Vector3(50, 0, 50)
	# The app only needs the parts of the phone, not the device around it.
	var parts: GameParts = autofree(GameParts.new())
	parts.player = player
	parts.people = people
	parts.missions = _missions
	var phone: Phone = autofree(Phone.new())
	phone.parts = parts
	_app = MissionsApp.new()
	_app.setup(phone)
	_app.size = Phone.SCREEN_SIZE
	add_child_autofree(_app)


func after_all() -> void:
	GameState.reset()


func _finish(ids: Array[String]) -> void:
	for id in ids:
		GameState.finished_missions[StringName(id)] = true


func _start(id: StringName) -> void:
	_missions.start_mission(_missions.book.by_id[id])
	_skip_talk()


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func _get_ids(offers: Array[Dictionary]) -> Array:
	return offers.map(func(offer: Dictionary) -> String: return offer["id"])


func _get_label(node_name: String) -> Label:
	return _app.find_child(node_name, true, false) as Label


func _get_all_text(from: Node) -> String:
	var text := ""
	for child in from.get_children():
		if child is Label:
			text += (child as Label).text + "\n"
		text += _get_all_text(child)
	return text


func test_is_an_app_of_the_phone() -> void:
	assert_eq(_app.get_id(), &"missions")
	assert_false(_app.get_title().is_empty())
	assert_true(Phone.APPS.has("res://phone/apps/missions_app.gd"))


func test_opens_inside_the_real_phone() -> void:
	var parts: GameParts = autofree(GameParts.new())
	parts.missions = _missions
	parts.people = _missions.people
	parts.player = _missions.player
	var phone := Phone.new()
	phone.setup(parts)
	add_child_autofree(phone)
	assert_true(phone.get_app_ids().has(&"missions"), "the phone loads the app")
	assert_true(phone.open(&"missions"))
	assert_eq(phone.get_current_app(), &"missions")
	var app := phone.get_app(&"missions") as MissionsApp
	assert_not_null(app.find_child("Offer_story_01", true, false))
	await wait_process_frames(2)
	var focused := get_viewport().gui_get_focus_owner()
	assert_true(focused != null and app.is_ancestor_of(focused), "the focus is inside the app")
	phone.close()


func test_new_game_offers_the_first_story_mission() -> void:
	_app.opened()
	assert_true(_app.get_running().is_empty())
	assert_eq(_get_ids(_app.get_offers(MissionsApp.GROUP_STORY)), ["story_01"])
	assert_eq(_app.get_offers(MissionsApp.GROUP_SIDE).size(), 0)
	assert_eq(_app.get_offers(MissionsApp.GROUP_FRIENDS).size(), 0)
	assert_null(_app.find_child("Running", true, false), "no card of a running mission")
	assert_not_null(_app.find_child("Offer_story_01", true, false))
	var offer := _app.get_offers(MissionsApp.GROUP_STORY)[0]
	assert_eq(offer["title"], "Een bankje en een brief")
	assert_eq(offer["at"], WorldPoints.resolve("centrum").origin)


func test_offers_are_grouped() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "story_03", "story_04", "story_05",
			"story_06"])
	_app.opened()
	assert_eq(_get_ids(_app.get_offers(MissionsApp.GROUP_STORY)), ["story_07"])
	var side := _get_ids(_app.get_offers(MissionsApp.GROUP_SIDE))
	assert_true(side.has("side_01"), "side quests")
	assert_true(side.has("rats_02"), "the rats are a side quest")
	assert_true(side.has("fishing_01"), "fishing is a side quest")
	var friends := _app.get_offers(MissionsApp.GROUP_FRIENDS)
	assert_eq(friends.size(), MissionsApp.FRIEND_CHAINS.size(), "one mission per household")
	assert_true(_get_ids(friends).has("rodel_01"))
	for offer in friends:
		assert_eq(offer["at"], GIVER_AT, "the giver is where the mission starts")
		assert_false(str(offer["giver"]).is_empty(), "giver of " + str(offer["id"]))
		assert_not_null(_app.find_child("Waypoint_" + str(offer["id"]), true, false))


func test_progress_counts_per_chain_and_overall() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "side_01"])
	_app.opened()
	var by_chain: Dictionary[String, Dictionary] = {}
	for chain in _app.get_progress():
		by_chain[str(chain["chain"])] = chain
	assert_eq(by_chain.size(), _missions.book.chains.size(), "every chain is listed")
	assert_eq(by_chain["story"]["done"], 5)
	assert_eq(by_chain["story"]["total"], 23)
	assert_eq(by_chain["side"]["done"], 1)
	assert_eq(by_chain["rodel"]["done"], 0)
	assert_eq(by_chain["rodel"]["group"], MissionsApp.GROUP_FRIENDS)
	assert_string_contains(str(by_chain["rodel"]["name"]), "Rosan", "a household is named after who lives there")
	assert_eq(str(by_chain["rodel"]["name"]).find("Hanna"), -1, "the children are not in the name")
	assert_eq(_app.get_total_progress(), Vector2i(6, _missions.book.by_id.size()))
	assert_string_contains(_get_label("Chain_story").text, "5 / 23")
	assert_not_null(_get_label("Total"))
	assert_not_null(_get_label("Chapter"))


func test_chapter_follows_the_story() -> void:
	var chapter := _app.get_chapter()
	assert_eq(chapter["number"], 1)
	assert_eq(chapter["mission"], 1)
	assert_eq(chapter["missions"], 23)
	assert_false(chapter["finished"])
	_finish(["story_01", "story_bike", "story_toetje", "rats_01"])
	assert_eq(_app.get_chapter()["number"], 2, "the farm starts with story_02")
	assert_eq(_app.get_chapter()["mission"], 5)
	for mission: Dictionary in _missions.book.chains["story"]:
		_finish([str(mission["id"])])
	chapter = _app.get_chapter()
	assert_eq(chapter["number"], chapter["count"])
	assert_true(chapter["finished"])


func test_running_mission_shows_steps_without_spoilers() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02"])
	_start(&"story_03")
	_app.opened()
	var mission: Dictionary = _missions.book.by_id[&"story_03"]
	var all_steps: Array = mission["steps"]
	var running := _app.get_running()
	assert_eq(running["id"], "story_03")
	assert_eq(running["title"], "Grote schoonmaak")
	assert_false(str(running["summary"]).is_empty())
	assert_string_contains(str(running["reward"]), "90")
	assert_false(is_finite(float(running["seconds"])), "no time limit")
	var steps: Array[Dictionary] = running["steps"]
	assert_eq(steps.size(), all_steps.size())
	assert_eq(steps[0]["state"], MissionsApp.StepState.CURRENT)
	assert_string_contains(str(steps[0]["text"]), str(all_steps[0]["text"]))
	for index in range(1, steps.size()):
		assert_eq(steps[index]["state"], MissionsApp.StepState.HIDDEN)
		assert_eq(steps[index]["text"], MissionsApp.HIDDEN_STEP)
	assert_false(_get_ids(_app.get_offers(MissionsApp.GROUP_STORY)).has("story_03"), "not offered while it runs")
	# One step further.
	_missions.run.advance(9999.0)
	_skip_talk()
	_app.refresh()
	steps = _app.get_running()["steps"]
	assert_eq(steps[0]["state"], MissionsApp.StepState.DONE)
	assert_eq(steps[1]["state"], MissionsApp.StepState.CURRENT)
	assert_eq(steps[2]["state"], MissionsApp.StepState.HIDDEN)
	assert_true(_get_label("Step1").text.begins_with("[x] "))
	assert_true(_get_label("Step2").text.begins_with("> "), "the current step is marked")
	assert_string_contains(_get_label("Step2").text, str(all_steps[1]["text"]))
	assert_string_contains(_get_label("Step3").text, MissionsApp.HIDDEN_STEP)
	var on_screen := _get_all_text(_app)
	for index in range(2, all_steps.size()):
		assert_eq(on_screen.find(str(all_steps[index]["text"])), -1, "step %d stays hidden" % (index + 1))


func test_screen_follows_the_mission_by_itself() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02"])
	_app.opened()
	assert_null(_app.find_child("Running", true, false))
	_start(&"story_03")
	await wait_process_frames(3)
	assert_not_null(_app.find_child("Running", true, false), "the running mission appears")
	_missions.fail("MISSION_CANCELLED")
	await wait_process_frames(3)
	assert_null(_app.find_child("Running", true, false), "and goes away again")
	assert_not_null(_app.find_child("Offer_story_03", true, false))


func test_time_limit_is_shown() -> void:
	_finish(["story_01", "story_bike"])
	_start(&"story_toetje")
	_app.opened()
	var seconds := float(_app.get_running()["seconds"])
	assert_true(is_finite(seconds))
	assert_almost_eq(seconds, 480.0, 5.0)
	assert_true(_get_label("Timer").visible)
	assert_string_contains(_get_label("Timer").text, ":")


func test_reward_text_names_money_and_items() -> void:
	var text := _app.get_reward_text(_missions.book.by_id[&"rodel_02"])
	assert_string_contains(text, "70,00")
	assert_string_contains(text, "2x ")
	# The fishing mission pays per kilo from the second time on.
	GameState.finished_missions[&"fishing_01"] = true
	assert_string_contains(_app.get_reward_text(_missions.book.by_id[&"fishing_01"]), "5,00")


func test_goal_button_sets_the_waypoint() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02"])
	_start(&"story_03")
	# The missions tell the map where the goal is.
	await wait_process_frames(3)
	_app.opened()
	var goal: Vector3 = _app.get_running()["goal"]
	assert_true(goal.is_finite(), "the goal has a place")
	var step: Dictionary = _missions.run.get_step()
	var wanted := WorldPoints.resolve(step["at"]).origin
	assert_almost_eq(Vector2(goal.x, goal.z).distance_to(Vector2(wanted.x, wanted.z)), 0.0, 0.5)
	assert_false(PhoneState.has_waypoint())
	var button := _app.find_child("GoalWaypoint", true, false) as Button
	assert_not_null(button)
	watch_signals(EventBus)
	button.pressed.emit()
	assert_true(PhoneState.has_waypoint())
	assert_almost_eq(PhoneState.get_waypoint().distance_to(Vector3(wanted.x, 0.0, wanted.z)), 0.0, 0.5)
	assert_signal_emitted_with_parameters(EventBus, "game_event", [PhoneState.EVENT_WAYPOINT, {"set": true}])
	assert_not_null(_missions.run, "the mission still runs")
	assert_eq(_missions.run.step_index, 0, "and nothing moved on")


func test_start_button_sets_the_waypoint() -> void:
	_app.opened()
	var button := _app.find_child("Waypoint_story_01", true, false) as Button
	assert_not_null(button)
	button.pressed.emit()
	var centrum := WorldPoints.resolve("centrum").origin
	assert_almost_eq(PhoneState.get_waypoint().distance_to(Vector3(centrum.x, 0.0, centrum.z)), 0.0, 0.2)
	assert_null(_missions.run, "the phone starts no mission")
	assert_false(_app.set_start_waypoint(&"story_20"), "only missions that are offered")
	assert_false(_app.set_goal_waypoint(), "no goal without a mission")


func test_other_systems_can_list_a_quest() -> void:
	var at := Vector3(-317, 0, 963)
	_app.quest_sources.append(func() -> Array[Dictionary]:
		return [{"id": "chess", "title": "Een potje schaken", "summary": "Rick wacht.", "giver": "Rick", "at": at}])
	_app.opened()
	var side := _app.get_offers(MissionsApp.GROUP_SIDE)
	assert_eq(_get_ids(side), ["chess"])
	assert_eq(side[0]["title"], "Een potje schaken")
	assert_eq(_app.get_offers(MissionsApp.GROUP_FRIENDS).size(), 0)
	var button := _app.find_child("Waypoint_chess", true, false) as Button
	assert_not_null(button)
	button.pressed.emit()
	assert_almost_eq(PhoneState.get_waypoint().distance_to(at), 0.0, 0.2)
	assert_eq(_app.get_total_progress().y, _missions.book.by_id.size(), "it does not count as a mission")


func test_buttons_take_the_focus() -> void:
	_finish(["story_01", "story_bike", "story_toetje", "rats_01", "story_02", "story_03", "story_04", "story_05",
			"story_06"])
	_app.opened()
	await wait_process_frames(2)
	var focused := get_viewport().gui_get_focus_owner()
	assert_not_null(focused, "something has the focus")
	assert_true(focused is Button and _app.is_ancestor_of(focused), "the first button of the app")
	var scroll := _app.find_child("Scroll", true, false) as ScrollContainer
	assert_true(scroll.follow_focus, "the list scrolls along with the focus")
	var last := _app.find_child("Progress", true, false) as Control
	assert_eq(last.focus_mode, Control.FOCUS_ALL, "the progress can be reached without a mouse")
	last.grab_focus()
	await wait_process_frames(2)
	assert_gt(scroll.scroll_vertical, 0, "and scrolls into view")
