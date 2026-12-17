class_name Cast
extends RefCounted
## Who plays which role. The chosen hero becomes the farmer, and Boone takes the place of the hero.
## Mission data keeps using the role ids: "boone" is always the player.

const BOONE: StringName = &"boone"


static func get_hero() -> StringName:
	return GameState.hero


## True when Boone stands in for somebody else.
static func is_swapped() -> bool:
	return GameState.hero != BOONE


## Who is seen and named for a role: the hero for "boone", Boone for the role of the hero.
static func get_actor(role: StringName) -> StringName:
	if role == BOONE:
		return GameState.hero
	return BOONE if role == GameState.hero else role


## Swaps the names in a text. hero_names are the name and the nickname of the hero, the first one replaces "Boone".
static func swap_names(text: String, hero_names: PackedStringArray) -> String:
	if not is_swapped() or hero_names.is_empty():
		return text
	var pattern := RegEx.create_from_string("\\b(Boone|%s)\\b" % "|".join(hero_names))
	var result := ""
	var from := 0
	for found in pattern.search_all(text):
		result += text.substr(from, found.get_start() - from)
		result += hero_names[0] if found.get_string() == "Boone" else "Boone"
		from = found.get_end()
	return result + text.substr(from)
