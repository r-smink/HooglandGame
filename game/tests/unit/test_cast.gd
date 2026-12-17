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
	assert_eq(Cast.swap_names("Boone, vraag Jorrit wat hij weet.", ["Duitser", "Jorrit"]), "Duitser, vraag Boone wat hij weet.")


func test_possessives_and_compounds() -> void:
	GameState.hero = &"kenn"
	assert_eq(Cast.swap_names("Kenns Melkronde met Boones koeien", ["Kenn"]), "Boones Melkronde met Kenns koeien")
	assert_eq(Cast.swap_names("Een Boonedag", ["Kenn"]), "Een Kenndag")
	assert_eq(Cast.swap_names("Boones koeien", ["Vis"]), "Vis' koeien")
	assert_eq(Cast.swap_names("Boones koeien", ["Cherly"]), "Cherly's koeien")
	assert_eq(Cast.swap_names("Boones koeien", ["Roy"]), "Roys koeien")
	assert_eq(Cast.swap_names("Alesha's tuin", ["Alesha"]), "Boones tuin")
	assert_eq(Cast.swap_names("Een sticker met 'Kenn' erop", ["Kenn"]), "Een sticker met 'Boone' erop")


func test_only_whole_names_are_swapped() -> void:
	GameState.hero = &"roy"
	assert_eq(Cast.swap_names("Edam, Ed. Royaal, Roy!", ["Ed"]), "Edam, Boone. Royaal, Roy!")
	assert_eq(Cast.swap_names("Visser Vis eet vis", ["Vis"]), "Visser Boone eet vis")


func test_names_with_accents_and_special_characters() -> void:
	GameState.hero = &"someone"
	assert_eq(Cast.swap_names("André, Andréa en Boone", ["André"]), "Boone, Andréa en André")
	assert_eq(Cast.swap_names("Éva en Eva", ["Eva"]), "Éva en Boone")
	assert_eq(Cast.swap_names("Zoë, vraag Zo", ["Zo"]), "Zoë, vraag Boone")
	assert_eq(Cast.swap_names("J.R. (de boer) en JXR", ["J.R."]), "Boone (de boer) en JXR")
	assert_eq(Cast.swap_names("Boone en A+(b)", ["A+(b)"]), "A+(b) en Boone")


func test_a_text_with_both_names_keeps_two_names() -> void:
	GameState.hero = &"roy"
	var names: PackedStringArray = ["Ed", "Roy"]
	assert_eq(Cast.swap_names("Boone eerste. Ed tweede. Roy derde.", names), "Ed eerste. Boontje tweede. Boone derde.")
	assert_eq(Cast.swap_names("Pakketjes voor Ed", names), "Pakketjes voor Boone")
	assert_eq(Cast.swap_names("Pakketjes voor Ed", names, true), "Pakketjes voor Boontje")
	assert_eq(Cast.swap_names("Geef Roy een hand", names, true), "Geef Boone een hand")


func test_hero_is_saved() -> void:
	GameState.hero = &"rosan"
	var saved := GameState.to_dictionary()
	GameState.reset()
	assert_eq(GameState.hero, &"boone")
	GameState.from_dictionary(saved)
	assert_eq(GameState.hero, &"rosan")
