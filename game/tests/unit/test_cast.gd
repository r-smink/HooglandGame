extends GutTest
## Who plays which role: the hero is one of the friends, and Henk, the farmer, takes the own role of the hero.


func after_each() -> void:
	GameState.reset()


func test_the_default_hero_is_jorrit() -> void:
	assert_eq(Cast.DEFAULT_HERO, &"jorrit")
	assert_eq(GameState.hero, Cast.DEFAULT_HERO, "nobody chose")
	assert_true(Cast.is_swapped(), "Henk always stands in")
	assert_eq(Cast.get_actor(&"boone"), &"jorrit")
	assert_eq(Cast.get_actor(&"jorrit"), Cast.HENK)
	assert_eq(Cast.get_actor(&"rosan"), &"rosan")


func test_boone_is_never_the_hero() -> void:
	GameState.hero = Cast.BOONE
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	assert_ne(Cast.get_actor(Cast.BOONE), Cast.BOONE)


func test_hero_and_henk_trade_places() -> void:
	GameState.hero = &"rick"
	assert_eq(Cast.get_actor(&"boone"), &"rick")
	assert_eq(Cast.get_actor(&"rick"), &"henk")
	assert_eq(Cast.get_actor(&"henk"), &"henk", "Henk at the farm stays Henk")
	assert_eq(Cast.get_actor(&"jorrit"), &"jorrit")
	assert_true(Cast.is_stand_in(&"rick"))
	assert_false(Cast.is_stand_in(&"henk"))
	assert_false(Cast.is_stand_in(&"jorrit"))
	assert_eq(Cast.swap_names("Boone, vraag Pagga wat hij weet.", ["Pagga", "Rick"]), "Pagga, vraag Henk wat hij weet.")


func test_boone_in_texts_is_the_hero_and_henk_stays_henk() -> void:
	GameState.hero = &"jorrit"
	var names: PackedStringArray = ["Duitser", "Jorrit"]
	assert_eq(Cast.swap_names("Ha Boone! Henk zoekt je.", names), "Ha Duitser! Henk zoekt je.")
	assert_eq(Cast.swap_names("Henk en Jorrit", names), "Henk en Henk", "the hero's own role is Henk")
	assert_eq(Cast.swap_names("Henks koeien en Boones trekker", names), "Henks koeien en Duitsers trekker")


func test_possessives_and_compounds() -> void:
	GameState.hero = &"kenn"
	assert_eq(Cast.swap_names("Kenns Melkronde met Boones koeien", ["Kenn"]), "Henks Melkronde met Kenns koeien")
	assert_eq(Cast.swap_names("Een Boonedag", ["Kenn"]), "Een Kenndag")
	assert_eq(Cast.swap_names("Boones koeien", ["Vis"]), "Vis' koeien")
	assert_eq(Cast.swap_names("Boones koeien", ["Cherly"]), "Cherly's koeien")
	assert_eq(Cast.swap_names("Boones koeien", ["Roy"]), "Roys koeien")
	assert_eq(Cast.swap_names("Alesha's tuin", ["Alesha"]), "Henks tuin")
	assert_eq(Cast.swap_names("Een sticker met 'Kenn' erop", ["Kenn"]), "Een sticker met 'Henk' erop")


func test_only_whole_names_are_swapped() -> void:
	GameState.hero = &"roy"
	assert_eq(Cast.swap_names("Edam, Ed. Royaal, Roy!", ["Ed"]), "Edam, Henk. Royaal, Roy!")
	assert_eq(Cast.swap_names("Visser Vis eet vis", ["Vis"]), "Visser Henk eet vis")
	assert_eq(Cast.swap_names("Boonen en Boonekamp", ["Ed"]), "Boonen en Edkamp", "a compound with two small letters")


func test_names_with_accents_and_special_characters() -> void:
	GameState.hero = &"someone"
	assert_eq(Cast.swap_names("André, Andréa en Boone", ["André"]), "Henk, Andréa en André")
	assert_eq(Cast.swap_names("Éva en Eva", ["Eva"]), "Éva en Henk")
	assert_eq(Cast.swap_names("Zoë, vraag Zo", ["Zo"]), "Zoë, vraag Henk")
	assert_eq(Cast.swap_names("J.R. (de boer) en JXR", ["J.R."]), "Henk (de boer) en JXR")
	assert_eq(Cast.swap_names("Boone en A+(b)", ["A+(b)"]), "A+(b) en Henk")


func test_a_text_with_both_names_keeps_two_names() -> void:
	GameState.hero = &"roy"
	var names: PackedStringArray = ["Ed", "Roy"]
	assert_eq(Cast.swap_names("Boone eerste. Ed tweede. Roy derde.", names), "Ed eerste. Henkie tweede. Henk derde.")
	assert_eq(Cast.swap_names("Pakketjes voor Ed", names), "Pakketjes voor Henk")
	assert_eq(Cast.swap_names("Pakketjes voor Ed", names, true), "Pakketjes voor Henkie")
	assert_eq(Cast.swap_names("Geef Roy een hand", names, true), "Geef Henk een hand")


func test_hero_is_saved() -> void:
	GameState.hero = &"rosan"
	var saved := GameState.to_dictionary()
	GameState.reset()
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	GameState.from_dictionary(saved)
	assert_eq(GameState.hero, &"rosan")


func test_a_save_of_boone_goes_on_as_the_default_hero() -> void:
	GameState.hero = &"mitch"
	var saved := GameState.to_dictionary()
	(saved["extra"] as Dictionary)["hero"] = "boone"
	GameState.reset()
	GameState.from_dictionary(saved)
	assert_eq(GameState.hero, Cast.DEFAULT_HERO)
	assert_eq(GameState.extra["hero"], String(Cast.DEFAULT_HERO), "saved as the default hero from now on")
	(saved["extra"] as Dictionary).erase("hero")
	GameState.from_dictionary(saved)
	assert_eq(GameState.hero, Cast.DEFAULT_HERO, "a save from before the choice")
