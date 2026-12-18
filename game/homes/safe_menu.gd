class_name SafeMenu
extends CanvasLayer
## The safe of a home: what the player carries on the left, what lies in the safe on the right.
## A row moves one piece to the other side, the button behind it moves all. Pauses the game while it is open.
## Mouse, arrow keys and controller all work through the ui_ actions.

const MONEY: StringName = &"euros"
const PANEL_COLOR := Color(0.05, 0.07, 0.07, 0.94)
const ROW_WIDTH: float = 300.0

var household: StringName = &""
## Asks how many of an item belong to a running mission, those stay with the player.
var get_locked: Callable = Callable()

var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _status: Label = null
var _lists: Array[VBoxContainer] = []
var _close_button: Button = null


func _init() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24.0)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 12)
	panel.add_child(lines)
	_add_label(lines, tr("SAFE_TITLE"), 32, Color.WHITE)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	lines.add_child(columns)
	for heading: String in ["SAFE_CARRIED", "SAFE_INSIDE"]:
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(ROW_WIDTH + 110.0, 300.0)
		column.add_theme_constant_override("separation", 6)
		columns.add_child(column)
		_add_label(column, tr(heading), 24, Color(0.72, 0.9, 0.62))
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		column.add_child(list)
		_lists.append(list)
	_status = _add_label(lines, "", 20, Color(1, 0.85, 0.5))
	_status.custom_minimum_size = Vector2(0, 28)
	_close_button = Button.new()
	_close_button.text = tr("SAFE_CLOSE")
	_close_button.add_theme_font_size_override("font_size", 22)
	_close_button.pressed.connect(close)
	lines.add_child(_close_button)


func open(home: StringName) -> void:
	if visible:
		return
	household = home
	_status.text = tr("SAFE_HELP")
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()
	_fill(0, 0)


func close() -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before


func _exit_tree() -> void:
	if visible:
		get_tree().paused = false


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("release_mouse") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


## Moves from the player to the safe (side 0) or back (side 1). Returns how much was moved.
func move(side: int, item: StringName, takes_all: bool) -> float:
	var moved := 0.0
	if item == MONEY:
		var euros := INF if takes_all else Safe.MONEY_STEP
		moved = Safe.put_euros(household, euros) if side == 0 else Safe.take_euros(household, euros)
	elif side == 0:
		moved = Safe.put_item(household, item, INF if takes_all else 1.0, _get_locked(item))
	else:
		moved = Safe.take_item(household, item, INF if takes_all else 1.0)
	return moved


static func get_item_name(item: StringName) -> String:
	var key := "ITEM_" + String(item).to_upper()
	var text := TranslationServer.translate(key)
	return String(item).capitalize() if text == StringName(key) else String(text)


func _get_locked(item: StringName) -> float:
	return float(get_locked.call(item)) if get_locked.is_valid() else 0.0


func _on_pressed(side: int, row: int, item: StringName, takes_all: bool) -> void:
	var moved := move(side, item, takes_all)
	if moved <= 0.0:
		_status.text = tr("SAFE_LOCKED")
	elif item == MONEY:
		_status.text = tr("SAFE_PUT_IN" if side == 0 else "SAFE_TAKEN_OUT") % DutchFormat.euros(moved)
	else:
		_status.text = tr("SAFE_PUT_IN" if side == 0 else "SAFE_TAKEN_OUT") % ("%s x %s" % [_format(moved), get_item_name(item)])
	_fill(side, row)


## Builds both lists again and puts the focus back on the row that was used.
func _fill(focus_side: int, focus_row: int) -> void:
	for side in 2:
		for old in _lists[side].get_children():
			_lists[side].remove_child(old)
			old.queue_free()
		var euros := GameState.get_euros() if side == 0 else Safe.get_euros(household)
		_add_row(side, MONEY, tr("SAFE_MONEY"), DutchFormat.euros(euros), euros >= 0.005, false)
		var items: Dictionary[StringName, float] = GameState.items if side == 0 else Safe.get_items(household)
		var names: Array[StringName] = []
		names.assign(items.keys())
		names.sort_custom(func(a: StringName, b: StringName) -> bool: return get_item_name(a) < get_item_name(b))
		for item in names:
			var is_locked := side == 0 and items[item] - _get_locked(item) <= 0.0001
			_add_row(side, item, get_item_name(item), _format(items[item]), not is_locked, is_locked)
	for side: int in [focus_side, 1 - focus_side]:
		var rows := _lists[side].get_children()
		for index: int in range(mini(focus_row, rows.size() - 1), -1, -1):
			var button: Button = rows[index].get_child(0)
			if not button.disabled:
				button.grab_focus()
				return
	_close_button.grab_focus()


func _add_row(side: int, item: StringName, title: String, amount: String, is_enabled: bool, is_locked: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var index := _lists[side].get_child_count()
	var one := _add_button(row, "%s   %s" % [title, amount] + ("   " + tr("SAFE_MISSION") if is_locked else ""))
	one.custom_minimum_size.x = ROW_WIDTH
	one.alignment = HORIZONTAL_ALIGNMENT_LEFT
	one.disabled = not is_enabled
	one.pressed.connect(_on_pressed.bind(side, index, item, false))
	var all := _add_button(row, tr("SAFE_ALL"))
	all.disabled = not is_enabled
	all.pressed.connect(_on_pressed.bind(side, index, item, true))
	_lists[side].add_child(row)


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.add_theme_font_size_override("font_size", 20)
	parent.add_child(button)
	return button


func _add_label(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


static func _format(count: float) -> String:
	return DutchFormat.number(count, 0 if is_equal_approx(count, roundf(count)) else 1)
