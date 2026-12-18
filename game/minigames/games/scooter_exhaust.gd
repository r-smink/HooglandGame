extends Minigame
## Tighten the four bolts of the exhaust crosswise: after a bolt comes the one opposite it, then one of the other two
## and its opposite. Two rounds: first hand-tight, then tight. The arrow keys choose the bolt (up, right, down,
## left). A bolt out of order skews the flange and counts as a miss; too many misses lose.
## params: "rounds" (2), "misses" (2).

const ACTIONS: Array[StringName] = [&"ui_up", &"ui_right", &"ui_down", &"ui_left"]
const BOLT_COUNT: int = 4
const FLANGE_RADIUS: float = 120.0
const BOLT_RADIUS: float = 22.0
const BACK_COLOR := Color(0.08, 0.09, 0.11, 0.88)
const FLANGE_COLOR := Color(0.42, 0.43, 0.45)
const LOOSE_COLOR := Color(0.25, 0.25, 0.27)
const DONE_COLOR := Color(0.25, 0.8, 0.35)
const NEXT_COLOR := Color(1.0, 0.8, 0.2)
const TEXT_COLOR := Color(1, 1, 1)

## The round that is going on, from 0.
var round_index: int = 0
var misses: int = 0
## Bolts tightened in this round.
var done: Array[bool] = [false, false, false, false]
## The bolt tightened last in this round, -1 at the start of a round.
var last: int = -1


static func get_opposite(bolt: int) -> int:
	return (bolt + 2) % BOLT_COUNT


func update_game(_delta: float) -> void:
	for index in ACTIONS.size():
		if Input.is_action_just_pressed(ACTIONS[index]):
			tighten(index)


## True when this bolt may be tightened now: after a bolt its opposite comes first.
func is_allowed(bolt: int) -> bool:
	if bolt < 0 or bolt >= BOLT_COUNT or done[bolt]:
		return false
	if last >= 0 and not done[get_opposite(last)]:
		return bolt == get_opposite(last)
	return true


## Tightens a bolt. False and a miss when it is out of order.
func tighten(bolt: int) -> bool:
	if is_over:
		return false
	if not is_allowed(bolt):
		misses += 1
		if misses > int(get_number("misses", 2)):
			end(false)
		return false
	done[bolt] = true
	last = bolt
	if not done.has(false):
		round_index += 1
		done = [false, false, false, false]
		last = -1
		if round_index >= int(get_number("rounds", 2)):
			end(true)
	return true


func _draw() -> void:
	var center := size / 2.0
	draw_rect(Rect2(center - Vector2(280, 230), Vector2(560, 460)), BACK_COLOR)
	var font := get_theme_default_font()
	draw_string(font, center + Vector2(-270, -195), tr("SCOOTER_EXHAUST_TITLE"), HORIZONTAL_ALIGNMENT_CENTER, 540, 20,
			TEXT_COLOR)
	draw_circle(center, FLANGE_RADIUS + 30.0, FLANGE_COLOR)
	draw_circle(center, 50.0, BACK_COLOR)
	for bolt in BOLT_COUNT:
		var at := center + Vector2.from_angle(-PI / 2.0 + bolt * PI / 2.0) * FLANGE_RADIUS
		var color := DONE_COLOR if done[bolt] else (NEXT_COLOR if last >= 0 and is_allowed(bolt) else LOOSE_COLOR)
		draw_circle(at, BOLT_RADIUS, color)
	var status := tr("SCOOTER_EXHAUST_STATUS") % [mini(round_index + 1, int(get_number("rounds", 2))),
			int(get_number("rounds", 2)), misses, int(get_number("misses", 2))]
	draw_string(font, center + Vector2(-270, 205), status, HORIZONTAL_ALIGNMENT_CENTER, 540, 18, TEXT_COLOR)
