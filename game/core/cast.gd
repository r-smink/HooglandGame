class_name Cast
extends RefCounted
## Who plays which role. The hero is one of the playable friends and lives at their own address. Henk, the farmer,
## takes the place of the hero in the hero's own role. Mission data keeps using the role ids: "boone" is always the
## player, and the word "Boone" in a text from the data is the name of the hero.

## Role id of the player in mission data. Never a person and never the hero.
const BOONE: StringName = &"boone"
## The word for the player in texts from the data. It becomes the name of the hero.
const PLAYER_WORD: String = "Boone"
## The farmer, a person in people/data/boone.json. He can never be played.
const HENK: StringName = &"henk"
## The hero when nobody chose one: in tests, automated runs and old saves of Boone.
const DEFAULT_HERO: StringName = &"jorrit"
## Name of who stands in for the own role of the hero: Henk.
const BOONE_NAME: String = "Henk"
## Second name of Henk, for texts that play with the two names of somebody ("Roy is ook Ed").
const BOONE_NICKNAME: String = "Henkie"
## \b does not know letters with accents.
const WORD_START: String = "(?<![\\p{L}\\p{M}\\p{N}_])"
const WORD_END: String = "(?![\\p{L}\\p{M}\\p{N}_])"

static var _patterns: Dictionary[String, RegEx] = {}


static func get_hero() -> StringName:
	return GameState.hero


## True when Henk stands in for the hero. Always, because the hero is never the player role itself.
static func is_swapped() -> bool:
	return GameState.hero != BOONE


## Who is seen and named for a role: the hero for "boone", Henk for the role of the hero.
static func get_actor(role: StringName) -> StringName:
	if role == BOONE:
		return GameState.hero
	return HENK if role == GameState.hero else role


## True for a role that Henk plays in the place of the hero, not for Henk at his farm.
static func is_stand_in(role: StringName) -> bool:
	return role != HENK and get_actor(role) == HENK


## Swaps the names in a text: "Boone" (also as "Boones" or "Boonedag") becomes the hero, and the names of the hero
## become Henk. hero_names are the name on screen and the other name of the hero, the first one replaces "Boone".
## With keep_two_names the first one becomes the nickname of Henk, which also happens in a text that uses both names.
## "Henk" in a text stays Henk.
static func swap_names(text: String, hero_names: PackedStringArray, keep_two_names: bool = false) -> String:
	if not is_swapped() or hero_names.is_empty():
		return text
	var has_two := keep_two_names or uses_two_names(text, hero_names)
	var result := ""
	var from := 0
	for found in _get_pattern(hero_names).search_all(text):
		var boone := found.get_string("boone")
		var other := found.get_string("other")
		var swapped := hero_names[0]
		if boone.is_empty():
			swapped = BOONE_NICKNAME if has_two and other == hero_names[0] else BOONE_NAME
		if not found.get_string("owner").is_empty():
			swapped = get_possessive(swapped)
		result += text.substr(from, found.get_start() - from) + swapped
		from = found.get_end()
	return result + text.substr(from)


## True when a text contains both the name and the nickname of the hero.
static func uses_two_names(text: String, hero_names: PackedStringArray) -> bool:
	if not is_swapped() or hero_names.size() < 2:
		return false
	var used: Dictionary[String, bool] = {}
	for found in _get_pattern(hero_names).search_all(text):
		if not found.get_string("other").is_empty():
			used[found.get_string("other")] = true
	return used.size() > 1


## "Henks", "Cherly's", "Vis'".
static func get_possessive(person_name: String) -> String:
	var end := person_name.right(1).to_lower()
	if end in ["s", "x", "z"]:
		return person_name + "'"
	var is_open := end in ["a", "i", "o", "u"]
	if end == "y":
		is_open = person_name.right(2).left(1).to_lower() not in ["a", "e", "o", "u"]
	return person_name + ("'s" if is_open else "s")


static func _get_pattern(hero_names: PackedStringArray) -> RegEx:
	var key := "|".join(hero_names)
	if not _patterns.has(key):
		var others := Array(hero_names).filter(func(hero_name: String) -> bool: return not hero_name.is_empty())
		# The longest name first, in case one name starts with the other.
		others.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		var owner := "['\u2019]?s" + WORD_END
		var word_end := "(?=%s|%s)" % [owner, WORD_END]
		_patterns[key] = RegEx.create_from_string("%s(?:(?<boone>%s)(?:%s|(?=\\p{Ll}{2}))|(?<other>%s)%s)(?<owner>%s)?" % [
			WORD_START, PLAYER_WORD, word_end, "|".join(others.map(_escape)), word_end, owner])
	return _patterns[key]


static func _escape(text: String) -> String:
	var result := ""
	for character in text:
		result += "\\" + character if character in "\\^$.|?*+()[]{}-/#" else character
	return result
