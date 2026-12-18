class_name RickPoliceApp
extends PhoneApp
## The scanner that Rick installs: the radio of Robert as a log, and the hack of the police system. The hack is a
## game on this screen, see PoliceHack: press while the dot is in the opening of the ring. The world goes on while
## it runs. Everything it knows comes from PoliceScanner.

const SCANNER_PART: String = "police_scanner"
const MARGIN: int = 10
const TITLE_SIZE: int = 17
const TEXT_SIZE: int = 13
const SMALL_SIZE: int = 12
const BACKGROUND := Color(0.06, 0.08, 0.11)
const CARD_COLOR := Color(0.12, 0.15, 0.2)
const DIM_COLOR := Color(0.62, 0.66, 0.72)
const ROBERT_COLOR := Color(0.55, 0.75, 1.0)
const CONTROL_COLOR := Color(0.8, 0.84, 0.88)
const GREEN := Color(0.45, 0.9, 0.5)
const YELLOW := Color(1.0, 0.8, 0.2)
const RED := Color(0.95, 0.35, 0.3)
const TRACK := Color(1, 1, 1, 0.14)
const RING_CENTER := Vector2(170, 290)
const RING_OUTER: float = 128.0
const RING_INNER: float = 40.0
const FEEDBACK_SECONDS: float = 0.8
## The result cannot be clicked away by the press that was meant for a lock.
const RESULT_HOLD: float = 0.6

## Found through the phone, or set by a test.
var scanner: PoliceScanner = null

var _main: VBoxContainer = null
var _status: Label = null
var _log: RichTextLabel = null
var _mute_button: Button = null
var _hack_button: Button = null
var _info: Label = null
var _game: Control = null
var _font: Font = null
var _is_log_dirty: bool = true
## The hack on screen. Kept after it ended, for the result.
var _hack: PoliceHack = null
var _has_result: bool = false
var _is_won: bool = false
var _result_age: float = 0.0
var _is_connected: bool = false


func get_id() -> StringName:
	return &"rick_police"


func get_title() -> String:
	return tr("SCANNER_TITLE")


func get_color() -> Color:
	return Color(0.16, 0.3, 0.62)


func get_glyph() -> String:
	return "S"


func is_installed() -> bool:
	return PhoneState.has_app(PoliceScanner.APP)


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_build_main()
	_game = Control.new()
	_game.name = "Hack"
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game.focus_mode = Control.FOCUS_ALL
	_game.draw.connect(_draw_game)
	_game.gui_input.connect(_on_game_input)
	_game.hide()
	add_child(_game)


func opened() -> void:
	_find_scanner()
	_is_log_dirty = true
	_show_main()
	_refresh()
	_focus_first.call_deferred()


func closed() -> void:
	# Putting the phone away during a hack breaks the connection.
	if scanner != null and scanner.get_hack() != null:
		scanner.abort_hack()
	_show_main()


func go_back() -> bool:
	if not is_hacking():
		return false
	if scanner != null and scanner.get_hack() != null:
		scanner.abort_hack()
	else:
		_show_main()
	return true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _game.visible:
		_result_age += delta
		_game.queue_redraw()
	else:
		_refresh()


func _input(event: InputEvent) -> void:
	if not is_hacking() or not is_visible_in_tree():
		return
	# The phone takes the actions of the game away while it is out, the ones of menus stay.
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		press()


# What the app does, also without its screen

## Whether the game or its result is on screen.
func is_hacking() -> bool:
	return _game != null and _game.visible


## Starts the game of the hack. False when it cannot start now.
func start_hack(random_seed: int = -1) -> bool:
	_find_scanner()
	if scanner == null:
		return false
	var hack := scanner.start_hack(random_seed)
	if hack == null:
		return false
	_hack = hack
	_has_result = false
	_main.hide()
	_game.show()
	_game.grab_focus()
	return true


## The one button of the game: opens a lock, or leaves the result.
func press() -> void:
	if _has_result:
		if _result_age >= RESULT_HOLD:
			_show_main()
			_focus_first.call_deferred()
	elif scanner != null:
		scanner.press_hack()


## The text below the button: why the hack cannot start, or that it can.
func get_hack_info() -> String:
	if scanner == null:
		return ""
	match scanner.get_hack_block():
		&"level":
			return tr("HACK_NEED_STARS") % scanner.data.hack_min_level
		&"cooldown":
			return tr("HACK_COOLDOWN") % ceili(scanner.get_cooldown_left())
		&"":
			return tr("HACK_READY")
	return ""


func _find_scanner() -> void:
	if scanner == null and phone != null and phone.parts != null:
		scanner = phone.parts.get_part(SCANNER_PART) as PoliceScanner
	if scanner == null:
		scanner = PoliceScanner.find(self)
	if scanner != null and not _is_connected:
		_is_connected = true
		scanner.line_added.connect(func(_line: Dictionary) -> void: _is_log_dirty = true)
		scanner.hack_finished.connect(_on_hack_finished)


func _on_hack_finished(is_won: bool) -> void:
	if not is_hacking():
		return
	_has_result = true
	_is_won = is_won
	_result_age = 0.0


func _show_main() -> void:
	_has_result = false
	_hack = null
	_game.hide()
	_main.show()


func _focus_first() -> void:
	if not is_visible_in_tree() or is_hacking():
		return
	if _hack_button.disabled:
		_mute_button.grab_focus()
	else:
		_hack_button.grab_focus()


# The scanner

func _build_main() -> void:
	_main = VBoxContainer.new()
	_main.name = "Main"
	_main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_main.add_theme_constant_override(&"separation", 6)
	add_child(_main)
	_main.add_child(_make_label(tr("SCANNER_HEADER"), TITLE_SIZE, Color.WHITE))
	_status = _make_label("", TEXT_SIZE, YELLOW)
	_main.add_child(_status)
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_COLOR
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override(&"panel", style)
	_main.add_child(card)
	_log = RichTextLabel.new()
	_log.name = "Log"
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_font_size_override(&"normal_font_size", TEXT_SIZE)
	card.add_child(_log)
	_mute_button = Button.new()
	_mute_button.name = "Mute"
	_mute_button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	_mute_button.pressed.connect(_on_mute_pressed)
	_main.add_child(_mute_button)
	_hack_button = Button.new()
	_hack_button.name = "HackButton"
	_hack_button.text = tr("HACK_BUTTON")
	_hack_button.custom_minimum_size.y = 44
	_hack_button.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	_hack_button.add_theme_color_override(&"font_color", GREEN)
	_hack_button.pressed.connect(start_hack)
	_main.add_child(_hack_button)
	_info = _make_label("", SMALL_SIZE, DIM_COLOR)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_main.add_child(_info)
	_mute_button.focus_neighbor_bottom = _mute_button.get_path_to(_hack_button)
	_hack_button.focus_neighbor_top = _hack_button.get_path_to(_mute_button)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _on_mute_pressed() -> void:
	if scanner != null:
		scanner.is_muted = not scanner.is_muted
	_refresh()


func _refresh() -> void:
	if scanner == null:
		_hack_button.disabled = true
		return
	var level := scanner.police.get_level() if scanner.police != null else 0
	_status.text = tr("SCANNER_WANTED") % level if level > 0 else tr("SCANNER_FREE")
	_status.add_theme_color_override(&"font_color", YELLOW if level > 0 else GREEN)
	_mute_button.text = tr("SCANNER_SOUND_OFF") if scanner.is_muted else tr("SCANNER_SOUND_ON")
	_hack_button.disabled = not scanner.can_hack()
	_info.text = get_hack_info()
	if _is_log_dirty:
		_is_log_dirty = false
		_log.text = get_log_text()


## The log as text with colors, oldest first.
func get_log_text() -> String:
	var lines := scanner.get_log() if scanner != null else ([] as Array[Dictionary])
	if lines.is_empty():
		return "[color=#%s]%s[/color]" % [DIM_COLOR.to_html(false), tr("SCANNER_EMPTY")]
	var text := PackedStringArray()
	for line in lines:
		var who := str(line.get("who", ""))
		var color := ROBERT_COLOR if who == PoliceScanner.ROBERT else CONTROL_COLOR
		text.append("[color=#%s]%s[/color]  [color=#%s]%s[/color]\n%s" % [DIM_COLOR.to_html(false),
				str(line.get("time", "")), color.to_html(false), scanner.get_speaker(who), str(line.get("text", ""))])
	return "\n\n".join(text)


# The hack

func _on_game_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_game.accept_event()
		press()


func _draw_game() -> void:
	if _hack == null:
		return
	var width := _game.size.x
	_text(Vector2(width * 0.5, 40), tr("HACK_TITLE"), TITLE_SIZE, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if _has_result:
		_draw_result(width)
		return
	# The trace fills up from the left, and turns red near the end.
	var share := _hack.get_trace_share()
	var trace_color := YELLOW.lerp(RED, smoothstep(0.5, 0.9, share))
	_text(Vector2(20, 76), tr("HACK_TRACE"), TEXT_SIZE, trace_color)
	_text(Vector2(width - 20, 76), tr("HACK_SECONDS") % ceili(_hack.get_time_left()), TEXT_SIZE, trace_color,
			HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := Rect2(20, 86, width - 40, 16)
	_game.draw_rect(bar, TRACK)
	_game.draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), trace_color)
	_draw_rings()
	_text(RING_CENTER + Vector2(0, 7), "%d/%d" % [_hack.opened, _hack.lock_count], 20, Color.WHITE,
			HORIZONTAL_ALIGNMENT_CENTER)
	if _hack.feedback_age < FEEDBACK_SECONDS and not _hack.feedback.is_empty():
		var is_hit := _hack.feedback == PoliceHack.HIT
		var text := tr("HACK_HIT") if is_hit else tr("HACK_MISS") % roundi(_hack.data.hack_miss_seconds[_hack.level - 1])
		var color := GREEN if is_hit else RED
		color.a = 1.0 - _hack.feedback_age / FEEDBACK_SECONDS
		_text(Vector2(width * 0.5, 470), text, 22, color, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(width * 0.5, 520), tr("HACK_HELP"), TEXT_SIZE, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(width * 0.5, 544), tr("HACK_KEYS"), SMALL_SIZE, DIM_COLOR, HORIZONTAL_ALIGNMENT_CENTER)


## The locks as rings from the outside in: open ones are green, the one that turns has the opening and the dot.
func _draw_rings() -> void:
	var count := _hack.lock_count
	for i in count:
		var radius := lerpf(RING_OUTER, RING_INNER, float(i) / maxf(count - 1, 1.0))
		if i < _hack.opened:
			_game.draw_arc(RING_CENTER, radius, 0.0, TAU, 64, Color(GREEN, 0.75), 3.0, true)
		elif i > _hack.opened:
			_game.draw_arc(RING_CENTER, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.25), 2.0, true)
		else:
			var half := _hack.get_gap_size() * 0.5
			var start := _hack.gap_angle - half - PI * 0.5
			_game.draw_arc(RING_CENTER, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.5), 2.0, true)
			_game.draw_arc(RING_CENTER, radius, start, start + half * 2.0, 16, YELLOW, 9.0, true)
			var dot := RING_CENTER + Vector2(sin(_hack.angle), -cos(_hack.angle)) * radius
			_game.draw_circle(dot, 8.0, GREEN if _hack.is_in_gap() else Color.WHITE)
			_game.draw_arc(dot, 8.0, 0.0, TAU, 24, Color(0, 0, 0, 0.7), 2.0, true)


func _draw_result(width: float) -> void:
	var color := GREEN if _is_won else RED
	_game.draw_arc(RING_CENTER, 70.0, 0.0, TAU, 64, color, 6.0, true)
	_text(RING_CENTER + Vector2(0, 10), "1" if _is_won else "!", 44, color, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(width * 0.5, 410), tr("HACK_WON_TITLE") if _is_won else tr("HACK_LOST_TITLE"), 24, color,
			HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(width * 0.5, 444), tr("HACK_WON_TEXT") if _is_won else tr("HACK_LOST_TEXT"), TEXT_SIZE, Color.WHITE,
			HORIZONTAL_ALIGNMENT_CENTER)
	if _result_age >= RESULT_HOLD:
		_text(Vector2(width * 0.5, 530), tr("HACK_CONTINUE"), SMALL_SIZE, DIM_COLOR, HORIZONTAL_ALIGNMENT_CENTER)


func _text(at: Vector2, text: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var shift := 0.0 if align == HORIZONTAL_ALIGNMENT_LEFT else (width if align == HORIZONTAL_ALIGNMENT_RIGHT else width * 0.5)
	_game.draw_string(_font, at - Vector2(shift, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
