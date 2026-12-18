extends GutTest
## Willem rebuilds the bike of his mate in the bike shop: only for a mate who came by bike, for free, and once.

const TICKS: int = 60
const HERO: StringName = &"jorrit"
const KEYS: Array[String] = ["BLOM_GREET", "BLOM_PLAN", "BLOM_WORKING", "BLOM_DONE", "BLOM_DONE_REPAIRED", "BLOM_DONE_FREE",
		"BLOM_NO_BIKE"]

var _player: Player
var _owner: BikeOwner
var _buddy: Buddy
var _upgrade: BikeUpgrade
var _vehicles: Array[RaycastVehicle] = []
var _messages: Array[String] = []
var _events: Array[StringName] = []
## The keys of every time that Willem spoke.
var _said: Array[Array] = []
var _finished: Array[bool] = []


func before_each() -> void:
	GameState.reset()
	GameState.hero = HERO
	DayNight.set_hour(11.0)
	_messages.clear()
	_events.clear()
	_said.clear()
	_finished.clear()
	_vehicles = []
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child_autofree(ground)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate()
	_player.position = BikeUpgrade.get_door().origin + Vector3.UP * 0.1
	add_child_autofree(_player)
	_owner = (load("res://bike/bike_owner.tscn") as PackedScene).instantiate()
	_owner.player = _player
	_owner.vehicles = _vehicles
	add_child_autofree(_owner)
	# The holder of the systems, without its other parts.
	_buddy = autofree(Buddy.new())
	_buddy.player = _player
	_buddy.bikes = _owner
	_upgrade = _add_upgrade()
	EventBus.message_requested.connect(_on_message)
	EventBus.game_event.connect(_on_game_event)
	# The owner first finds a free place at home for the bike. After that it stays where a test puts it.
	await wait_physics_frames(80)


func after_each() -> void:
	EventBus.message_requested.disconnect(_on_message)
	EventBus.game_event.disconnect(_on_game_event)
	GameState.reset()


func _add_upgrade() -> BikeUpgrade:
	var made := BikeUpgrade.new()
	made.setup(_buddy)
	made.work_seconds = 0.3
	made.fade_seconds = 0.05
	made.greet_seconds = 0.2
	made.said.connect(func(keys: Array[String]) -> void: _said.append(keys))
	made.finished.connect(func(was_repaired: bool) -> void: _finished.append(was_repaired))
	add_child_autofree(made)
	return made


func _on_message(text: String) -> void:
	_messages.append(text)


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	_events.append(event)


func _wait_seconds(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * TICKS))


func _get_flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Puts the bike down on the street side of the shop door, this many meters from it.
func _park_bike(meters: float) -> void:
	_owner.park(BikeUpgrade.get_door().translated_local(Vector3(0, 0, meters)))
	await _wait_seconds(0.7)


func _become_mate() -> void:
	GameState.set_flag(WillemBuddy.FLAG_MATE)


func test_the_shop_is_a_home_with_a_door() -> void:
	var door := BikeUpgrade.get_door()
	assert_true(door.origin.is_finite())
	assert_eq(door.origin, WorldPoints.resolve("door_blom").origin)
	var place := BikeUpgrade.get_bike_place()
	assert_almost_eq(door.affine_inverse() * place.origin, BikeUpgrade.BIKE_SPOT, Vector3.ONE * 0.001)
	assert_lt(BikeUpgrade.BIKE_SPOT.z, 0.0, "Between the door spot and the wall")
	assert_gt(absf(BikeUpgrade.BIKE_SPOT.x), 1.6, "Beside the door, not in front of it")
	assert_almost_eq(absf(place.basis.z.dot(door.basis.x)), 1.0, 0.001, "Alongside the front of the shop")
	assert_lt(place.origin.distance_to(door.origin), WillemBuddy.DATA.bike_distance)


func test_a_mate_with_the_bike_at_the_door_gets_an_electric_bike() -> void:
	_become_mate()
	await _park_bike(8.0)
	assert_true(WillemBuddy.wants_bike())
	assert_true(_upgrade.is_bike_near())
	assert_false(_owner.is_electric())
	var euros := GameState.get_euros()
	var hour := DayNight.get_hour()
	var repairs := _owner.repairs
	assert_true(_upgrade.visit())
	assert_true(_upgrade.is_busy())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_DISABLED, "The hero cannot walk off")
	assert_eq(_said, [["BLOM_GREET", "BLOM_PLAN"]] as Array[Array])
	assert_false(_upgrade.visit(), "Willem is already at it")
	var dark: ColorRect = _upgrade.get_node("Fade/Dark")
	await _wait_seconds(0.2)
	assert_true(dark.visible, "The screen is dark while he works")
	assert_false(_owner.is_electric(), "Not before the work is done")
	await _wait_seconds(1.2)
	assert_false(_upgrade.is_busy())
	assert_false(dark.visible)
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT, "The hero can walk again")
	assert_true(_owner.is_electric())
	assert_true(_owner.bike.is_electric)
	assert_true(GameState.has_flag(WillemBuddy.FLAG_EBIKE))
	assert_true(WillemBuddy.has_electric_bike())
	assert_false(WillemBuddy.wants_bike())
	assert_eq(_events.count(WillemBuddy.EVENT_EBIKE), 1)
	assert_eq(_finished, [false] as Array[bool])
	assert_eq(_said, [["BLOM_GREET", "BLOM_PLAN"], ["BLOM_DONE", "BLOM_DONE_FREE"]] as Array[Array])
	# A gift from a mate: no money changes hands and it is no repair of his bike corner.
	assert_eq(GameState.get_euros(), euros)
	assert_eq(_owner.repairs, repairs)
	assert_does_not_have(_events, &"bike_repaired")
	assert_gt(DayNight.get_hour(), hour, "The work took a while")
	# Without subtitles every line is a message with his name.
	assert_has(_messages, "Willem: \"%s\"" % tr("BLOM_DONE"))
	assert_has(_messages, tr("BLOM_WORKING"))
	# The bike stands neatly beside the door, alongside the front.
	await _wait_seconds(0.8)
	var place := BikeUpgrade.get_bike_place()
	assert_lt(_get_flat_distance(_owner.bike.global_position, place.origin), 0.3)
	assert_gt(absf(_owner.bike.global_transform.basis.z.dot(place.basis.z)), 0.95)
	assert_lt(_owner.bike.global_position.y, 1.0)
	assert_false(_owner.bike.has_driver)


func test_a_broken_bike_is_fixed_for_free() -> void:
	_become_mate()
	await _park_bike(5.0)
	_owner.bike.set_state(35.0, [Bicycle.TYRE, Bicycle.CHAIN] as Array[StringName])
	assert_true(_owner.bike.is_damaged())
	var euros := GameState.get_euros()
	assert_true(_upgrade.visit())
	await _wait_seconds(1.4)
	assert_false(_owner.bike.is_damaged())
	assert_true(_owner.bike.faults.is_empty())
	assert_true(_owner.is_electric())
	assert_eq(GameState.get_euros(), euros)
	assert_eq(_finished, [true] as Array[bool])
	assert_eq(_said[-1], ["BLOM_DONE", "BLOM_DONE_REPAIRED", "BLOM_DONE_FREE"])


func test_without_the_bike_willem_only_says_to_come_by_bike() -> void:
	_become_mate()
	await _park_bike(WillemBuddy.DATA.bike_distance + 15.0)
	assert_false(_upgrade.is_bike_near())
	assert_false(_upgrade.visit())
	assert_false(_upgrade.is_busy())
	assert_eq(_said, [["BLOM_NO_BIKE"]] as Array[Array])
	assert_string_contains(tr("BLOM_NO_BIKE"), "Op de fiets, Maat")
	assert_eq(_messages, ["Willem: \"%s\"" % tr("BLOM_NO_BIKE")] as Array[String])
	# Once per visit.
	assert_false(_upgrade.visit())
	await _wait_seconds(1.0)
	assert_eq(_said.size(), 1)
	assert_false(_owner.is_electric())
	assert_false(GameState.has_flag(WillemBuddy.FLAG_EBIKE))
	assert_true(WillemBuddy.wants_bike(), "He still waits for the bike")
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_does_not_have(_events, WillemBuddy.EVENT_EBIKE)
	assert_gt(_get_flat_distance(_owner.bike.global_position, BikeUpgrade.get_door().origin), WillemBuddy.DATA.bike_distance)


func test_nothing_happens_for_somebody_who_is_no_mate() -> void:
	await _park_bike(5.0)
	assert_false(WillemBuddy.wants_bike())
	assert_false(_upgrade.visit())
	await _wait_seconds(1.0)
	assert_true(_said.is_empty())
	assert_true(_messages.is_empty())
	assert_false(_owner.is_electric())
	assert_false(GameState.has_flag(WillemBuddy.FLAG_EBIKE))
	# Willem himself has no mate called Willem.
	GameState.hero = WillemBuddy.PERSON
	_become_mate()
	assert_false(_upgrade.visit())
	assert_true(_said.is_empty())


func test_it_never_runs_twice() -> void:
	_become_mate()
	await _park_bike(5.0)
	assert_true(_upgrade.visit())
	await _wait_seconds(1.4)
	assert_eq(_finished.size(), 1)
	var said := _said.size()
	_messages.clear()
	assert_false(_upgrade.visit())
	await _wait_seconds(1.0)
	assert_eq(_said.size(), said)
	assert_true(_messages.is_empty())
	assert_eq(_finished.size(), 1)
	assert_eq(_events.count(WillemBuddy.EVENT_EBIKE), 1)
	# Also not in a loaded game, with a new part and a bike that already has its motor.
	_upgrade.free()
	_upgrade = _add_upgrade()
	assert_false(_upgrade.visit())
	assert_eq(_said.size(), said)
	# And not without the bike either: Willem has nothing left to ask for.
	await _park_bike(WillemBuddy.DATA.bike_distance + 15.0)
	assert_false(_upgrade.visit())
	assert_eq(_said.size(), said)


func test_walking_into_the_shop_starts_it() -> void:
	var camera: FollowCamera = load("res://player/follow_camera.tscn").instantiate()
	add_child_autofree(camera)
	_player.camera = camera
	camera.follow_player(_player)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = _player
	add_child_autofree(homes)
	_buddy.homes = homes
	_become_mate()
	# First on foot: the bike stands far away.
	await _park_bike(WillemBuddy.DATA.bike_distance + 15.0)
	_player.teleport(homes.get_entrance(WillemBuddy.SHOP), 0.0)
	await homes.enter(WillemBuddy.SHOP)
	assert_eq(homes.get_current_home(), WillemBuddy.SHOP)
	await _wait_seconds(1.0)
	assert_eq(_said, [["BLOM_NO_BIKE"]] as Array[Array])
	await _wait_seconds(1.0)
	assert_eq(_said.size(), 1, "Once per visit")
	await homes.leave()
	await _wait_seconds(0.3)
	assert_eq(_said.size(), 1, "Nothing outside")
	# Then by bike.
	await _park_bike(6.0)
	await homes.enter(WillemBuddy.SHOP)
	await _wait_seconds(2.2)
	assert_eq(_said.size(), 3)
	assert_eq(_said[1], ["BLOM_GREET", "BLOM_PLAN"])
	assert_eq(_finished, [false] as Array[bool])
	assert_true(_owner.is_electric())
	assert_true(homes.is_inside(), "The hero is still in the shop")
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	# Coming back later changes nothing.
	await homes.leave()
	await homes.enter(WillemBuddy.SHOP)
	await _wait_seconds(1.0)
	assert_eq(_said.size(), 3)
	await homes.leave()
	assert_lt(_get_flat_distance(_owner.bike.global_position, BikeUpgrade.get_bike_place().origin), 0.3)


## The real subtitles, with the people for the name of Willem. Returns what was shown: [who, text] per line.
func _add_subtitles() -> Array[Array]:
	var shown: Array[Array] = []
	var people: PeopleManager = load("res://people/people_manager.tscn").instantiate()
	add_child_autofree(people)
	var homes: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	homes.player = _player
	add_child_autofree(homes)
	var missions: Missions = load("res://missions/missions.tscn").instantiate()
	missions.player = _player
	missions.homes = homes
	missions.people = people
	add_child_autofree(missions)
	missions.hud.dialogue.line_shown.connect(func(who: String, text: String) -> void: shown.append([who, text]))
	_buddy.people = people
	_buddy.missions = missions
	return shown


## Waits until Willem is done, the subtitles go on by themselves.
func _wait_until_finished() -> void:
	for i in 6000:
		if not _finished.is_empty():
			return
		await get_tree().physics_frame


func test_with_subtitles_willem_speaks_and_the_hero_waits() -> void:
	var shown := _add_subtitles()
	_become_mate()
	await _park_bike(5.0)
	assert_true(_upgrade.visit())
	await _wait_seconds(0.5)
	assert_true(_buddy.missions.is_talking())
	assert_eq(shown.size(), 1, "The first line stays for a while")
	assert_eq(shown[0], [_buddy.people.get_display_name(WillemBuddy.PERSON), _buddy.missions.get_text(tr("BLOM_GREET"))])
	assert_eq(_player.process_mode, Node.PROCESS_MODE_DISABLED, "The hero waits while Willem talks")
	assert_false(_owner.is_electric())
	assert_false((_upgrade.get_node("Fade/Dark") as ColorRect).visible, "First the words, then the work")
	await _wait_until_finished()
	assert_eq(_finished, [false] as Array[bool])
	var texts: Array[String] = []
	for line in shown:
		texts.append(str(line[1]))
		assert_eq(str(line[0]), _buddy.people.get_display_name(WillemBuddy.PERSON))
	var expected: Array[String] = []
	for key: String in ["BLOM_GREET", "BLOM_PLAN", "BLOM_DONE", "BLOM_DONE_FREE"]:
		expected.append(_buddy.missions.get_text(tr(key)))
	assert_eq(texts, expected)
	assert_eq(_messages, [tr("BLOM_WORKING")] as Array[String], "The lines are subtitles, not messages")
	assert_true(_owner.is_electric())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_false(_buddy.missions.is_talking())


func test_the_hero_is_let_go_when_somebody_else_takes_the_subtitles() -> void:
	_add_subtitles()
	_become_mate()
	await _park_bike(5.0)
	assert_true(_upgrade.visit())
	await _wait_seconds(0.3)
	# Another talk replaces the lines of Willem, so their end never comes.
	_buddy.missions.hud.dialogue.say([{"who": "Kees", "text": "Mooi weer vandaag."}], Callable())
	await _wait_until_finished()
	assert_eq(_finished, [false] as Array[bool], "Willem goes on by himself")
	assert_true(_owner.is_electric())
	assert_eq(_player.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_false(_upgrade.is_busy())


func test_all_texts_are_translated() -> void:
	for key in KEYS:
		assert_ne(tr(key), key, key)
		assert_false(tr(key).contains("\u2013") or tr(key).contains("\u2014"), key)
	assert_string_contains(tr("BLOM_GREET"), "Maat")
	assert_string_contains(tr("BLOM_DONE"), "elektrisch")
	assert_string_contains(tr("BLOM_DONE"), "harder")
	assert_string_contains(tr("BLOM_DONE"), "minder moe")
