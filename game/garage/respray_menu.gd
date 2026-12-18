class_name ResprayMenu
extends CanvasLayer
## Choice of a colour for the vehicle in the bay, and the dark moment in which it is sprayed. Pauses the game.
## The vehicle shows the colour that has the focus. Mouse, arrow keys and controller all work.

signal chosen(color: Color)

const SWATCH := Vector2(92, 62)
const HISS_RATE: int = 22050

var _vehicle: RaycastVehicle = null
var _before: Color = Color.WHITE
var _colors: Array[Color] = []
var _names: PackedStringArray = []
var _buttons: Array[Button] = []
var _is_spraying: bool = false
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

@onready var _panel: Control = %Panel
@onready var _title: Label = %Title
@onready var _balance: Label = %Balance
@onready var _price: Label = %Price
@onready var _grid: GridContainer = %Grid
@onready var _color_name: Label = %ColorName
@onready var _status: Label = %Status
@onready var _close_button: Button = %Close
@onready var _fade: ColorRect = %Fade
@onready var _hiss: AudioStreamPlayer = %Hiss


func _ready() -> void:
	hide()
	_fade.hide()
	_hiss.stream = create_hiss()
	_close_button.pressed.connect(close)


func is_open() -> bool:
	return visible


## The colour of the vehicle before the menu opened.
func get_color_before() -> Color:
	return _before


## current is the place in the list of the colour that the vehicle has now, or -1.
func open(title: String, price_text: String, colors: Array[Color], names: PackedStringArray, current: int,
		vehicle: RaycastVehicle) -> void:
	if visible:
		return
	_vehicle = vehicle
	_before = VehiclePaint.get_color(vehicle)
	_colors = colors
	_names = names
	_title.text = title
	_price.text = price_text
	_balance.text = tr("SHOP_BALANCE") % DutchFormat.euros(GameState.get_euros())
	_status.text = ""
	for old in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	_buttons.clear()
	for i in colors.size():
		var button := _create_swatch(colors[i], i == current)
		button.focus_entered.connect(_on_swatch_focused.bind(i))
		button.mouse_entered.connect(button.grab_focus)
		button.pressed.connect(_on_swatch_pressed.bind(i))
		_grid.add_child(button)
		_buttons.append(button)
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_panel.show()
	show()
	_color_name.text = _names[current] if current >= 0 else ""
	if not _buttons.is_empty():
		_buttons[maxi(current, 0)].grab_focus()


## Closes without a new colour.
func close() -> void:
	if not visible or _is_spraying:
		return
	if is_instance_valid(_vehicle):
		VehiclePaint.set_color(_vehicle, _before)
	_leave()


func show_status(text: String) -> void:
	_status.text = text


## Goes dark with the hiss of the spray gun. The game stays paused until finish().
func play(spray_seconds: float, fade_seconds: float) -> void:
	_is_spraying = true
	_panel.hide()
	await _fade_to(1.0, fade_seconds)
	_hiss.play()
	await get_tree().create_timer(spray_seconds, true, false, true).timeout
	_hiss.stop()


func finish(fade_seconds: float) -> void:
	await _fade_to(0.0, fade_seconds)
	_is_spraying = false
	_leave()


func _leave() -> void:
	hide()
	_fade.hide()
	_vehicle = null
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _fade_to(alpha: float, seconds: float) -> void:
	if alpha > 0.0 and not _fade.visible:
		_fade.modulate.a = 0.0
		_fade.show()
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", alpha, maxf(seconds, 0.01))
	await tween.finished
	_fade.visible = alpha > 0.0


func _create_swatch(color: Color, is_current: bool) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size = SWATCH
	button.text = tr("GARAGE_CURRENT") if is_current else ""
	button.add_theme_font_size_override("font_size", 18)
	var ink := Color.BLACK if color.get_luminance() > 0.45 else Color.WHITE
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, ink)
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	box.set_border_width_all(2)
	box.border_color = Color(0, 0, 0, 0.5)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, box)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_corner_radius_all(6)
	ring.set_border_width_all(5)
	ring.border_color = Color.WHITE
	ring.set_expand_margin_all(3.0)
	button.add_theme_stylebox_override("focus", ring)
	return button


func _on_swatch_focused(index: int) -> void:
	_color_name.text = _names[index]
	if is_instance_valid(_vehicle):
		VehiclePaint.set_color(_vehicle, _colors[index])


func _on_swatch_pressed(index: int) -> void:
	if not _is_spraying:
		chosen.emit(_colors[index])


## One second of air through a nozzle that loops: noise that swells and fades with the hand of the sprayer.
static func create_hiss() -> AudioStreamWAV:
	var count := HISS_RATE
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 1507
	var last := 0.0
	for i in count:
		var time := float(i) / count
		var noise := random.randf_range(-1.0, 1.0)
		# The difference of two samples keeps the high tones.
		var value := (noise - last) * 0.6 + noise * 0.15
		last = noise
		value *= 0.55 + 0.45 * sin(TAU * time * 2.0) * sin(TAU * time)
		bytes.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 0.4 * 32767.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = HISS_RATE
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = count
	sound.data = bytes
	return sound
