class_name ResidentLooks
extends RefCounted
## Random looks of fictional adults. The same number always gives the same person.

const SKINS: Array[String] = ["f0c9a8", "e8b994", "e0ae88", "d39a72", "b87f58", "9a6642", "7a4d31", "5e3a26"]
const HAIRS: Array[String] = ["2a211c", "3b2a20", "5a4030", "7a563a", "a47b4c", "c9a468", "8a3f24"]
const GRAY_HAIRS: Array[String] = ["8c8a87", "b4b1ac", "d8d5cf"]
const TOPS: Array[String] = ["4f7a94", "a84b43", "5c7a4e", "d2a13c", "6c5a86", "3d4754", "c9c2b4", "b96b3c", "38706c",
	"8f3f5a", "7d8a95", "2f3f66"]
const BOTTOMS: Array[String] = ["35455c", "2b303a", "6a5a48", "4c5a4a", "83796a", "1f2733", "5b6b80"]
const SHOES: Array[String] = ["5b4232", "2a2a2c", "d8d4cc", "7a3b34", "48566a"]
const HAIR_STYLES: Array[String] = ["short", "short", "short", "curly", "long", "ponytail", "bun"]
const BUILDS: Array[String] = ["slim", "regular", "regular", "broad"]
const PATTERNS: Array[String] = ["none", "none", "none", "plaid", "stripes"]
const HATS: Array[String] = ["cap", "beanie"]


static func create(number: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = hash("resident %d" % number)
	var hair_style := _pick(HAIR_STYLES, random)
	var has_short_hair := hair_style in ["short", "curly"]
	var is_old := random.randf() < 0.3
	var look := {
		"skin": _pick(SKINS, random),
		"hair": _pick(GRAY_HAIRS if is_old else HAIRS, random),
		"hair_style": hair_style,
		"top": _pick(TOPS, random),
		"top_style": _pick(PersonBuilder.TOP_STYLES, random),
		"bottom": _pick(BOTTOMS, random),
		"shoes": _pick(SHOES, random),
		"build": _pick(BUILDS, random),
		"height": snappedf(random.randf_range(1.68, 1.92) if has_short_hair else random.randf_range(1.58, 1.80), 0.01),
		"glasses": random.randf() < (0.45 if is_old else 0.2),
		"beard": has_short_hair and random.randf() < 0.3,
		"pattern": _pick(PATTERNS, random),
	}
	if random.randf() < 0.2:
		look["hat"] = _pick(HATS, random)
		look["hat_color"] = _pick(PersonVisual.HAT_COLORS, random)
	return look


static func _pick(options: Array[String], random: RandomNumberGenerator) -> String:
	return options[random.randi() % options.size()]
