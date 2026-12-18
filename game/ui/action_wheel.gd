class_name ActionWheel
extends CanvasLayer
## A round menu with the things the hero can do, so that not every action needs its own key. Choosing an entry
## sends its input action, so the system that owns the action decides what happens, exactly as with its own key.
##
## Open with the action "action_menu". Hold the key, point and let go to choose at once; or tap it and choose
## with a click, the accept key or the key itself again. Esc closes it.
## An entry with "needs_item" is only shown while the hero carries that item. An action that only this menu sends
## needs no key: the menu adds it to the input map when it is missing.

signal opened
signal closed
signal chosen(id: StringName)

const GROUP: StringName = &"action_wheel"
const ACTION: StringName = &"action_menu"
const DATA_PATH: String = "res://ui/data/action_wheel.json"
const LAYER: int = 5
const WHEN_ANY: String = "any"
const WHEN_FOOT: String = "foot"
const WHEN_VEHICLE: String = "vehicle"
const WHEN_MOTOR: String = "motor"
const WHEN_BIKE: String = "bike"
const NONE: int = -1
const BACK_COLOR := Color(0.06, 0.07, 0.09, 0.82)
const SLICE_COLOR := Color(0.16, 0.18, 0.22, 0.9)
const PICK_COLOR := Color(0.95, 0.68, 0.16, 0.95)
const LINE_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const TEXT_COLOR := Color(1.0, 1.0, 1.0)
const PICK_TEXT_COLOR := Color(0.08, 0.08, 0.1)
const ARC_STEPS: int = 20
## Start option that opens the menu with one entry picked, for a screenshot.
const DEMO_OPTION: String = "--wheel"
const DEMO_FRAMES: int = 20

var player: Player = null
var missions: Missions = null
var police: Police = null
var phone: Phone = null
## Anybody can add a check that returns true while the menu must stay away.
var blockers: Array[Callable] = []
## Without a captured mouse another menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"

var _data: Dictionary = {}
var _shown: Array[Dictionary] = []
var _picked: int = NONE
var _is_open: bool = false
var _held_seconds: float = 0.0
var _is_key_down: bool = false
var _old_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _face: Control = null
var _demo_frames: int = -1


static func find(from: Node) -> ActionWheel:
	return from.get_tree().get_first_node_in_group(GROUP) as ActionWheel if from.is_inside_tree() else null


static func load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return parsed if parsed is Dictionary else {}


func setup(parts: GameParts) -> void:
	player = parts.player
	missions = parts.missions
	police = parts.police
	phone = parts.phone


func _init() -> void:
	_data = load_data()
	for entry: Variant in _data.get("entries", []):
		var action := StringName(str((entry as Dictionary).get("action", ""))) if entry is Dictionary else &""
		if not action.is_empty() and not InputMap.has_action(action):
			InputMap.add_action(action)


func _ready() -> void:
	add_to_group(GROUP)
	layer = LAYER
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	_face.hide()
	add_child(_face)
	if OS.get_cmdline_user_args().has(DEMO_OPTION):
		_demo_frames = DEMO_FRAMES


func _exit_tree() -> void:
	if _is_open:
		close()


func is_open() -> bool:
	return _is_open


func get_number(key: String) -> float:
	return float(_data.get(key, 0.0))


## The entries for where the hero is now, in the order of the data file.
func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for entry: Variant in _data.get("entries", []):
		if entry is Dictionary and _fits(str((entry as Dictionary).get("when", WHEN_ANY))) and _has_item(entry):
			entries.append(entry)
	return entries


func get_shown_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry in _shown:
		ids.append(StringName(str(entry.get("id", ""))))
	return ids


func get_picked() -> StringName:
	return StringName(str(_shown[_picked].get("id", ""))) if _picked != NONE else &""


func can_open() -> bool:
	if get_tree().paused or (player != null and not player.can_act()):
		return false
	if missions != null and missions.is_talking():
		return false
	if police != null and police.is_arresting():
		return false
	if phone != null and phone.is_open():
		return false
	for blocker in blockers:
		if blocker.call():
			return false
	return true


func open() -> bool:
	if _is_open or not can_open():
		return false
	_shown = get_entries()
	if _shown.is_empty():
		return false
	_is_open = true
	_picked = NONE
	_held_seconds = 0.0
	_old_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if needs_mouse:
		get_viewport().warp_mouse(_get_center())
	_face.show()
	_face.queue_redraw()
	opened.emit()
	return true


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_is_key_down = false
	_picked = NONE
	Input.mouse_mode = _old_mouse_mode
	if _face != null:
		_face.hide()
	closed.emit()


## Points at a direction on screen, seen from the middle. Inside the dead zone nothing is picked.
func point_at(direction: Vector2, dead_zone: float) -> void:
	var picked := NONE
	if direction.length() >= dead_zone and not _shown.is_empty():
		picked = get_slice(direction, _shown.size())
	if picked != _picked:
		_picked = picked
		_face.queue_redraw()


func pick(id: StringName) -> bool:
	var index := get_shown_ids().find(id)
	if index == NONE:
		return false
	_picked = index
	return true


## Closes the menu and does what is picked. Returns false when nothing was picked.
func choose() -> bool:
	if not _is_open or _picked == NONE:
		close()
		return false
	var entry := _shown[_picked]
	close()
	chosen.emit(StringName(str(entry.get("id", ""))))
	_send.call_deferred(StringName(str(entry.get("action", ""))))
	return true


## The slice a direction falls in. Slice 0 is centred straight up and they go clockwise.
static func get_slice(direction: Vector2, count: int) -> int:
	if count <= 0:
		return NONE
	var step := TAU / count
	var angle := fposmod(direction.angle() + PI / 2.0 + step / 2.0, TAU)
	return mini(int(angle / step), count - 1)


## The middle of a slice as a direction of length one.
static func get_direction(index: int, count: int) -> Vector2:
	return Vector2.UP.rotated(TAU * index / maxi(count, 1))


func _process(delta: float) -> void:
	if _demo_frames >= 0:
		_demo_frames -= 1
		if _demo_frames < 0 and open():
			point_at(Vector2.RIGHT, 0.0)
	if not _is_open:
		return
	if not can_open():
		close()
		return
	if _is_key_down:
		_held_seconds += delta
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() >= get_number("stick_dead_zone"):
		point_at(stick, 0.0)


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventMouseMotion:
		point_at((event as InputEventMouseMotion).position - _get_center(), get_number("dead_zone"))
		return
	if event is InputEventJoypadMotion or event is InputEventAction:
		return
	if event.is_action_released(ACTION):
		# Held and let go: choose at once. A short tap leaves the menu open.
		var was_held := _is_key_down and _held_seconds >= get_number("hold_seconds")
		_is_key_down = false
		if was_held:
			choose()
	elif event.is_pressed() and not event.is_echo():
		if event.is_action("release_mouse") or event.is_action("ui_cancel"):
			close()
		elif event.is_action(ACTION) or event.is_action("ui_accept") or event.is_action("attack"):
			choose()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _is_open or not event.is_action_pressed(ACTION) or event.is_echo():
		return
	if needs_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if open():
		_is_key_down = true
		get_viewport().set_input_as_handled()


func _fits(when: String) -> bool:
	var is_driving := player != null and player.is_driving()
	var is_bike := is_driving and player.vehicle is Bicycle
	match when:
		WHEN_FOOT:
			return not is_driving
		WHEN_VEHICLE:
			return is_driving
		WHEN_MOTOR:
			return is_driving and not is_bike
		WHEN_BIKE:
			return is_bike
	return true


## True when the entry needs no item, or the hero carries at least one of it.
static func _has_item(entry: Dictionary) -> bool:
	var item := str(entry.get("needs_item", ""))
	return item.is_empty() or GameState.count_item(StringName(item)) >= 1.0


## Sends the action as if its own key was pressed and let go.
func _send(action: StringName) -> void:
	if action.is_empty() or not InputMap.has_action(action):
		return
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)


func _get_center() -> Vector2:
	return get_viewport().get_visible_rect().size / 2.0


func _draw_face() -> void:
	var count := _shown.size()
	if count == 0:
		return
	var center := _face.size / 2.0
	var outer := get_number("radius")
	var inner := get_number("inner_radius")
	var step := TAU / count
	var font := ThemeDB.fallback_font
	var font_size := int(get_number("font_size"))
	for index in count:
		var middle := -PI / 2.0 + step * index
		var points := PackedVector2Array()
		for part in ARC_STEPS + 1:
			points.append(center + Vector2.from_angle(middle - step / 2.0 + step * part / ARC_STEPS) * outer)
		for part in ARC_STEPS + 1:
			points.append(center + Vector2.from_angle(middle + step / 2.0 - step * part / ARC_STEPS) * inner)
		_face.draw_colored_polygon(points, PICK_COLOR if index == _picked else SLICE_COLOR)
		points.append(points[0])
		_face.draw_polyline(points, LINE_COLOR, 1.5, true)
		var text := tr(str(_shown[index].get("label", "")))
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := center + Vector2.from_angle(middle) * (inner + outer) / 2.0
		_face.draw_string(font, at + Vector2(-text_size.x / 2.0, text_size.y / 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				font_size, PICK_TEXT_COLOR if index == _picked else TEXT_COLOR)
	_face.draw_circle(center, inner - 4.0, BACK_COLOR)
	var hint := tr("WHEEL_HINT") if _picked == NONE else tr(str(_shown[_picked].get("label", "")))
	var hint_size := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, inner * 1.7, font_size - 4)
	_face.draw_string(font, center + Vector2(-inner * 0.85, hint_size.y / 4.0), hint, HORIZONTAL_ALIGNMENT_CENTER,
			inner * 1.7, font_size - 4, TEXT_COLOR)
