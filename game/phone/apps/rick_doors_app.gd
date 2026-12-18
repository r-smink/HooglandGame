class_name RickDoorsApp
extends PhoneApp
## The app from Rick that opens closed shops and switches their alarm off. While an alarm counts down it shows
## a bar with a running marker: stop it in the green zone a few times and the alarm is off. A miss costs time.
## The rules of the alarm are in NightShops, the game itself in LockGame.

enum Result { NONE, OFF, LATE }

const DATA: NightShopData = preload("res://nightshop/data/night_shops.tres")
const PART: String = "night_shops"
const MARGIN: float = 18.0
const BAR_HEIGHT: float = 46.0
const DOT_RADIUS: float = 8.0
## Seconds that the result stays on screen before the phone goes away.
const RESULT_SECONDS: float = 1.3
const MISS_SECONDS: float = 0.35
const BACKGROUND := Color(0.07, 0.09, 0.11)
const TRACK := Color(0.18, 0.21, 0.26)
const GREEN := Color(0.3, 0.85, 0.45)
const RED := Color(0.95, 0.3, 0.25)
const AMBER := Color(1.0, 0.75, 0.25)
const DIM := Color(0.62, 0.66, 0.72)

## Set by a test. In the game the app finds it through the phone.
var night_shops: NightShops = null

var _game: LockGame = null
## The shop whose alarm the game is for.
var _shop: StringName = &""
var _result: Result = Result.NONE
var _result_left: float = 0.0
var _grace: float = 0.0
var _miss_left: float = 0.0
var _title: Label = null
var _status: Label = null
var _time: Label = null
var _bar: Control = null
var _button: Button = null
var _note: Label = null


func get_id() -> StringName:
	return &"rick_doors"


func get_title() -> String:
	return tr("NIGHT_APP_TITLE")


func get_color() -> Color:
	return Color(0.2, 0.55, 0.4)


func get_glyph() -> String:
	return "S"


## Only with the app that Rick installs.
func is_installed() -> bool:
	return PhoneState.has_app(NightShops.RICK_APP)


## A red dot while an alarm counts down.
func get_badge() -> int:
	var shops := _get_shops()
	return 1 if shops != null and shops.is_counting() else 0


func _ready() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var list := VBoxContainer.new()
	list.name = "List"
	list.add_theme_constant_override("separation", 14)
	list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	add_child(list)
	_title = _add_label(list, 22, Color.WHITE)
	_status = _add_label(list, 15, DIM)
	_time = _add_label(list, 44, AMBER)
	_bar = Control.new()
	_bar.name = "Bar"
	_bar.custom_minimum_size = Vector2(0, BAR_HEIGHT + DOT_RADIUS * 4.0)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	list.add_child(_bar)
	_button = Button.new()
	_button.name = "Stop"
	_button.text = tr("NIGHT_APP_STOP")
	_button.custom_minimum_size = Vector2(0, 96)
	_button.add_theme_font_size_override("font_size", 28)
	# The moment of pressing counts, not of letting go.
	_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_button.pressed.connect(press)
	list.add_child(_button)
	_note = _add_label(list, 14, DIM)
	_show()


func opened() -> void:
	_grace = DATA.grace_seconds
	tick(0.0)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		tick(delta)


## The game that runs, or null.
func get_game() -> LockGame:
	return _game


func get_result() -> Result:
	return _result


## Follows the alarm and moves the marker. Called every frame while the app is on screen.
func tick(delta: float) -> void:
	var shops := _get_shops()
	var shop: StringName = shops.get_alarm_shop() if shops != null else &""
	if shop != _shop:
		if not _shop.is_empty() and _result == Result.NONE:
			# The alarm ended without us: the countdown ran out.
			_end(Result.LATE)
		_shop = shop
		_game = null
		if not shop.is_empty():
			_game = LockGame.create(DATA, shops.is_big(shop))
			_result = Result.NONE
			_grace = DATA.grace_seconds
	_grace = maxf(_grace - delta, 0.0)
	_miss_left = maxf(_miss_left - delta, 0.0)
	if _game != null:
		_game.update(delta)
	if _result != Result.NONE:
		_result_left -= delta
		if _result_left <= 0.0:
			_result = Result.NONE
			if phone != null and phone.is_open() and phone.get_current_app() == get_id():
				phone.close()
	_show()


## Stops the marker. A hit in the last round switches the alarm off, a miss costs time.
func press() -> void:
	var shops := _get_shops()
	if _game == null or shops == null or not shops.is_counting() or _grace > 0.0:
		return
	if not _game.press():
		_miss_left = MISS_SECONDS
		shops.add_penalty(DATA.miss_seconds)
	elif _game.is_done():
		_end(Result.OFF)
		shops.disarm()
		_shop = &""
		_game = null
	_show()


func _end(result: Result) -> void:
	_result = result
	_result_left = RESULT_SECONDS


func _get_shops() -> NightShops:
	if is_instance_valid(night_shops):
		return night_shops
	if phone != null and phone.parts != null:
		night_shops = phone.parts.get_part(PART) as NightShops
	if not is_instance_valid(night_shops):
		night_shops = NightShops.find(self)
	return night_shops


func _show() -> void:
	if _title == null:
		return
	var shops := _get_shops()
	var is_playing := _game != null and shops != null and shops.is_counting()
	_time.visible = is_playing
	_bar.visible = is_playing
	_button.visible = is_playing
	_button.disabled = not is_playing
	_note.visible = not is_playing or _miss_left > 0.0
	if is_playing:
		_title.text = tr("ALARM_APP_TITLE")
		_status.text = tr("ALARM_APP_ROUND") % [mini(_game.hits + 1, _game.rounds), _game.rounds]
		_time.text = "%d" % ceili(maxf(shops.get_alarm_left(), 0.0))
		_time.modulate = RED if _miss_left > 0.0 else Color.WHITE
		_note.text = tr("ALARM_APP_MISS") % roundi(DATA.miss_seconds)
		_bar.queue_redraw()
	elif _result == Result.OFF:
		_title.text = tr("ALARM_APP_OFF")
		_status.text = tr("ALARM_APP_OFF_TEXT")
		_note.text = ""
	elif _result == Result.LATE or (shops != null and shops.is_ringing()):
		_title.text = tr("ALARM_APP_LATE")
		_status.text = tr("ALARM_APP_LATE_TEXT")
		_note.text = ""
	else:
		_title.text = tr("NIGHT_APP_TITLE")
		_status.text = tr("NIGHT_APP_IDLE")
		_note.text = _get_night_text()


## Which alarms are off tonight, and which doors stay shut.
func _get_night_text() -> String:
	var lines := PackedStringArray()
	var off := NightShopState.get_shops(NightShopState.OFF)
	var locked := NightShopState.get_shops(NightShopState.LOCKED)
	if not off.is_empty():
		lines.append(tr("NIGHT_APP_OFF_LIST") % off.size())
	if not locked.is_empty():
		lines.append(tr("NIGHT_APP_LOCKED_LIST") % locked.size())
	return "\n".join(lines)


func _draw_bar() -> void:
	if _game == null:
		return
	var width := _bar.size.x
	var track := Rect2(0, 0, width, BAR_HEIGHT)
	_bar.draw_rect(track, TRACK)
	_bar.draw_rect(Rect2(_game.zone_start * width, 0, _game.zone_size * width, BAR_HEIGHT), GREEN)
	var x := _game.marker * width
	_bar.draw_rect(Rect2(x - 3.0, -4.0, 6.0, BAR_HEIGHT + 8.0), RED if _miss_left > 0.0 else Color.WHITE)
	# One dot per round, green when it is done.
	var step := DOT_RADIUS * 3.0
	var left := (width - step * (_game.rounds - 1)) * 0.5
	for i in _game.rounds:
		_bar.draw_circle(Vector2(left + i * step, BAR_HEIGHT + DOT_RADIUS * 2.5), DOT_RADIUS, GREEN if i < _game.hits else TRACK)


func _add_label(list: VBoxContainer, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	list.add_child(label)
	return label
