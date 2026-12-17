class_name Cast
extends RefCounted
## Who plays which role. The chosen hero becomes the farmer, and Boone takes the place of the hero.
## Mission data keeps using the role ids: "boone" is always the player.

const BOONE: StringName = &"boone"
const BOONE_NAME: String = "Boone"
## Second name of Boone, for texts that play with the two names of somebody ("Roy is ook Ed").
const BOONE_NICKNAME: String = "Boontje"
## \b does not know letters with accents.
const WORD_START: String = "(?<![\\p{L}\\p{M}\\p{N}_])"
const WORD_END: String = "(?![\\p{L}\\p{M}\\p{N}_])"

static var _patterns: Dictionary[String, RegEx] = {}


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


## Swaps the names in a text, also as "Boones" or "Boonedag". hero_names are the name on screen and the other name
## of the hero, the first one replaces "Boone". With keep_two_names the first one becomes the nickname of Boone,
## which also happens in a text that uses both names.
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


## "Boones", "Cherly's", "Vis'".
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
			WORD_START, BOONE_NAME, word_end, "|".join(others.map(_escape)), word_end, owner])
	return _patterns[key]


static func _escape(text: String) -> String:
	var result := ""
	for character in text:
		result += "\\" + character if character in "\\^$.|?*+()[]{}-/#" else character
	return result
