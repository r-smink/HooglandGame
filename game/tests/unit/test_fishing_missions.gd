extends GutTest
## The fishing missions of Happy Garden and the sale of fish per kilo.

const BUYER: StringName = &"happy_garden_owner"


class FakePeople:
	extends PeopleManager
	var buyer: Person = null


	func get_person_position(_id: StringName) -> Vector3:
		return Vector3(50, 0, 50)


	func get_display_name(_id: StringName) -> String:
		return "Eigenaar"


	func get_present(id: StringName) -> Person:
		return buyer if id == BUYER else null


	func get_chatter(_id: StringName) -> String:
		return "Dag."


var _missions: Missions = null
var _people: FakePeople = null


func before_each() -> void:
	GameState.reset()
	var root: Node3D = add_child_autofree(Node3D.new())
	var player: Player = load("res://player/player.tscn").instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = player
	root.add_child(homes)
	_people = FakePeople.new()
	root.add_child(_people)
	_missions = load("res://missions/missions.tscn").instantiate()
	_missions.player = player
	_missions.homes = homes
	_missions.people = _people
	root.add_child(_missions)
	player.global_position = Vector3(50, 0, 50)


func after_all() -> void:
	GameState.reset()


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func _catch(fish: String, kilos: float) -> void:
	GameState.add_item(StringName(fish))
	EventBus.game_event.emit(&"fish_caught", {"fish": fish, "kilos": kilos, "water": "pond", "bait": "corn"})


func test_the_data_follows_the_contract() -> void:
	var book := MissionBook.load_all()
	var first := book.by_id[&"fishing_01"]
	var second := book.by_id[&"fishing_02"]
	assert_eq(book.chains["fishing"], [first, second])
	assert_true(MissionBook.is_repeatable(first))
	assert_false(MissionBook.is_repeatable(second))
	assert_eq(first["start"], {"person": "happy_garden_owner"})
	assert_eq(first["first_reward"]["flags"], ["fishing"])
	assert_eq(second["requires"], ["fishing_01"])
	assert_eq(second["reward"]["items"], {"spade": 1.0})
	assert_ne(first["title"], "Karper voor de Chinees")
	# Nobody is called by where he comes from.
	var text := JSON.stringify([first, second]).to_lower()
	for word: String in ["chinees", "chinese", "china", "accent"]:
		assert_false(text.contains(word), word)
	assert_eq(FishTrade.get_buyer(), BUYER)
	for fish: StringName in [&"carp", &"bream", &"roach"]:
		assert_gt(FishTrade.get_price(&"pike"), FishTrade.get_price(fish), "Pike pays the most")
		assert_gt(FishTrade.get_price(fish), 0.0)


func test_first_time_gives_the_rod_and_the_next_day_pays_per_kilo() -> void:
	var mission := _missions.book.by_id[&"fishing_01"]
	GameState.finished_missions[&"story_02"] = true
	assert_true(_missions.book.get_available().has(mission))
	EventBus.person_talked.emit(BUYER)
	assert_eq(str(_missions.run.mission["id"]), "fishing_01")
	_skip_talk()
	assert_eq(GameState.count_item(&"fishing_rod"), 1.0)
	assert_gt(GameState.count_item(&"corn"), 0.0)
	_missions.player.global_position = WorldPoints.resolve(_missions.run.get_step()["at"]).origin
	_missions._process(0.01)
	_skip_talk()
	assert_eq(_missions.run.get_type(), "event")
	assert_eq(_missions.call("_get_goal_at"), _missions.player.global_position, "The goal is the water")
	_catch("bream", 1.0)
	_catch("carp", 2.0)
	assert_eq(_missions.run.progress, 1.0)
	_catch("carp", 3.0)
	assert_eq(_missions.run.get_type(), "talk")
	_skip_talk()
	assert_false(_missions.call("_can_sell_fish"), "The catch is for the mission")
	EventBus.person_talked.emit(BUYER)
	_skip_talk()
	assert_null(_missions.run)
	assert_eq(GameState.count_item(&"carp"), 0.0)
	assert_eq(GameState.count_item(&"bream"), 1.0)
	assert_eq(GameState.count_item(&"fishing_rod"), 1.0, "The rod is a gift")
	assert_true(GameState.has_flag(&"fishing"))
	assert_almost_eq(GameState.get_euros(), GameState.START_EUROS + 60.0, 0.001)
	var ids := func() -> Array: return _missions.book.get_available().map(func(m: Dictionary) -> String: return m["id"])
	assert_false(ids.call().has("fishing_01"))
	assert_true(ids.call().has("fishing_02"), "The spade comes after the first catch")

	GameState.take_item(&"bream")
	GameState.extra[DayNight.DAY_KEY] = DayNight.get_day() + 1
	assert_true(ids.call().has("fishing_01"))
	var before := GameState.get_euros()
	EventBus.person_talked.emit(BUYER)
	_skip_talk()
	assert_eq(_missions.run.get_target(), 3.0)
	for kilos: float in [2.0, 3.5, 4.5]:
		_catch("carp", kilos)
	_skip_talk()
	EventBus.person_talked.emit(BUYER)
	_skip_talk()
	assert_null(_missions.run)
	assert_eq(GameState.count_item(&"carp"), 0.0)
	assert_almost_eq(GameState.get_euros(), before + 15.0 + 10.0 * 5.0, 0.001)


func test_fish_is_sold_per_kilo() -> void:
	_catch("carp", 2.0)
	_catch("carp", 4.0)
	_catch("pike", 5.0)
	_catch("roach", 0.25)
	GameState.add_item(&"bream")
	var usual := 1.2
	assert_almost_eq(FishTrade.get_kilos(&"carp"), 6.0, 0.001)
	assert_almost_eq(FishTrade.get_kilos(&"bream"), usual, 0.001, "Not weighed: a usual one")
	# The oldest carp is used for something else.
	GameState.take_item(&"carp")
	assert_almost_eq(FishTrade.get_kilos(&"carp"), 4.0, 0.001)
	var worth := 4.0 * FishTrade.get_price(&"carp") + 5.0 * FishTrade.get_price(&"pike") \
			+ 0.25 * FishTrade.get_price(&"roach") + usual * FishTrade.get_price(&"bream")
	assert_almost_eq(FishTrade.get_worth(), worth, 0.011)
	assert_true(_missions.call("_can_sell_fish"))
	watch_signals(EventBus)
	var before := GameState.get_euros()
	EventBus.person_talked.emit(BUYER)
	assert_almost_eq(GameState.get_euros(), before + worth, 0.011)
	for fish: StringName in FishTrade.get_kinds():
		assert_eq(GameState.count_item(fish), 0.0, fish)
	assert_signal_emitted(EventBus, "message_requested")
	assert_false(_missions.call("_can_sell_fish"))
	assert_eq(FishTrade.get_worth(), 0.0)
	# Other things in the pockets are not fish.
	GameState.add_item(&"worms", 5.0)
	GameState.add_item(&"corn", 5.0)
	assert_eq(FishTrade.get_worth(), 0.0)


func test_the_prompt_at_the_buyer_tells_what_e_does() -> void:
	var person: Person = load("res://people/person.tscn").instantiate()
	person.player = _missions.player
	person.setup({"id": "happy_garden_owner"}, Transform3D(Basis.IDENTITY, Vector3(50, 0, 52)), "Eigenaar")
	_missions.add_child(person)
	_people.buyer = person
	var talk := person.get_node("%Talk") as Interactable
	_missions._process(0.01)
	assert_eq(talk.prompt_key, "PROMPT_TALK")
	_catch("pike", 5.0)
	_missions._process(0.01)
	assert_eq(talk.prompt_key, "PROMPT_SELL_FISH")
	EventBus.person_talked.emit(BUYER)
	_missions._process(0.01)
	assert_eq(talk.prompt_key, "PROMPT_TALK")
