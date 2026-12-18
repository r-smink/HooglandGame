extends Minigame
## Lay the drive belt around the pulleys: press the arrow keys in the order shown before the time runs out. A wrong
## key or the end of the time makes the belt snap back: the row starts again and that counts as a miss.
## params: "keys" (length of the row, 5), "seconds" (time for one try, 9), "misses" (snaps allowed, 2), "seed".

## Directions of the keys, in this order: up, right, down, left.
const ACTIONS: Array[StringName] = [&"ui_up", &"ui_right", &"ui_down", &"ui_left"]
const KEY_SIZE: float = 64.0
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const KEY_COLOR := Color(0.3, 0.3, 0.33)
const DONE_COLOR := Color(0.25, 0.8, 0.35)
const NEXT_COLOR := Color(1.0, 0.8, 0.2)
const TIME_COLOR := Color(0.85, 0.45, 0.2)
const TEXT_COLOR := Color(1, 1, 1)

## The row to press, as indexes in ACTIONS.
var sequence: Array[int] = []
## How many keys of the row are pressed right.
var done: int = 0
var misses: int = 0
var time_left: float = 0.0

var _random := RandomNumberGenerator.new()


func begin(game_params: Dictionary) -> void:
	super.begin(game_params)
	_random.randomize()
	if params.has("seed"):
		_random.seed = int(params["seed"])
	sequence.clear()
	for _key in maxi(int(get_number("keys", 5)), 1):
		sequence.append(_random.randi_range(0, ACTIONS.size() - 1))
	time_left = get_number("seconds", 9.0)


func update_game(delta: float) -> void:
	for index in ACTIONS.size():
		if Input.is_action_just_pressed(ACTIONS[index]):
			press_key(index)
	simulate(delta)


## Time passes. When it runs out the belt snaps back.
func simulate(delta: float) -> void:
	if is_over:
		return
	time_left -= delta
	if time_left <= 0.0:
		_snap_back()


## The key that has to be pressed now, as an index in ACTIONS.
func get_next_key() -> int:
	return sequence[done] if done < sequence.size() else -1


## One key press: the next one of the row, or a snap back.
func press_key(direction: int) -> void:
	if is_over:
		return
	if direction != get_next_key():
		_snap_back()
		return
	done += 1
	if done >= sequence.size():
		end(true)


func _snap_back() -> void:
	misses += 1
	done = 0
	time_left = get_number("seconds", 9.0)
	if misses > int(get_number("misses", 2)):
		end(false)


func _draw() -> void:
	var center := size / 2.0
	var width := maxf(sequence.size() * (KEY_SIZE + 14.0) + 80.0, 560.0)
	draw_rect(Rect2(center - Vector2(width / 2.0, 170), Vector2(width, 340)), BACK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-width / 2.0, -130), tr("SCOOTER_BELT_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, width,
			20, TEXT_COLOR)
	var left := center.x - (sequence.size() * (KEY_SIZE + 14.0) - 14.0) / 2.0
	for index in sequence.size():
		var color := DONE_COLOR if index < done else (NEXT_COLOR if index == done else KEY_COLOR)
		var box := Rect2(Vector2(left + index * (KEY_SIZE + 14.0), center.y - KEY_SIZE / 2.0), Vector2.ONE * KEY_SIZE)
		draw_rect(box, color)
		_draw_arrow(box.get_center(), sequence[index])
	var share := clampf(time_left / maxf(get_number("seconds", 9.0), 0.1), 0.0, 1.0)
	draw_rect(Rect2(center + Vector2(-width / 2.0 + 40.0, 60), Vector2((width - 80.0) * share, 14)), TIME_COLOR)
	var status := tr("SCOOTER_BELT_STATUS") % [misses, int(get_number("misses", 2))]
	draw_string(font, center + Vector2(-width / 2.0, 130), status, HORIZONTAL_ALIGNMENT_CENTER, width, 18, TEXT_COLOR)


## A white arrow in a key: 0 up, 1 right, 2 down, 3 left.
func _draw_arrow(at: Vector2, direction: int) -> void:
	var turn := direction * PI / 2.0
	var points := PackedVector2Array()
	for point: Vector2 in [Vector2(0, -20), Vector2(16, 4), Vector2(6, 4), Vector2(6, 20), Vector2(-6, 20),
			Vector2(-6, 4), Vector2(-16, 4)]:
		points.append(at + point.rotated(turn))
	draw_colored_polygon(points, TEXT_COLOR)
