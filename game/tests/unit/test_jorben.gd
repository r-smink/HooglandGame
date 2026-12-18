extends GutTest
## The data of Jorben and his four visits: the chain, the messages, the bars, the points and the route of his car.

const OPENS_AFTER: Array[String] = ["rats_01", "story_06", "story_09", "story_10"]
const BARS: Array[String] = ["noot", "faam", "kolk", "noot"]
const MESSAGE_START: String = "Ik kom eraan uit Brabant, zuipen?"
## Who may speak in a visit: Jorben, the hero, Michel of De Faam and the barman of the other bars.
const SPEAKERS: Array[String] = ["jorben", "boone", "michel", "De barman"]


func before_each() -> void:
	GameState.reset()


func after_all() -> void:
	GameState.reset()


func _get_chain() -> Array:
	return MissionBook.load_all().chains.get("jorben", [])


func test_jorben_is_a_person_who_is_never_the_hero() -> void:
	var people := PeopleManager.load_people()
	var jorben: Dictionary = people[&"jorben"]
	assert_eq([jorben["name"], jorben["nickname"], jorben["kind"]], ["Jorben", "Norbert", "adult"])
	assert_false(bool(jorben.get("playable", false)), "not playable")
	assert_false(str(jorben.get("household", "")).is_empty(), "he writes messages, like a friend")
	assert_false(WorldPoints.resolve(jorben["at"]).origin.is_finite(), "his home in Brabant is not on the map")
	assert_gte((jorben["chatter"] as Array).size(), 4)
	for line: String in jorben["chatter"]:
		assert_false(line.contains("–") or line.contains("—"), line)
		assert_false(line.to_lower().contains("alaaf"), line)


func test_chain_has_four_valid_visits() -> void:
	var chain := _get_chain()
	assert_eq(chain.map(func(mission: Dictionary) -> String: return mission["id"]),
			["jorben_01", "jorben_02", "jorben_03", "jorben_04"])
	for index in chain.size():
		var mission: Dictionary = chain[index]
		assert_eq(MissionBook.find_mistakes(mission), PackedStringArray(), str(mission["id"]))
		assert_eq(int(mission["order"]), index + 1)
		assert_eq(mission["requires"], [OPENS_AFTER[index]], "opens after the story mission of the contract")
		assert_between(float(mission["reward"]["euros"]), 40.0, 100.0, str(mission["id"]))
		assert_eq(str(mission["start"]["person"]), "jorben")
		assert_eq(str(mission.get("pass_out", "")), "finish", "passing out in the bar still counts as a visit")
		assert_false(mission.has("seconds"), "no time limit")


func test_every_visit_starts_with_a_message_from_jorben() -> void:
	for mission: Dictionary in _get_chain():
		var message := MissionBook.get_message(mission)
		assert_eq(str(message["from"]), "jorben")
		assert_true(str(message["text"]).begins_with(MESSAGE_START), str(mission["id"]))
		assert_eq(MissionBook.get_message_tag(mission), "mission_" + str(mission["id"]))


func test_nobody_talks_to_himself() -> void:
	for mission: Dictionary in _get_chain():
		var lines: Array = mission["intro"] + mission["outro"]
		for step: Dictionary in mission["steps"]:
			lines.append_array(step.get("lines", []))
			if step.has("person"):
				assert_eq(str(step["person"]), "jorben")
		for line: Dictionary in lines:
			assert_has(SPEAKERS, str(line["who"]), "%s: only Jorben, the hero and the barman speak" % mission["id"])
			assert_false(str(line["text"]).contains("–") or str(line["text"]).contains("—"))


func test_visits_follow_the_data_of_the_part() -> void:
	var visits := JorbenVisits.get_visits()
	var story: Array = MissionBook.load_all().chains["story"]
	var story_ids: Array = story.map(func(mission: Dictionary) -> String: return mission["id"])
	assert_eq(visits.size(), 4)
	for index in visits.size():
		var visit := visits[index]
		assert_eq(str(visit["mission"]), "jorben_0%d" % (index + 1))
		assert_eq(str(visit["opens_after"]), OPENS_AFTER[index])
		var next := story_ids.find(visit["opens_after"]) + 1
		assert_eq(str(visit["closes_with"]), str(story_ids[next]), "closes with the next story mission")
		assert_eq(str(visit["bar"]), BARS[index])


func test_each_visit_drinks_in_its_bar() -> void:
	var chain := _get_chain()
	var glasses: Array[int] = []
	for index in chain.size():
		var steps: Array = chain[index]["steps"]
		var bar := BARS[index]
		assert_eq([steps[0]["event"], steps[0]["match"]], ["home_entered", {"home": bar}], "goes into the bar first")
		var drinks: Array = steps.filter(func(step: Dictionary) -> bool:
			return JorbenVisits.is_relay_step(step, "drink_game"))
		assert_eq(drinks.size(), 1)
		var drink: Dictionary = drinks[0]
		assert_eq(str(drink["at"]), "home_%s_counter" % bar)
		assert_eq(str(drink["jorben_at"]), "home_%s_table" % bar)
		assert_false(drink.has("minigame"), "no game, the bar counts")
		glasses.append(int(drink["count"]))
		var drives: Array = steps.filter(func(step: Dictionary) -> bool:
			return JorbenVisits.is_relay_step(step, "drive_game"))
		assert_eq(drives.size(), 1)
		assert_eq(steps.back(), drives[0], "the drive is the last step")
		var talks: Array = steps.filter(func(step: Dictionary) -> bool: return step["type"] == "talk")
		assert_string_contains(str(talks[0]["text"]), "band met Brabant")
	assert_eq(glasses, [3, 4, 4, 5] as Array[int])
	for count in glasses:
		assert_lt(float(count), Drunk.DATA.refuse_from, "a sober hero is served all glasses")


func test_points_of_the_car_and_of_jorben() -> void:
	for visit in JorbenVisits.get_visits():
		var door := WorldPoints.resolve("door_" + str(visit["bar"])).origin
		var stand := WorldPoints.resolve(visit["stand"]).origin
		var car := WorldPoints.resolve(visit["car"]).origin
		var away := WorldPoints.resolve(visit["away"]).origin
		for at: Vector3 in [stand, car, away]:
			assert_true(at.is_finite(), str(visit["mission"]))
		assert_lt(car.distance_to(door), 30.0, "the car is near the bar")
		assert_lt(stand.distance_to(car), 12.0, "Jorben waits by his car")
		assert_lt(stand.distance_to(door), 30.0)
		assert_gt(away.distance_to(car), 80.0, "he drives a good bit before he is gone")


func test_car_points_lie_on_or_beside_a_road() -> void:
	var graph := LaneGraph.load_from()
	for visit in JorbenVisits.get_visits():
		for point: String in [str(visit["car"]), str(visit["away"])]:
			var at := WorldPoints.resolve(point).origin
			var nearest := INF
			for id in graph.get_lanes_near(Vector2(at.x, at.z), 20.0):
				var way := graph.get_way(id)
				var pose := way.sample(way.project(Vector2(at.x, at.z)))
				nearest = minf(nearest, Vector2(pose.x, pose.y).distance_to(Vector2(at.x, at.z)))
			assert_lt(nearest, 12.0, point)


func test_route_follows_the_lanes_from_the_car() -> void:
	var graph := LaneGraph.load_from()
	var numbers: Dictionary = JorbenVisits.get_data()["drive"]
	for visit in JorbenVisits.get_visits():
		var from := WorldPoints.resolve(visit["car"])
		var goal := WorldPoints.resolve(visit["away"]).origin
		var route := JorbenVisits.build_route(graph, from, goal, float(numbers["meters"]),
				float(numbers["lane_search"]), float(numbers["arrive"]))
		assert_gte(route.size(), 2, str(visit["mission"]))
		assert_eq(route[0], Vector3(from.origin.x, 0.0, from.origin.z))
		var length := 0.0
		for index in range(1, route.size()):
			length += route[index - 1].distance_to(route[index])
		assert_gt(length, 60.0)
		assert_lt(route[-1].distance_to(goal), 25.0, "ends near the point where he is gone")
		var first := (route[1] - route[0]).normalized()
		assert_gt(first.dot(-from.basis.z), 0.0, "drives off forwards")


func test_route_without_lanes_is_a_line_to_the_goal() -> void:
	var route := JorbenVisits.build_route(null, Transform3D(Basis.IDENTITY, Vector3(1, 0, 2)), Vector3(50, 0, 2), 100.0,
			20.0, 5.0)
	assert_eq(route, PackedVector3Array([Vector3(1, 0, 2), Vector3(50, 0, 2)]))


func test_a_visit_opens_after_its_story_mission() -> void:
	var book := MissionBook.load_all()
	var ids := func() -> Array: return book.get_available().map(func(m: Dictionary) -> String: return m["id"])
	assert_false((ids.call() as Array).has("jorben_01"))
	for id: String in ["story_01", "story_bike", "story_toetje"]:
		GameState.finished_missions[StringName(id)] = true
	assert_false((ids.call() as Array).has("jorben_01"), "not before the rats")
	GameState.finished_missions[&"rats_01"] = true
	assert_true((ids.call() as Array).has("jorben_01"))
	assert_true(JorbenVisits.is_open(JorbenVisits.get_visit("jorben_01")))
	GameState.finished_missions[&"jorben_01"] = true
	assert_false((ids.call() as Array).has("jorben_02"), "the second waits for story_06")
	GameState.finished_missions[&"story_06"] = true
	assert_true((ids.call() as Array).has("jorben_02"))


# --- Menno's tab --------------------------------------------------------------------------------

func test_the_evening_costs_double() -> void:
	assert_eq(float(JorbenVisits.get_data()["price_factor"]), 2.0)


## On the way out the barman tells the hero about Menno, then Jorben laughs. Before the goodbye at the car.
func test_the_barman_reveals_the_tab_of_menno_before_jorben_drives_off() -> void:
	for mission: Dictionary in _get_chain():
		var id := str(mission["id"])
		var steps: Array = mission["steps"]
		var out := -1
		for index in steps.size():
			if str((steps[index] as Dictionary)["type"]) == "goto":
				out = index
		assert_gt(out, 1, id)
		var drive: Dictionary = steps[-1]
		assert_true(JorbenVisits.is_relay_step(drive, "drive_game"), id + ": the drive is the last step")
		var lines: Array = (steps[out] as Dictionary).get("lines", [])
		var barman := "michel" if id == "jorben_02" else "De barman"
		var told := lines.filter(func(line: Dictionary) -> bool:
			return str(line["who"]) == barman and str(line["text"]).contains("rekening van de vrienden van Jorben"))
		assert_eq(told.size(), 1, id + ": the barman tells about Menno")
		assert_true(str(told[0]["text"]).contains("Menno") if not told.is_empty() else false, id)
		var last: Dictionary = lines[-1] if not lines.is_empty() else {}
		var laughs := lines.any(func(line: Dictionary) -> bool:
			return str(line["who"]) == "jorben" and str(line["text"]).begins_with("Hahaha"))
		assert_true(laughs, id + ": Jorben laughs about it")
		assert_ne(str(last.get("who", "")), "boone", id + ": the hero does not get the last word")
		# While drinking nobody tells why it is so dear.
		for step: Dictionary in steps.slice(0, out):
			for line: Dictionary in step.get("lines", []):
				assert_false(str(line["text"]).contains("Menno"), id + ": Menno only at the end")


func test_michel_is_the_barman_of_de_faam() -> void:
	var people := PeopleManager.load_people()
	assert_true(people.has(&"michel"))
	var michel: Dictionary = people[&"michel"]
	assert_eq(str(michel["name"]), "Michel")
	assert_eq(str(michel["at"]), "home_faam_cashier")
	assert_false(bool(michel.get("playable", false)))
	PriceList.reload()
	assert_eq(PriceList.get_shop(&"faam")["staff"], &"michel")
	for key: String in ["SHOP_REFUSED_MICHEL", "ROBBERY_LINE_MICHEL", "ROBBERY_EMPTY_MICHEL"]:
		assert_ne(tr(key), key, key)
