extends Minigame
## Calming down a quarrel on the Dorpsfeest: a short talk with choices. The right choice brings the next part of the
## talk, a wrong one makes it worse. Too much tension and the game is lost; the right path to the end wins.
## Choose with 1, 2, 3, with W and S and then E, or with the mouse. Texts are in festival/data/calm_down.json.
## params: "case" (beer, pole, fence or signs), "tension" (wrong choices allowed before it gets out of hand), "seed".

const FILE: String = "res://festival/data/calm_down.json"
const DEFAULT_CASE: String = "beer"
const PANEL_SIZE := Vector2(860, 520)
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.92)
const CHOICE_COLOR := Color(0.2, 0.22, 0.27)
const PICK_COLOR := Color(0.32, 0.42, 0.62)
const TEXT_COLOR := Color(1, 1, 1)
const DIM_COLOR := Color(0.75, 0.78, 0.82)
const CALM_COLOR := Color(0.3, 0.75, 0.4)
const HOT_COLOR := Color(0.9, 0.3, 0.2)
const CHOICE_HEIGHT: float = 52.0
const SAY_LINES: int = 4

static var _data: Dictionary = {}

var case_id: String = DEFAULT_CASE
var stage: int = 0
var tension: int = 0
## The choices of this part of the talk, in the order shown.
var choices: Array[Dictionary] = []
## The lines on screen: the start of the talk, then the answers.
var said: Array[String] = []
var selected: int = 0

var _case: Dictionary = {}
var _random := RandomNumberGenerator.new()
var _choice_rects: Array[Rect2] = []


static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func get_cases() -> Array[String]:
	var cases: Array[String] = []
	cases.assign((get_data().get("cases", {}) as Dictionary).keys())
	return cases


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	var cases: Dictionary = get_data().get("cases", {})
	case_id = str(params.get("case", DEFAULT_CASE))
	if not cases.has(case_id):
		case_id = DEFAULT_CASE
	_case = cases.get(case_id, {})
	for line: Variant in _case.get("intro", []):
		_say(str(line))
	_deal()


func get_max_tension() -> int:
	return int(get_number("tension", float(get_data().get("max_tension", 3))))


func get_stage_count() -> int:
	return (_case.get("stages", []) as Array).size()


func get_title() -> String:
	return str(_case.get("title", ""))


func get_prompt() -> String:
	var stages: Array = _case.get("stages", [])
	return _fill(str((stages[stage] as Dictionary).get("prompt", ""))) if stage < stages.size() else ""


## The place of the good choice in `choices`, -1 when there is none.
func find_good_choice() -> int:
	for index in choices.size():
		if choices[index].get("good", false):
			return index
	return -1


## The hero says choice `index`. Returns true when it was the right thing to say.
func choose(index: int) -> bool:
	if is_over or index < 0 or index >= choices.size():
		return false
	var choice := choices[index]
	var is_good := bool(choice.get("good", false))
	_say("> " + _fill(str(choice.get("text", ""))))
	for line: Variant in choice.get("reply", []):
		_say(str(line))
	if is_good:
		stage += 1
		if stage >= get_stage_count():
			EventBus.message_requested.emit(_join("win"))
			end(true)
			return true
		_deal()
	else:
		tension += 1
		if tension >= get_max_tension():
			EventBus.message_requested.emit(_join("lose"))
			end(false)
	return is_good


## The choices of the current part, shuffled.
func _deal() -> void:
	var stages: Array = _case.get("stages", [])
	choices.clear()
	selected = 0
	if stage >= stages.size():
		return
	for choice: Dictionary in (stages[stage] as Dictionary).get("choices", []):
		choices.append(choice)
	for index in range(choices.size() - 1, 0, -1):
		var other := _random.randi_range(0, index)
		var swap := choices[index]
		choices[index] = choices[other]
		choices[other] = swap


## The lines of the end of the talk in one message.
func _join(key: String) -> String:
	var lines: Array = _case.get(key, [])
	return _fill(" ".join(PackedStringArray(lines)))


func _say(line: String) -> void:
	said.append(_fill(line))
	while said.size() > SAY_LINES:
		said.pop_front()


## Puts the name of the second guard in the text.
func _fill(text: String) -> String:
	var guards: Dictionary = get_data().get("guard_names", {})
	var guard := String(Festival.get_actor(&"jurn"))
	return text.replace("{guard}", str(guards.get(guard, guard.capitalize())))


func update_game(_delta: float) -> void:
	if Input.is_action_just_pressed("move_forward"):
		selected = wrapi(selected - 1, 0, maxi(choices.size(), 1))
	elif Input.is_action_just_pressed("move_back"):
		selected = wrapi(selected + 1, 0, maxi(choices.size(), 1))
	elif Input.is_action_just_pressed("interact"):
		choose(selected)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or is_over:
		return
	var number := key.physical_keycode - KEY_1
	if number >= 0 and number < choices.size():
		get_viewport().set_input_as_handled()
		choose(number)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	for index in _choice_rects.size():
		if _choice_rects[index].has_point(click.position):
			accept_event()
			choose(index)
			return


func _draw() -> void:
	var font := get_theme_default_font()
	var panel := Rect2(size / 2.0 - PANEL_SIZE / 2.0, PANEL_SIZE)
	draw_rect(panel, BACK_COLOR)
	var left := panel.position.x + 30.0
	var width := panel.size.x - 60.0
	draw_string(font, Vector2(left, panel.position.y + 40), get_title(), HORIZONTAL_ALIGNMENT_CENTER, width, 28, TEXT_COLOR)
	# The tension meter: green is calm, red is out of hand.
	var meter := Rect2(Vector2(left + width * 0.25, panel.position.y + 56), Vector2(width * 0.5, 12))
	draw_rect(meter, CHOICE_COLOR)
	var share := float(tension) / maxf(get_max_tension(), 1)
	draw_rect(Rect2(meter.position, Vector2(meter.size.x * maxf(share, 0.04), meter.size.y)), CALM_COLOR.lerp(HOT_COLOR, share))
	draw_string(font, Vector2(left, panel.position.y + 90), tr("FEST_CALM_TENSION"), HORIZONTAL_ALIGNMENT_CENTER, width, 14,
			DIM_COLOR)
	var y := panel.position.y + 122
	for line in said:
		draw_string(font, Vector2(left, y), line, HORIZONTAL_ALIGNMENT_LEFT, width, 18,
				Color(0.85, 0.9, 1.0) if line.begins_with(">") else TEXT_COLOR)
		y += 30
	draw_string(font, Vector2(left, panel.position.y + 262), get_prompt(), HORIZONTAL_ALIGNMENT_LEFT, width, 18, DIM_COLOR)
	_choice_rects.clear()
	for index in choices.size():
		var rect := Rect2(Vector2(left, panel.position.y + 282 + index * (CHOICE_HEIGHT + 10)), Vector2(width, CHOICE_HEIGHT))
		_choice_rects.append(rect)
		draw_rect(rect, PICK_COLOR if index == selected else CHOICE_COLOR)
		draw_string(font, rect.position + Vector2(16, 33), "%d.  %s" % [index + 1, _fill(str(choices[index].get("text", "")))],
				HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 32, 19, TEXT_COLOR)
	draw_string(font, Vector2(left, panel.end.y - 16), tr("FEST_CALM_HELP"), HORIZONTAL_ALIGNMENT_CENTER, width, 14, DIM_COLOR)
