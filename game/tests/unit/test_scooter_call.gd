extends GutTest
## The tuning of the scooter (scooter_06) starts when the hero calls the helper with the phone: Colin, or Roy when
## Colin is the hero. Then the helper comes over, they talk, the tuning game is won and the scooter works.

class FakePeople:
	extends PeopleManager


	func get_person_position(_id: StringName) -> Vector3:
		return Vector3.INF


	func get_display_name(id: StringName) -> String:
		return String(id).capitalize()


const TUNING: StringName = &"scooter_06"
const BEFORE: Array[String] = [
	"story_02", "story_06", "story_10", "story_13", "story_14", "scooter_01", "scooter_02", "scooter_03", "scooter_04",
	"scooter_05",
]

var _root: Node3D = null
var _missions: Missions = null
var _people: FakePeople = null
var _parts: ScooterParts = null
var _hero: StringName = &""


func before_all() -> void:
	_hero = GameState.hero


func before_each() -> void:
	GameState.reset()
	GameState.hero = Cast.DEFAULT_HERO


func after_all() -> void:
	GameState.reset()
	GameState.hero = _hero


## Builds the missions for the hero that plays now, with the scooter part and the calls of friends.
func _build() -> void:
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
	player.global_position = Vector3(50, 0, 50)
	var parts: GameParts = autofree(GameParts.new())
	parts.missions = _missions
	var calls := FriendCalls.new()
	calls.setup(parts)
	_root.add_child(calls)
	_parts = ScooterParts.new()
	_parts.setup(parts)
	_root.add_child(_parts)


func _make_ready(with_story: bool) -> void:
	GameState.set_flag(ScooterParts.WRECK_FLAG)
	for number in range(1, 6):
		GameState.set_flag(ScooterParts.get_part_flag(number))
	for id: String in BEFORE:
		GameState.finished_missions[StringName(id)] = true
	if with_story:
		GameState.finished_missions[&"story_16"] = true


func _skip_talk() -> void:
	while _missions.is_talking():
		_missions.hud.dialogue.call("_next")


func test_calling_colin_too_early_is_just_a_chat() -> void:
	_make_ready(false)
	_build()
	assert_false(_parts.can_start_by_call(&"colin"))
	PhoneCalls.call_person(&"colin", null)
	assert_null(_missions.run)


func test_calling_colin_starts_the_tuning_and_he_comes_over() -> void:
	_make_ready(true)
	_build()
	assert_false(_parts.can_start_by_call(&"roy"), "Roy is not the helper of this hero")
	assert_true(_parts.can_start_by_call(&"colin"))
	PhoneCalls.call_person(&"colin", null)
	assert_false(PhoneCalls.is_calling(), "The scooter took the call")
	assert_not_null(_missions.run)
	assert_eq(str(_missions.run.mission["id"]), String(TUNING))
	assert_true(_missions.is_talking(), "Colin answers")
	_skip_talk()
	assert_eq(_people.get_place(&"colin"), "scooter_helper", "He comes to the scooter")
	assert_eq(_missions.run.get_type(), "talk")
	EventBus.person_talked.emit(&"colin")
	_skip_talk()
	assert_eq(_missions.run.get_type(), "event")
	assert_eq(str(_missions.run.get_step()["minigame"]), "scooter_tune")
	EventBus.game_event.emit(&"minigame_won", {"game": "scooter_tune"})
	_skip_talk()
	assert_null(_missions.run)
	assert_true(GameState.is_finished(TUNING))
	assert_true(GameState.has_flag(ScooterParts.FLAG))
	assert_true(ScooterParts.is_tuned())
	assert_false(ScooterParts.has_wreck())


func test_colin_as_hero_calls_roy() -> void:
	GameState.hero = &"colin"
	_make_ready(true)
	_build()
	assert_false(_parts.can_start_by_call(&"colin"))
	assert_true(_parts.can_start_by_call(&"roy"))
	assert_true(_parts.take_call(&"roy"))
	assert_eq(str(_missions.run.mission["id"]), String(TUNING))
	_skip_talk()
	assert_eq(_people.get_place(&"roy"), "scooter_helper")
	assert_eq(str(_missions.run.get_step()["person"]), "roy")


func test_a_running_mission_keeps_the_call() -> void:
	_make_ready(true)
	_build()
	_missions.start_mission({"id": "t", "title": "T", "intro": [], "outro": [], "reward": {},
		"steps": [{"type": "goto", "at": [0, 0], "text": "Ga"}]})
	assert_false(_parts.can_start_by_call(&"colin"))
	assert_false(_parts.take_call(&"colin"))
	assert_eq(str(_missions.run.mission["id"]), "t")
