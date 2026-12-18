class_name FishingBars
extends Control
## The bar for the strength of a cast, and the tension of the line with the way the fish still has to come.

enum Mode { POWER, TENSION }

const BACK := Color(0, 0, 0, 0.55)
const SAFE := Color(0.35, 0.75, 0.35)
const DANGER := Color(0.85, 0.3, 0.22)
const SLACK := Color(0.85, 0.7, 0.25)
const MARK := Color.WHITE
const WAY := Color(0.45, 0.7, 0.95)
const BAR_HEIGHT: float = 22.0
const WAY_HEIGHT: float = 8.0

var mode: Mode = Mode.POWER
var power: float = 0.0
var tension: float = 0.0
var low: float = 0.2
var high: float = 0.8
## Share of the way that the fish has come in.
var way: float = 0.0
## 0.0 to 1.0, how close the line is to snapping or the fish to getting off.
var danger: float = 0.0


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var width := size.x
	draw_rect(Rect2(-3, -3, width + 6, BAR_HEIGHT + 6), BACK)
	if mode == Mode.POWER:
		draw_rect(Rect2(0, 0, width * power, BAR_HEIGHT), SLACK.lerp(DANGER, power))
		return
	draw_rect(Rect2(0, 0, width * low, BAR_HEIGHT), SLACK)
	draw_rect(Rect2(width * low, 0, width * (high - low), BAR_HEIGHT), SAFE)
	draw_rect(Rect2(width * high, 0, width * (1.0 - high), BAR_HEIGHT), DANGER)
	var at := width * clampf(tension, 0.0, 1.0)
	draw_rect(Rect2(at - 3, -6, 6, BAR_HEIGHT + 12), MARK)
	if danger > 0.0:
		draw_rect(Rect2(-3, -3, width + 6, BAR_HEIGHT + 6), Color(DANGER, danger), false, 4.0)
	var top := BAR_HEIGHT + 10.0
	draw_rect(Rect2(-3, top - 2, width + 6, WAY_HEIGHT + 4), BACK)
	draw_rect(Rect2(0, top, width * clampf(way, 0.0, 1.0), WAY_HEIGHT), WAY)
