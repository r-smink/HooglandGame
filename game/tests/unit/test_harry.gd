extends GutTest
## Harry at Zwembad Hoogland: he is there from story_16 on, trades the LSD-zegel for a Glock and rounds while the hero
## carries one, sells rounds afterwards and says something dry otherwise.

const MISSION: StringName = &"harry_01"
const HARRY: StringName = &"harry"
const TAB: StringName = &"lsd_tab"


class FakePeople:
	extends PeopleManager

	func get_person_position(_id: StringName) -> Vector3:
		return Vector3(50, 0, 50)


var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _harry: HarryPool = null


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	if _harry != null and is_instance_valid(_harry):
		_harry.get_shop().close()
	get_tree().paused = false
	GameState.reset()


func _get_mission() -> Dictionary:
	return MissionBook.load_all().by_id[MISSION]


## A world with the real mission system, fake people and the part of Harry, after story_16.
func _build_world() -> void:
	GameState.hero = &"rick"
	GameState.finished_missions[&"story_16"] = true
	_root = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	_root.add_child(homes)
	_people = FakePeople.new()
	_root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = player
	_missions.homes = homes
	_missions.people = _people
	_root.add_child(_missions)
	player.global_position = WorldPoints.resolve("harry_pool").origin
	var parts := GameParts.new()
	parts.player = player
	parts.people = _people
	parts.missions = _missions
	_harry = HarryPool.new()
	_harry.setup(parts)
	_root.add_child(_harry)
	parts.free()
	_harry.update()


func _skip_talk() -> void:
	var guard := 0
	while _missions.is_talking() and guard < 50:
		_missions.hud.dialogue.call("_next")
		guard += 1


# --- Data ---------------------------------------------------------------------------------------

func test_the_mission_and_harry_follow_the_contract() -> void:
	var mission := _get_mission()
	assert_eq(MissionBook.find_mistakes(mission), PackedStringArray())
	assert_eq(str(mission["chain"]), "harry")
	assert_eq(str(mission["title"]), "Ruilhandel")
	assert_eq(mission["requires"], ["story_16"])
	assert_eq(str(mission["start"]["person"]), "harry")
	var step: Dictionary = (mission["steps"] as Array)[0]
	assert_eq(str(step["type"]), "talk")
	assert_eq(int((step["take"] as Dictionary).get("lsd_tab", 0)), 1)
	var items: Dictionary = mission["reward"]["items"]
	assert_eq(int(items.get("pistol", 0)), 1)
	assert_eq(int(items.get("pistol_ammo", 0)), 15)
	var person := PeopleManager.load_people().get(HARRY, {}) as Dictionary
	assert_eq(str(person.get("name", "")), "Harry")
	assert_eq(str(person.get("appears_with", "")), "story_16")
	assert_true(bool(person["look"]["glasses"]), "sunglasses")
	assert_true(WorldPoints.has_point(&"harry_pool"))
	assert_eq(Shop.get_item_name(&"pistol"), "Glock")
	assert_false(Shop.get_item_name(&"pistol_ammo").begins_with("ITEM_"))
	for file: String in ["res://missions/data/harry.json", "res://people/data/harry.json", HarryPool.FILE]:
		var text := FileAccess.get_file_as_string(file)
		for dash: String in ["–", "—"]:
			assert_false(text.contains(dash), file)


func test_harry_is_there_only_after_story_16() -> void:
	var people: PeopleManager = autofree(PeopleManager.new())
	assert_false(people.is_around(HARRY))
	GameState.finished_missions[&"story_15"] = true
	assert_false(people.is_around(HARRY))
	GameState.finished_missions[&"story_16"] = true
	assert_true(people.is_around(HARRY))


# --- The trade ----------------------------------------------------------------------------------

func test_the_trade_is_only_offered_while_the_hero_carries_a_tab() -> void:
	_build_world()
	await get_tree().process_frame
	assert_false(_harry.is_offered(), "no tab, no trade")
	GameState.add_item(TAB, 1.0)
	_harry.update()
	assert_true(_harry.is_offered())
	GameState.take_item(TAB)
	_harry.update()
	assert_false(_harry.is_offered(), "taken it himself: no trade")
	GameState.finished_missions.erase(&"story_16")
	GameState.add_item(TAB, 1.0)
	_harry.update()
	assert_false(_harry.is_offered(), "not before story_16")


func test_the_trade_takes_the_tab_and_gives_the_glock_and_rounds() -> void:
	_build_world()
	GameState.add_item(TAB, 1.0)
	_harry.update()
	await get_tree().process_frame
	EventBus.person_talked.emit(HARRY)
	assert_not_null(_missions.run, "talking to Harry starts the trade")
	_skip_talk()
	assert_eq(_missions.run.get_type(), "talk")
	EventBus.person_talked.emit(HARRY)
	assert_eq(GameState.count_item(TAB), 0.0, "Harry takes the tab")
	_skip_talk()
	await get_tree().process_frame
	_skip_talk()
	assert_null(_missions.run)
	assert_true(GameState.is_finished(MISSION))
	assert_eq(GameState.count_item(&"pistol"), 1.0)
	assert_eq(GameState.count_item(&"pistol_ammo"), 15.0)
	GameState.add_item(TAB, 1.0)
	_harry.update()
	assert_false(_harry.is_offered(), "one trade only")


func test_without_a_tab_he_just_chills_and_says_something_dry() -> void:
	_build_world()
	await get_tree().process_frame
	EventBus.person_talked.emit(HARRY)
	assert_null(_missions.run)
	assert_true(_missions.is_talking())
	var lines: Array = HarryPool.get_section("lines")["no_tab"]
	var shown := (_missions.hud.dialogue.get_node("%Text") as Label).text
	assert_true(lines.has(shown), shown)
	_skip_talk()
	assert_false(_harry.get_shop().visible, "no shop before the trade")


func test_after_the_trade_he_sells_rounds() -> void:
	_build_world()
	GameState.finished_missions[MISSION] = true
	await get_tree().process_frame
	EventBus.person_talked.emit(HARRY)
	_skip_talk()
	var shop := _harry.get_shop()
	assert_true(shop.visible, "his bag opens")
	shop.close()
	var data: PistolData = load("res://airgun/data/pistol.tres")
	GameState.pay(GameState.get_euros())
	assert_false(shop.buy(), "no money")
	assert_eq(GameState.count_item(&"pistol_ammo"), 0.0)
	GameState.earn(data.box_price + 5.0)
	assert_true(shop.buy())
	assert_eq(GameState.count_item(&"pistol_ammo"), float(data.box_size))
	assert_almost_eq(GameState.get_euros(), 5.0, 0.01)
