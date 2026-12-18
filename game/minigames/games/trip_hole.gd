extends Minigame
## The triphole of Jorrit's garden: a slow, colourful spiral with one letter at a time in the middle. Press that
## letter before the time runs out. Every hit climbs one step out, a wrong letter or a slow press slips one step
## back and pulls you deeper. Enough hits and you are out (won). Too many misses and the hole keeps you for now
## (lost): the host lets you try again at once, so the mission never gets stuck.
## The letters are read as raw key events, because they are not game actions. Only letters that no game action
## uses are shown. Nothing flashes: a miss only makes the spiral wind a little tighter, slowly.
## params: "hits" (steps out, 12), "misses" (allowed, 5), "seconds" (time for the first letter, 2.2),
## "fastest" (shortest time, 1.3), "speed_up" (seconds less per hit, 0.07), "letters" (pool), "seed".

## Letters without a game action on them (see core/input_settings.gd).
const DEFAULT_LETTERS: String = "CIJMNOUXY"
const PANEL_COLOR := Color(0.05, 0.04, 0.08, 0.62)
const LETTER_BACK := Color(0.98, 0.96, 0.9, 0.92)
const LETTER_COLOR := Color(0.16, 0.1, 0.28)
const TIME_COLOR := Color(0.95, 0.85, 0.55)
const OUT_COLOR := Color(0.55, 0.9, 0.65)
const TEXT_COLOR := Color(1, 1, 1)
const LETTER_RADIUS: float = 70.0

## The letters that can come, as key codes.
var pool: Array[Key] = []
## The letter to press now.
var current: Key = KEY_NONE
## Steps climbed out, 0 to "hits".
var progress: int = 0
var misses: int = 0
var time_left: float = 0.0

var _random := RandomNumberGenerator.new()
var _swirl: TripSwirl = null


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	pool.clear()
	for letter in str(params.get("letters", DEFAULT_LETTERS)).to_upper():
		var code := OS.find_keycode_from_string(letter)
		if code >= KEY_A and code <= KEY_Z and not pool.has(code):
			pool.append(code)
	if pool.is_empty():
		for letter in DEFAULT_LETTERS:
			pool.append(OS.find_keycode_from_string(letter))
	progress = 0
	misses = 0
	_next_letter()


func _ready() -> void:
	_swirl = TripSwirl.new()
	_swirl.name = "Swirl"
	_swirl.show_behind_parent = true
	add_child(_swirl)
	_update_depth()
	_swirl.shown_depth = _swirl.depth


func update_game(delta: float) -> void:
	simulate(delta)


## Time passes. A letter that is not pressed in time counts as a miss.
func simulate(delta: float) -> void:
	if is_over:
		return
	time_left -= delta
	if time_left <= 0.0:
		_miss()


## The letters come here as raw keys. Escape is left to the host, everything else stays inside the game.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or is_over or event.is_action_pressed("ui_cancel"):
		return
	var code := key.keycode if key.keycode != KEY_NONE else key.physical_keycode
	if code >= KEY_A and code <= KEY_Z:
		press_key(code)
		get_viewport().set_input_as_handled()


## One letter pressed. True for the right one.
func press_key(keycode: int) -> bool:
	if is_over:
		return false
	if keycode != current:
		_miss()
		return false
	progress += 1
	if progress >= get_hits():
		_update_depth()
		end(true)
	else:
		_next_letter()
	return true


func get_hits() -> int:
	return maxi(int(get_number("hits", 12)), 1)


func get_allowed_misses() -> int:
	return maxi(int(get_number("misses", 5)), 0)


## Seconds for a letter: less with every step out, never below "fastest".
func get_seconds() -> float:
	var seconds := get_number("seconds", 2.2) - progress * get_number("speed_up", 0.07)
	return maxf(seconds, get_number("fastest", 1.3))


## How deep the hero is, 0 (out) to 1: fewer steps out and more misses is deeper.
func get_depth() -> float:
	var out := float(progress) / get_hits()
	var pulled := float(misses) / maxf(get_allowed_misses() + 1.0, 1.0)
	return clampf(0.75 - out * 0.7 + pulled * 0.25, 0.0, 1.0)


## The letter on screen as text.
func get_letter() -> String:
	return OS.get_keycode_string(current)


func _miss() -> void:
	misses += 1
	progress = maxi(progress - 1, 0)
	if misses > get_allowed_misses():
		_update_depth()
		end(false)
		return
	_next_letter()


## A new letter, never the same one twice in a row, and a fresh time.
func _next_letter() -> void:
	var next := pool[_random.randi_range(0, pool.size() - 1)]
	if pool.size() > 1 and next == current:
		next = pool[(pool.find(next) + 1 + _random.randi_range(0, pool.size() - 2)) % pool.size()]
	current = next
	time_left = get_seconds()
	_update_depth()


func _update_depth() -> void:
	if _swirl != null:
		_swirl.depth = get_depth()


func _draw() -> void:
	var center := size / 2.0
	var font := get_theme_default_font()
	var width := 560.0
	draw_rect(Rect2(center + Vector2(-width / 2.0, -230), Vector2(width, 64)), PANEL_COLOR)
	draw_string(font, center + Vector2(-width / 2.0, -192), tr("JORRIT_TRIP_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, width,
			24, TEXT_COLOR)
	draw_circle(center, LETTER_RADIUS, LETTER_BACK)
	var letter := get_letter()
	var letter_size := 84
	var letter_width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size).x
	draw_string(font, center + Vector2(-letter_width / 2.0, letter_size * 0.35), letter, HORIZONTAL_ALIGNMENT_LEFT, -1,
			letter_size, LETTER_COLOR)
	var share := clampf(time_left / maxf(get_seconds(), 0.1), 0.0, 1.0)
	draw_arc(center, LETTER_RADIUS + 10.0, -PI / 2.0, -PI / 2.0 + TAU * share, 48, TIME_COLOR, 6.0, true)
	var bar := Rect2(center + Vector2(-width / 2.0 + 40.0, 120), Vector2(width - 80.0, 16))
	draw_rect(Rect2(bar.position - Vector2(4, 4), bar.size + Vector2(8, 8)), PANEL_COLOR)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(progress) / get_hits(), bar.size.y)), OUT_COLOR)
	draw_rect(Rect2(center + Vector2(-width / 2.0, 150), Vector2(width, 70)), PANEL_COLOR)
	var status := tr("JORRIT_TRIP_STATUS") % [progress, get_hits(), misses, get_allowed_misses()]
	draw_string(font, center + Vector2(-width / 2.0, 178), status, HORIZONTAL_ALIGNMENT_CENTER, width, 18, TEXT_COLOR)
	draw_string(font, center + Vector2(-width / 2.0, 206), tr("JORRIT_TRIP_HELP"), HORIZONTAL_ALIGNMENT_CENTER, width,
			16, TEXT_COLOR)
