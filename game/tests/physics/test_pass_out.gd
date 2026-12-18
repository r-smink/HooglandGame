extends GutTest
## Losing all health in the real world: on the street, indoors, in the car and during a dialogue.

var _main: Node = null
var _player: Player = null
var _missions: Missions = null
var _homes: HomeManager = null


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()


func _start(hero: StringName) -> bool:
	if not FileAccess.file_exists("res://world/generated/world.json"):
		pass_test("No generated world")
		return false
	GameState.hero = hero
	var scene: PackedScene = load("res://core/main.tscn")
	_main = add_child_autofree(scene.instantiate())
	_player = _main.get_node("%Player")
	await wait_until(func() -> bool: return not _main.get("_is_travelling"), 60.0)
	_missions = _main.get("_missions")
	_homes = _main.get("_homes")
	await wait_seconds(0.5)
	return true


func _pass_out() -> void:
	await wait_seconds(_player.data.safe_seconds + 0.5)
	EventBus.player_hurt.emit(500.0, &"test")
	assert_true(_player.is_down)
	await wait_until(func() -> bool: return _player.can_act(), 60.0)
	assert_true(_player.can_act())
	assert_eq(_player.health.get_ratio(), 1.0)
	assert_false(_player.is_driving())
	assert_false(_homes.is_inside())
	assert_almost_eq(_player.global_position.y, 0.0, 0.5)
	await wait_seconds(0.5)
	assert_true(_player.is_on_floor())


func _get_distance(at: Vector3) -> float:
	return Vector2(_player.global_position.x - at.x, _player.global_position.z - at.z).length()


## Boone is no hero any more: such a game goes on as the default hero, who wakes up at his own home.
func test_a_game_of_boone_wakes_up_at_the_home_of_the_default_hero() -> void:
	if not await _start(Cast.BOONE):
		return
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	var home := HomeManager.get_home_start(Cast.DEFAULT_HERO).origin
	var mission := _missions.book.by_id[&"story_01"]
	_missions.start_mission(mission)
	assert_not_null(_missions.run)
	assert_true(_missions.hud.dialogue.visible)
	await _pass_out()
	assert_lt(_get_distance(home), 3.0)
	assert_null(_missions.run, "The mission is over")
	assert_false(_missions.hud.dialogue.visible)
	assert_true(_missions.book.get_available().has(mission), "And can be done again")
	assert_eq(GameState.get_euros(), 45.0)

	# In a moving car on the farm of Henk, far from home. The car stays behind.
	var car: RaycastVehicle = _main.get_node("%Hatchback")
	var at := WorldPoints.resolve(&"farm_house").origin
	assert_gt(at.distance_to(home), 100.0)
	await _main.call("_travel", Transform3D(Basis.IDENTITY, at))
	car.teleport(Transform3D(Basis.IDENTITY, at + Vector3(4.0, 0.3, 0.0)))
	await wait_seconds(0.5)
	at = car.global_position
	_player.enter_vehicle(car)
	assert_true(_player.is_driving())
	await _pass_out()
	assert_lt(_get_distance(home), 3.0)
	assert_lt(car.global_position.distance_to(at), 30.0)
	assert_false(car.has_driver)


func test_hero_wakes_up_at_home() -> void:
	if not await _start(&"jorrit"):
		return
	var door := _homes.get_entrance(&"rodel")
	_player.global_position = _homes.get_entrance(&"kenn") + Vector3.UP * 0.3
	await _homes.enter(&"kenn")
	assert_true(_homes.is_inside())
	await _pass_out()
	assert_lt(_get_distance(door), 6.0)
