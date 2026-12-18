extends Minigame
## Dancing in the big tent: a small rhythm game. Steps fall down four lanes to a line; press the key of the lane
## (A, S, W, D or the arrows) when the step is on the line. A step that passes or a press at the wrong moment is a
## miss. Too many misses and the band takes a break (lost, try again); enough good steps at the end wins.
## Numbers and texts are in festival/data/dance.json. params: "notes", "bpm", "window", "misses", "win_share", "seed".

const FILE: String = "res://festival/data/dance.json"
const LANES: int = 4
const LANE_ACTIONS: Array[StringName] = [&"move_left", &"move_back", &"move_forward", &"move_right"]
const LANE_KEYS: Array[String] = ["A", "S", "W", "D"]
const LANE_COLORS: Array[Color] = [Color(0.95, 0.35, 0.6), Color(0.35, 0.75, 0.95), Color(0.4, 0.85, 0.45),
		Color(0.98, 0.75, 0.25)]
const PANEL_SIZE := Vector2(560, 620)
const BACK_COLOR := Color(0.1, 0.05, 0.14, 0.9)
const LANE_COLOR := Color(1, 1, 1, 0.06)
const LINE_COLOR := Color(1, 1, 1, 0.8)
const TEXT_COLOR := Color(1, 1, 1)
const DIM_COLOR := Color(0.8, 0.75, 0.9)
const PENDING: int = 0
const HIT: int = 1
const MISSED: int = 2
const SHOUT_SECONDS: float = 0.8

static var _data: Dictionary = {}

## {"time": seconds of the song, "lane": 0 to 3, "state": PENDING, HIT or MISSED}.
var notes: Array[Dictionary] = []
var song_time: float = 0.0
var hits: int = 0
var misses: int = 0
var shout: String = ""

var _shout_left: float = 0.0
var _random := RandomNumberGenerator.new()


static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_data = parsed if parsed is Dictionary else {}
	return _data


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	notes = make_notes(int(_get_value("notes")))


## A number from params, else from the data file.
func _get_value(key: String) -> float:
	return get_number(key, float(get_data().get(key, 0.0)))


func get_hit_window() -> float:
	return _get_value("window")


func get_allowed_misses() -> int:
	return int(_get_value("misses"))


## Good steps needed to win.
func get_needed() -> int:
	return ceili(notes.size() * _get_value("win_share"))


## Steps on the beat, sometimes two quick ones, sometimes a rest. Never two in one lane at the same time.
func make_notes(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var beat := 60.0 / maxf(_get_value("bpm"), 30.0)
	var time := _get_value("lead_in")
	var lane := 0
	while result.size() < maxi(count, 1):
		if _random.randf() < _get_value("rest_chance") and not result.is_empty():
			time += beat
			continue
		lane = (lane + _random.randi_range(1, LANES - 1)) % LANES
		result.append({"time": time, "lane": lane, "state": PENDING})
		if _random.randf() < _get_value("double_chance") and result.size() < count:
			lane = (lane + _random.randi_range(1, LANES - 1)) % LANES
			result.append({"time": time + beat * 0.5, "lane": lane, "state": PENDING})
		time += beat
	return result


func update_game(delta: float) -> void:
	advance(delta)
	for lane in LANES:
		if Input.is_action_just_pressed(LANE_ACTIONS[lane]):
			press(lane)


## Lets the song play on. Steps that went past the line are misses.
func advance(delta: float) -> void:
	if is_over:
		return
	song_time += delta
	_shout_left = maxf(_shout_left - delta, 0.0)
	for note in notes:
		if note["state"] == PENDING and float(note["time"]) < song_time - get_hit_window():
			note["state"] = MISSED
			misses += 1
	_check_end()


## A step in a lane. Returns true when a step was on the line.
func press(lane: int) -> bool:
	if is_over:
		return false
	var best := -1
	var best_gap := INF
	for index in notes.size():
		var note := notes[index]
		var gap := absf(float(note["time"]) - song_time)
		if note["state"] == PENDING and int(note["lane"]) == lane and gap <= get_hit_window() and gap < best_gap:
			best = index
			best_gap = gap
	if best < 0:
		misses += 1
		_set_shout("stumbles")
		_check_end()
		return false
	notes[best]["state"] = HIT
	hits += 1
	if hits % 4 == 0:
		_set_shout("cheers")
	_check_end()
	return true


func _check_end() -> void:
	if is_over:
		return
	if misses > get_allowed_misses():
		EventBus.message_requested.emit(str(get_data().get("lose", "")))
		end(false)
		return
	if notes.all(func(note: Dictionary) -> bool: return note["state"] != PENDING):
		var is_won := hits >= get_needed()
		EventBus.message_requested.emit(str(get_data().get("win" if is_won else "lose", "")))
		end(is_won)


func _set_shout(pool: String) -> void:
	var lines: Array = get_data().get(pool, [])
	if lines.is_empty():
		return
	shout = str(lines[_random.randi_range(0, lines.size() - 1)])
	_shout_left = SHOUT_SECONDS


func _draw() -> void:
	var font := get_theme_default_font()
	var panel := Rect2(size / 2.0 - PANEL_SIZE / 2.0, PANEL_SIZE)
	draw_rect(panel, BACK_COLOR)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 40), str(get_data().get("title", "")),
			HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, TEXT_COLOR)
	var top := panel.position.y + 70.0
	var line_y := panel.end.y - 110.0
	var lane_width := (panel.size.x - 80.0) / LANES
	var fall := maxf(_get_value("fall_seconds"), 0.3)
	for lane in LANES:
		var x := panel.position.x + 40.0 + lane * lane_width
		draw_rect(Rect2(Vector2(x + 4, top), Vector2(lane_width - 8, line_y - top + 30)), LANE_COLOR)
		draw_string(font, Vector2(x, line_y + 64), LANE_KEYS[lane], HORIZONTAL_ALIGNMENT_CENTER, lane_width, 22,
				LANE_COLORS[lane])
	draw_line(Vector2(panel.position.x + 40, line_y), Vector2(panel.end.x - 40, line_y), LINE_COLOR, 3.0)
	for note in notes:
		if note["state"] != PENDING:
			continue
		var ahead := float(note["time"]) - song_time
		if ahead > fall or ahead < -get_hit_window():
			continue
		var lane := int(note["lane"])
		var center := Vector2(panel.position.x + 40.0 + (lane + 0.5) * lane_width, line_y - ahead / fall * (line_y - top))
		draw_circle(center, lane_width * 0.28, LANE_COLORS[lane])
	if _shout_left > 0.0:
		draw_string(font, Vector2(panel.position.x, line_y - 30), shout, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24,
				TEXT_COLOR)
	var status := tr("FEST_DANCE_STATUS") % [hits, get_needed(), misses, get_allowed_misses()]
	draw_string(font, Vector2(panel.position.x, panel.end.y - 18), status, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 16,
			DIM_COLOR)
