extends GutTest


func after_each() -> void:
	GameState.reset()


func test_boone_is_the_default() -> void:
	assert_eq(GameState.hero, &"boone")
	assert_eq(Cast.get_actor(&"jorrit"), &"jorrit")
	assert_eq(Cast.swap_names("Ha Boone!", ["Boone"]), "Ha Boone!")


func test_hero_and_boone_trade_places() -> void:
	GameState.hero = &"jorrit"
	assert_eq(Cast.get_actor(&"boone"), &"jorrit")
	assert_eq(Cast.get_actor(&"jorrit"), &"boone")
	assert_eq(Cast.get_actor(&"rosan"), &"rosan")
	assert_eq(Cast.swap_names("Boone, vraag Jorrit. Duitser weet het.", ["Jorrit", "Duitser"]),
			"Jorrit, vraag Boone. Boone weet het.")


func test_hero_is_saved() -> void:
	GameState.hero = &"rosan"
	var saved := GameState.to_dictionary()
	GameState.reset()
	assert_eq(GameState.hero, &"boone")
	GameState.from_dictionary(saved)
	assert_eq(GameState.hero, &"rosan")
