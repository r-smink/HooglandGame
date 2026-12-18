extends Minigame
## Checking wristbands at the gate of the Dorpsfeest. Visitors come one by one with a wristband, an age and maybe
## a drink of their own. Let them through (A, left arrow, or the button) or stop them (D, right arrow, or the button).
## Inside may: a purple wristband, 18 or older, no drink of their own. A few mistakes are allowed; Robert warns
## before the last one. Texts and numbers are in festival/data/wristbands.json.
## params: "visitors" (count), "mistakes" (allowed), "seed".

const FILE: String = "res://festival/data/wristbands.json"
const PANEL_SIZE := Vector2(760, 470)
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.9)
const CARD_COLOR := Color(0.95, 0.93, 0.88)
const INK := Color(0.12, 0.12, 0.14)
const PASS_COLOR := Color(0.25, 0.7, 0.35)
const STOP_COLOR := Color(0.82, 0.25, 0.22)
const TEXT_COLOR := Color(1, 1, 1)
const DIM_COLOR := Color(0.75, 0.78, 0.82)
const BUTTON_SIZE := Vector2(250, 56)
const FEEDBACK_SECONDS: float = 1.6

static var _data: Dictionary = {}

var visitors: Array[Dictionary] = []
## The visitor at the gate now.
var turn: int = 0
var mistakes: int = 0
var correct: int = 0
## What the last choice was worth, shown for a moment.
var feedback: String = ""
var is_warned: bool = false

var _feedback_left: float = 0.0
var _feedback_good: bool = true
var _random := RandomNumberGenerator.new()
var _pass_rect := Rect2()
var _stop_rect := Rect2()


static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_data = parsed if parsed is Dictionary else {}
	return _data


## True when this visitor may go in.
static func may_enter(visitor: Dictionary) -> bool:
	return bool(visitor.get("band_ok", false)) and int(visitor.get("age", 0)) >= int(get_data().get("min_age", 18)) \
			and bool(visitor.get("drink_ok", false))


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	visitors = make_visitors(int(get_number("visitors", float(get_data().get("visitors", 8)))))


func get_allowed_mistakes() -> int:
	return int(get_number("mistakes", float(get_data().get("mistakes", 2))))


## The visitor at the gate, empty when everybody had a turn.
func get_visitor() -> Dictionary:
	return visitors[turn] if turn < visitors.size() else {}


## A line of visitors. About half of them have one thing wrong: the band, the age or a drink.
func make_visitors(count: int) -> Array[Dictionary]:
	var data := get_data()
	var bands: Array = data.get("bands", [])
	var good_bands := bands.filter(func(band: Dictionary) -> bool: return band.get("ok", false))
	var bad_bands := bands.filter(func(band: Dictionary) -> bool: return not band.get("ok", false))
	var drinks: Array = data.get("drinks", [])
	var no_drinks := drinks.filter(func(drink: Dictionary) -> bool: return drink.get("ok", false))
	var own_drinks := drinks.filter(func(drink: Dictionary) -> bool: return not drink.get("ok", false))
	var names: Array = data.get("names", ["Bezoeker"])
	var lines: Array = data.get("lines", [""])
	var min_age := int(data.get("min_age", 18))
	var result: Array[Dictionary] = []
	for index in maxi(count, 1):
		var band: Dictionary = _pick(good_bands)
		var drink: Dictionary = _pick(no_drinks)
		var age := _random.randi_range(min_age, 74)
		var problem := ""
		if _random.randf() < float(data.get("problem_share", 0.5)):
			problem = ["band", "age", "drink"][_random.randi_range(0, 2)]
		if problem == "band" and not bad_bands.is_empty():
			band = _pick(bad_bands)
		elif problem == "age":
			age = _random.randi_range(maxi(min_age - 4, 12), min_age - 1)
		elif problem == "drink" and not own_drinks.is_empty():
			drink = _pick(own_drinks)
		result.append({
			"name": str(names[_random.randi_range(0, names.size() - 1)]),
			"line": str(lines[(index + _random.randi_range(0, lines.size() - 1)) % lines.size()]),
			"age": age,
			"band": str(band.get("text", "")), "band_ok": bool(band.get("ok", false)), "band_why": str(band.get("why", "")),
			"drink": str(drink.get("text", "")), "drink_ok": bool(drink.get("ok", false)),
		})
	return result


func _pick(options: Array) -> Dictionary:
	return options[_random.randi_range(0, options.size() - 1)] if not options.is_empty() else {}


## The hero decides about the visitor at the gate. Returns true for the right choice.
func decide(let_through: bool) -> bool:
	if is_over or turn >= visitors.size():
		return false
	var visitor := visitors[turn]
	var is_right := may_enter(visitor) == let_through
	var data := get_data()
	if is_right:
		correct += 1
		feedback = str(data.get("good_pass" if let_through else "good_stop", ""))
		if not let_through:
			feedback += " " + _get_reason(visitor)
	else:
		mistakes += 1
		feedback = str(data.get("bad_pass" if let_through else "bad_stop", ""))
		if let_through:
			feedback += " " + _get_reason(visitor)
	_feedback_good = is_right
	_feedback_left = FEEDBACK_SECONDS
	turn += 1
	if mistakes > get_allowed_mistakes():
		EventBus.message_requested.emit(str(data.get("lose", "")))
		end(false)
		return is_right
	if not is_right and mistakes == get_allowed_mistakes() and not is_warned:
		is_warned = true
		feedback = str(data.get("warning", ""))
		EventBus.message_requested.emit(feedback)
	if turn >= visitors.size():
		EventBus.message_requested.emit(str(data.get("win", "")))
		end(true)
	return is_right


## Why a visitor may not go in, empty when nothing is wrong.
func _get_reason(visitor: Dictionary) -> String:
	var data := get_data()
	if not bool(visitor.get("band_ok", false)):
		return str(visitor.get("band_why", ""))
	if int(visitor.get("age", 0)) < int(data.get("min_age", 18)):
		return str(data.get("young_why", ""))
	if not bool(visitor.get("drink_ok", false)):
		return str(data.get("drink_why", ""))
	return ""


func update_game(delta: float) -> void:
	_feedback_left = maxf(_feedback_left - delta, 0.0)
	if Input.is_action_just_pressed("move_left"):
		decide(true)
	elif Input.is_action_just_pressed("move_right"):
		decide(false)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pass_rect.has_point(click.position):
		decide(true)
		accept_event()
	elif _stop_rect.has_point(click.position):
		decide(false)
		accept_event()


func _draw() -> void:
	var font := get_theme_default_font()
	var panel := Rect2(size / 2.0 - PANEL_SIZE / 2.0, PANEL_SIZE)
	draw_rect(panel, BACK_COLOR)
	var left := panel.position.x + 30.0
	var width := panel.size.x - 60.0
	draw_string(font, Vector2(left, panel.position.y + 42), tr("FEST_WRISTBAND_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, width,
			28, TEXT_COLOR)
	draw_string(font, Vector2(left, panel.position.y + 74), str(get_data().get("rules", "")), HORIZONTAL_ALIGNMENT_CENTER,
			width, 17, DIM_COLOR)
	var visitor := get_visitor()
	if not visitor.is_empty():
		var card := Rect2(Vector2(left + 60, panel.position.y + 96), Vector2(width - 120, 196))
		draw_rect(card, CARD_COLOR)
		var x := card.position.x + 20
		var y := card.position.y + 36
		draw_string(font, Vector2(x, y), str(visitor["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
		var rows: Array[String] = [
			tr("FEST_WRISTBAND_AGE") % int(visitor["age"]),
			tr("FEST_WRISTBAND_BAND") % str(visitor["band"]),
			tr("FEST_WRISTBAND_DRINK") % str(visitor["drink"]),
		]
		for row in rows:
			y += 32
			draw_string(font, Vector2(x, y), row, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 40, 20, INK)
		draw_string(font, Vector2(x, y + 36), "\"%s\"" % visitor["line"], HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 40, 17,
				Color(0.35, 0.35, 0.4))
	var buttons_y := panel.position.y + 312
	_pass_rect = Rect2(Vector2(panel.position.x + panel.size.x * 0.5 - BUTTON_SIZE.x - 20, buttons_y), BUTTON_SIZE)
	_stop_rect = Rect2(Vector2(panel.position.x + panel.size.x * 0.5 + 20, buttons_y), BUTTON_SIZE)
	draw_rect(_pass_rect, PASS_COLOR)
	draw_rect(_stop_rect, STOP_COLOR)
	draw_string(font, _pass_rect.position + Vector2(0, 36), tr("FEST_WRISTBAND_PASS"), HORIZONTAL_ALIGNMENT_CENTER,
			BUTTON_SIZE.x, 20, TEXT_COLOR)
	draw_string(font, _stop_rect.position + Vector2(0, 36), tr("FEST_WRISTBAND_STOP"), HORIZONTAL_ALIGNMENT_CENTER,
			BUTTON_SIZE.x, 20, TEXT_COLOR)
	if _feedback_left > 0.0:
		draw_string(font, Vector2(left, buttons_y + 96), feedback, HORIZONTAL_ALIGNMENT_CENTER, width, 19,
				PASS_COLOR.lightened(0.3) if _feedback_good else STOP_COLOR.lightened(0.3))
	var status := tr("FEST_WRISTBAND_STATUS") % [mini(turn + 1, visitors.size()), visitors.size(), mistakes,
			get_allowed_mistakes()]
	draw_string(font, Vector2(left, panel.end.y - 18), status, HORIZONTAL_ALIGNMENT_CENTER, width, 16, DIM_COLOR)
