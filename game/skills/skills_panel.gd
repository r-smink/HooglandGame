class_name SkillsPanel
extends CanvasLayer
## The levels of all activities: level, progress and what the next level gives, read from Skills.
## Opens with the "skills" action and pauses the game. A banner with a chime tells about every new level.

const ACTION: StringName = &"skills"
const TOAST_SECONDS: float = 4.5
const BAR_WIDTH: float = 640.0
const REACHED := Color(0.72, 0.9, 0.62)
const AHEAD := Color(0.62, 0.65, 0.65)
const GOLD := Color(1.0, 0.85, 0.4)
const MIX_RATE: int = 22050

## Without a captured mouse another menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"

var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _toast_left: float = 0.0

@onready var _screen: Control = %Screen
@onready var _rows: VBoxContainer = %Rows
@onready var _close: Button = %Close
@onready var _toast: Control = %Toast
@onready var _toast_title: Label = %ToastTitle
@onready var _toast_text: Label = %ToastText
@onready var _chime: AudioStreamPlayer = %Chime


func _ready() -> void:
	_add_action()
	_chime.stream = create_chime()
	_close.pressed.connect(close)
	EventBus.skill_changed.connect(_on_skill_changed)


func is_open() -> bool:
	return _screen.visible


func open() -> void:
	if is_open() or get_tree().paused:
		return
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_fill()
	_screen.show()
	_close.grab_focus()


func close() -> void:
	if not is_open():
		return
	_screen.hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before


func _exit_tree() -> void:
	if is_open():
		get_tree().paused = false


## Shows the banner of a new level.
func show_level_up(skill: StringName, level: int) -> void:
	_toast_title.text = tr("SKILLS_LEVEL_UP") % [tr(Skills.get_name_key(skill)), level]
	_toast_text.text = describe(Skills.get_perk_keys(skill, level))
	_toast_text.visible = not _toast_text.text.is_empty()
	_toast_left = TOAST_SECONDS
	_toast.modulate.a = 1.0
	_toast.show()
	if AudioServer.get_driver_name() != "Dummy":
		_chime.play()


func get_toast_text() -> String:
	return _toast_title.text if _toast.visible else ""


## What the panel says about one skill, top to bottom: name, level, experience, next level, then every special level.
static func get_lines(skill: StringName) -> PackedStringArray:
	var level := Skills.get_level(skill)
	var lines := PackedStringArray([TranslationServer.translate(Skills.get_name_key(skill)), _text("SKILLS_LEVEL") % level])
	if level >= Skills.get_max_level():
		lines.append(_text("SKILLS_MAX"))
		lines.append("")
	else:
		var from := Skills.get_xp_for(skill, level)
		var done := floori(Skills.get_xp(skill) - from)
		lines.append(_text("SKILLS_XP") % [done, roundi(Skills.get_xp_for(skill, level + 1) - from), level + 1])
		lines.append(_text("SKILLS_NEXT") % [level + 1, describe(Skills.get_perk_keys(skill, level + 1))])
	for special in Skills.get_perk_levels(skill):
		lines.append(_text("SKILLS_SPECIAL") % [special, _text(Skills.get_level_perk_key(skill, special))])
	return lines


## The texts of a list of keys as one line.
static func describe(keys: PackedStringArray) -> String:
	var texts := PackedStringArray()
	for key in keys:
		texts.append(_text(key))
	return " ".join(texts)


## A short rising chime, made here so no sound file is needed.
static func create_chime() -> AudioStreamWAV:
	var notes: Array[float] = [659.3, 880.0, 1318.5]
	var note_seconds := 0.13
	var total := roundi(MIX_RATE * (note_seconds * notes.size() + 0.35))
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		var time := float(i) / MIX_RATE
		var sample := 0.0
		for n in notes.size():
			var since := time - n * note_seconds
			if since >= 0.0:
				sample += sin(TAU * notes[n] * since) * exp(-since * 9.0) * minf(since * 400.0, 1.0)
		# Fades to silence, so it ends without a tick.
		sample *= minf((total - i) / (MIX_RATE * 0.05), 1.0)
		data.encode_s16(i * 2, roundi(clampf(sample * 0.4, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream


func _process(delta: float) -> void:
	if not _toast.visible:
		return
	_toast_left -= delta
	_toast.modulate.a = clampf(_toast_left / 0.5, 0.0, 1.0)
	_toast.visible = _toast_left > 0.0


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel") or event.is_action_pressed(ACTION):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not is_open() and _may_open():
		open()
		get_viewport().set_input_as_handled()


func _may_open() -> bool:
	return not needs_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _on_skill_changed(skill: StringName, level: int) -> void:
	show_level_up(skill, level)
	if is_open():
		_fill()


func _fill() -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	for skill in Skills.get_ids():
		_add_row(skill)


func _add_row(skill: StringName) -> void:
	var lines := get_lines(skill)
	var level := Skills.get_level(skill)
	var row := VBoxContainer.new()
	row.name = String(skill)
	row.add_theme_constant_override("separation", 4)
	_rows.add_child(row)
	var head := HBoxContainer.new()
	row.add_child(head)
	var title := _add_label(head, lines[0], 30, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_label(head, lines[1], 30, GOLD)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(BAR_WIDTH, 20.0)
	bar.max_value = 1.0
	bar.value = Skills.get_progress(skill)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.14)
	track.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", track)
	row.add_child(bar)
	_add_label(row, lines[2], 20, AHEAD)
	if not lines[3].is_empty():
		_add_label(row, lines[3], 22, Color.WHITE)
	var specials := Skills.get_perk_levels(skill)
	for i in specials.size():
		var reached := level >= specials[i]
		_add_label(row, lines[4 + i] + ("  " + tr("SKILLS_REACHED") if reached else ""), 20, REACHED if reached else AHEAD)
	var hint := Skills.get_hint_key(skill)
	if not hint.is_empty():
		_add_label(row, tr(hint), 18, AHEAD)


func _add_label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.custom_minimum_size.x = 0.0
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


## Until core/input_settings.gd knows the action.
func _add_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	InputMap.action_add_event(ACTION, key)
	var pad := InputEventJoypadButton.new()
	pad.device = -1
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	InputMap.action_add_event(ACTION, pad)


static func _text(key: String) -> String:
	return String(TranslationServer.translate(key))
