extends GutTest
## Choosing who to be at a new game, and keeping that choice in the saved game.

const FILE: String = "user://test_hero/auto.json"

var _people: Dictionary[StringName, Dictionary] = {
	&"anna": {"id": "anna", "name": "Anna", "nickname": "Bakker", "kind": "adult", "playable": true,
		"household": "anna", "look": {"height": 1.7}},
	&"kid": {"id": "kid", "name": "Kid", "kind": "child", "playable": true},
	&"bob": {"id": "bob", "name": "Bob", "kind": "adult", "playable": true, "look": {}},
	&"extra": {"id": "extra", "name": "Extra", "kind": "adult"},
}


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameState.reset()
	SaveGame.delete(FILE)
	if DirAccess.dir_exists_absolute(FILE.get_base_dir()):
		DirAccess.remove_absolute(FILE.get_base_dir())


func _open(people: Dictionary[StringName, Dictionary], first: StringName = Cast.DEFAULT_HERO) -> HeroSelect:
	var scene: PackedScene = load("res://ui/hero_select.tscn")
	var screen: HeroSelect = add_child_autofree(scene.instantiate())
	screen.open(people, first)
	return screen


func _press(action: StringName) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = is_down
		get_viewport().push_input(event)


func test_choices_are_the_playable_adults() -> void:
	assert_eq(HeroSelect.get_choices(_people), [&"anna", &"bob"] as Array[StringName])


func test_eight_friends_and_no_boone_or_henk() -> void:
	var people := PeopleManager.load_people()
	var choices := HeroSelect.get_choices(people)
	assert_eq(choices.size(), 8)
	for id: StringName in [&"jorrit", &"wouter", &"rick", &"jurn", &"colin", &"roy", &"kenn", &"mitch"]:
		assert_has(choices, id)
	assert_does_not_have(choices, Cast.BOONE)
	assert_does_not_have(choices, Cast.HENK)
	assert_has(choices, Cast.DEFAULT_HERO)
	for id in choices:
		assert_false(HeroSelect.get_look(id, people).is_empty(), id)


func test_every_button_fits_on_the_screen() -> void:
	var screen := _open(PeopleManager.load_people())
	await wait_process_frames(3)
	var margin: Control = screen.get_node("%Margin")
	var size := margin.get_combined_minimum_size()
	assert_lte(size.x, 1920.0)
	assert_lte(size.y, 1080.0)
	var heroes: GridContainer = screen.get_node("%Heroes")
	assert_eq(heroes.get_child_count(), 8)
	for button in heroes.get_children():
		for label in button.find_children("*", "Label", true, false):
			assert_false((label as Label).text.contains("Boone"), "No Boone on the screen")
	assert_eq(heroes.get_child_count() % heroes.columns, 0, "No gaps in the last row")


func test_screen_is_only_for_a_new_game() -> void:
	var plain := LaunchOptions.from_args([])
	assert_true(HeroSelect.is_needed(plain, true, false), "new game")
	assert_false(HeroSelect.is_needed(plain, true, true), "continued game")
	assert_false(HeroSelect.is_needed(plain, false, false), "tests and automated runs")
	assert_false(HeroSelect.is_needed(LaunchOptions.from_args(["--hero=rick"]), true, false), "hero from the options")
	var photo := LaunchOptions.from_args(["--select", "--hero=rick", "--screenshot=a.png"])
	assert_true(HeroSelect.is_needed(photo, false, false), "photo of the screen")
	assert_eq(photo.hero, &"rick")
	assert_false(HeroSelect.is_needed(photo, true, true), "never changes the hero of a saved game")


func test_choosing_with_the_keyboard() -> void:
	var screen := _open(_people)
	watch_signals(screen)
	assert_true(get_tree().paused)
	assert_eq(screen.get_current(), &"anna", "the first choice when the default hero is not there")
	# The arrows need the places of the buttons.
	await wait_process_frames(3)
	_press(&"ui_right")
	assert_eq(screen.get_current(), &"bob")
	_press(&"ui_left")
	assert_eq(screen.get_current(), &"anna")
	assert_eq((screen.get_node("%HeroName") as Label).text, "Bakker", "The nickname comes first")
	assert_eq((screen.get_node("%HeroRealName") as Label).text, "Anna", "The real name is small below it")
	var trade := (screen.get_node("%Trade") as Label).text
	assert_string_contains(trade, "Anna")
	assert_string_contains(trade, "Henk")
	assert_false(trade.contains("Boone"))
	_press(&"ui_accept")
	assert_signal_not_emitted(screen, "chosen")
	assert_true((screen.get_node("%Start") as Button).has_focus())
	_press(&"ui_up")
	assert_eq(screen.get_current(), &"anna")
	_press(&"ui_accept")
	_press(&"ui_accept")
	assert_signal_emitted_with_parameters(screen, "chosen", [&"anna"])
	assert_false(get_tree().paused)
	assert_false(screen.visible)


func test_escape_does_not_leave_the_screen() -> void:
	var screen := _open(_people, &"bob")
	_press(&"release_mouse")
	assert_true(screen.visible)
	assert_true(get_tree().paused)
	assert_eq(screen.get_current(), &"bob")


func test_figure_belongs_to_the_choice() -> void:
	var screen := _open(_people, &"nobody")
	await wait_process_frames(2)
	var pivot: Node3D = screen.get_node("%Pivot")
	assert_true(pivot.get_child(0) is PersonVisual, "a friend for an unknown hero")
	assert_eq(screen.get_current(), &"anna")
	screen.show_hero(&"bob")
	await wait_process_frames(2)
	assert_eq(pivot.get_child_count(), 1)
	assert_true(pivot.get_child(0) is PersonVisual)


func test_unknown_hero_becomes_the_default_hero() -> void:
	assert_eq(HeroSelect.get_valid_hero(&"anna", _people), &"anna")
	for id: StringName in [&"nobody", &"kid", &"extra", &"", &"boone", &"henk"]:
		assert_eq(HeroSelect.get_valid_hero(id, _people), Cast.DEFAULT_HERO, id)
	var people := PeopleManager.load_people()
	for id: StringName in [&"boone", &"henk", &"rosan"]:
		assert_eq(HeroSelect.get_valid_hero(id, people), Cast.DEFAULT_HERO, id)


func test_the_real_screen_starts_with_the_default_hero() -> void:
	var screen := _open(PeopleManager.load_people(), Cast.BOONE)
	assert_eq(screen.get_current(), Cast.DEFAULT_HERO, "main.gd still passes boone without --hero")
	assert_false((screen.get_node("%HeroName") as Label).text.contains("Boone"))


func test_henk_takes_the_place_of_the_choice() -> void:
	GameState.hero = &"jorrit"
	assert_eq(Cast.get_actor(Cast.BOONE), &"jorrit")
	assert_eq(Cast.get_actor(&"jorrit"), Cast.HENK)


func _make_save_game() -> SaveGame:
	var save_game: SaveGame = autofree(SaveGame.new())
	var scene: PackedScene = load("res://player/player.tscn")
	save_game.player = add_child_autofree(scene.instantiate())
	save_game.path = FILE
	save_game.enabled = true
	return save_game


func test_choice_is_saved_before_the_first_step() -> void:
	var first := _make_save_game()
	assert_false(first.load_state())
	assert_false(first.is_loaded())
	GameState.hero = &"mitch"
	first.player.global_position = Vector3(3, 0, 4)
	assert_true(first.save_start())
	GameState.reset()
	var second := _make_save_game()
	assert_true(second.load_state())
	assert_true(second.is_loaded())
	assert_eq(GameState.hero, &"mitch")
	assert_eq(second.get_player_start().origin, Vector3(3, 0, 4))


func test_nothing_is_saved_before_the_choice() -> void:
	var save_game := _make_save_game()
	assert_false(save_game.save())
	assert_false(SaveGame.has_save(FILE))


func test_old_save_without_a_hero_is_the_default_hero() -> void:
	var save_game := _make_save_game()
	save_game.save_start()
	var data := SaveGame.read_file(FILE)
	assert_false((data["state"]["extra"] as Dictionary).has("hero"))
	GameState.hero = &"rick"
	save_game.load_state()
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)


func test_old_save_of_boone_is_the_default_hero() -> void:
	var save_game := _make_save_game()
	# What a game played as Boone wrote.
	GameState.extra["hero"] = "boone"
	GameState.finished_missions[&"story_01"] = true
	save_game.save_start()
	assert_eq(SaveGame.read_file(FILE)["state"]["extra"]["hero"], "boone")
	GameState.reset()
	assert_true(save_game.load_state())
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	assert_true(GameState.is_finished(&"story_01"), "the progress stays")
	assert_eq(HeroSelect.get_valid_hero(GameState.hero, PeopleManager.load_people()), Cast.DEFAULT_HERO)


## main.gd checks the hero of a save with get_valid_hero(), the rest of the game stays as it was.
func test_old_save_with_a_hero_who_cannot_be_chosen_goes_on_as_the_default_hero() -> void:
	var people := PeopleManager.load_people()
	for id: StringName in [&"rosan", &"gerard", &"kevin"]:
		var save_game := _make_save_game()
		GameState.reset()
		GameState.hero = id
		GameState.finished_missions[&"story_01"] = true
		GameState.earn(25.0)
		save_game.save_start()
		GameState.reset()
		assert_true(save_game.load_state(), id)
		GameState.hero = HeroSelect.get_valid_hero(GameState.hero, people)
		assert_eq(GameState.hero, Cast.DEFAULT_HERO, id)
		assert_true(GameState.is_finished(&"story_01"))
		assert_eq(GameState.get_euros(), GameState.START_EUROS + 25.0)


func test_new_game_forgets_the_hero() -> void:
	var scene: PackedScene = load("res://economy/economy.tscn")
	var economy: Economy = autofree(scene.instantiate())
	economy.save_game = _make_save_game()
	GameState.hero = &"rick"
	economy.save_game.save_start()
	economy.start_new_game()
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	assert_false(SaveGame.has_save(FILE))
	assert_false(economy.save_game.save(), "the old game is not saved again")
