class_name MessagesApp
extends PhoneApp
## The app Messages: a list of talks and the messages with one person as bubbles. The hero writes to a friend by
## picking a ready-made message from PhoneCalls.FILE. The friend answers a few seconds later through
## PhoneState.receive(), also when the phone is away by then.

const ID: StringName = &"messages"
const BACKGROUND := Color(0.09, 0.1, 0.12)
const HEADER := Color(0.14, 0.17, 0.22)
const BUBBLE_THEIRS := Color(0.23, 0.26, 0.31)
const BUBBLE_MINE := Color(0.15, 0.44, 0.31)
const TEXT_DIM := Color(1, 1, 1, 0.55)
const UNREAD := Color(1.0, 0.45, 0.35)
const ICON := Color(0.25, 0.7, 0.45)
const BUBBLE_WIDTH: float = 216.0
const ROW_HEIGHT: float = 58.0
const PREVIEW_LENGTH: int = 30
const SCROLL_STEP: int = 70
const FONT_TITLE: int = 18
const FONT_TEXT: int = 15
const FONT_SMALL: int = 12

## Whose messages are on screen, empty for the list of talks.
var _thread: StringName = &""
## Answers that are under way: {"contact": StringName, "text": String, "left": float}.
var _pending: Array[Dictionary] = []
## The ready-made messages that the hero can pick now.
var _choices: Array[Dictionary] = []
var _is_writing: bool = false
var _is_opening: bool = false
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

var _title: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _typing: Label
var _footer: VBoxContainer


## Empty for today, "gisteren" or "3-1" for an older day.
static func get_day_text(day: int) -> String:
	if day >= DayNight.get_day():
		return ""
	if day == DayNight.get_day() - 1:
		return String(TranslationServer.translate(&"PHONE_MSG_YESTERDAY"))
	var date := DayNight.get_date_at(day)
	return "%d-%d" % [date["day"], date["month"]]


static func get_hour_text(hour: float) -> String:
	var minutes := floori(clampf(hour, 0.0, 23.99) * 60.0)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


func get_id() -> StringName:
	return ID


func get_title() -> String:
	return tr("PHONE_MSG_TITLE")


func get_color() -> Color:
	return ICON


func get_badge() -> int:
	return PhoneState.get_unread()


func _ready() -> void:
	_random.randomize()
	_build()
	EventBus.game_event.connect(_on_game_event)
	_refresh()


func _process(delta: float) -> void:
	advance(delta)


func _input(event: InputEvent) -> void:
	# Up and down scroll the messages while there is no list of buttons to walk through.
	if _thread.is_empty() or _is_writing or not is_visible_in_tree():
		return
	for action: StringName in [&"ui_up", &"ui_down"]:
		if event.is_action_pressed(action, true):
			_scroll.scroll_vertical += SCROLL_STEP * (-1 if action == &"ui_up" else 1)
			get_viewport().set_input_as_handled()


func opened() -> void:
	if not _is_opening:
		_thread = &""
	_is_writing = false
	_show_thread()


func closed() -> void:
	_is_writing = false


func go_back() -> bool:
	if _is_writing:
		_is_writing = false
	elif not _thread.is_empty():
		_thread = &""
	else:
		return false
	_refresh()
	return true


## Shows the messages with somebody, also when there are none yet, and takes the phone out in this app.
func open_thread(contact: StringName) -> void:
	_thread = contact
	if phone != null and (not phone.is_open() or phone.get_current_app() != ID):
		_is_opening = true
		if phone.is_open():
			phone.show_app(ID)
		else:
			phone.open(ID)
		_is_opening = false
	_is_writing = false
	_show_thread()


## Whose messages are on screen, empty for the list of talks.
func get_thread_contact() -> StringName:
	return _thread


## True when the hero can write to somebody: only to his friends, not to a shop or a stranger.
func can_write(contact: StringName) -> bool:
	return ContactsApp.is_contact(contact)


## The ready-made messages for somebody at this hour: {"id", "text", "answers", ...}. At most one that is only
## for this friend, the others are for everybody.
func pick_choices(contact: StringName, hour: float = DayNight.get_hour()) -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	var general: Array[Dictionary] = []
	for message in get_messages():
		if message.has("hours") and not PhoneCalls.is_in_hours(hour, message["hours"]):
			continue
		if not message.get("only") is Array:
			general.append(message)
		elif (message["only"] as Array).has(String(contact)):
			own.append(message)
	var count := int(PhoneCalls.get_data().get("choices", 4))
	var picked: Array[Dictionary] = []
	if not own.is_empty():
		picked.append(own[_random.randi_range(0, own.size() - 1)])
	while picked.size() < count and not general.is_empty():
		picked.append(general.pop_at(_random.randi_range(0, general.size() - 1)))
	return picked


## Every ready-made message in the data.
func get_messages() -> Array[Dictionary]:
	var messages: Array[Dictionary] = []
	for message: Variant in PhoneCalls.get_data().get("messages", []):
		if message is Dictionary and (message as Dictionary).has("id") and (message as Dictionary).has("text"):
			messages.append(message)
	return messages


## The hero sends a ready-made message. The friend answers after a moment. Returns false when that cannot be:
## no friend, no such message, or the friend is still typing.
func write(contact: StringName, message_id: String) -> bool:
	if not can_write(contact) or has_pending(contact):
		return false
	for message in get_messages():
		if str(message["id"]) != message_id:
			continue
		_is_writing = false
		_choices = pick_choices(contact)
		var answer := _pick_answer(contact, message)
		if not answer.is_empty() and PhoneCalls.has_blue_heart(contact, _is_mission_running()):
			answer = PhoneCalls.get_blue_heart_text(contact)
		if not answer.is_empty():
			var seconds: Variant = PhoneCalls.get_data().get("answer_seconds")
			var left := 0.0
			if seconds is Array and (seconds as Array).size() == 2:
				left = _random.randf_range(float((seconds as Array)[0]), float((seconds as Array)[1]))
			_pending.append({"contact": contact, "text": answer, "left": left})
		PhoneState.send(contact, _get_text(str(message["text"])))
		return true
	return false


## True while an answer of somebody is under way.
func has_pending(contact: StringName) -> bool:
	for answer in _pending:
		if answer["contact"] == contact:
			return true
	return false


## Lets seconds pass for the answers that are under way.
func advance(seconds: float) -> void:
	var due: Array[Dictionary] = []
	for answer in _pending:
		answer["left"] = float(answer["left"]) - seconds
		if float(answer["left"]) <= 0.0:
			due.append(answer)
	for answer in due:
		_pending.erase(answer)
		PhoneState.receive(answer["contact"], _get_text(str(answer["text"])))


## An answer of this friend to a message. The own answers of the friend come first, with only one of them the
## answers of everybody join in. Never the same one twice in a row.
func _pick_answer(contact: StringName, message: Dictionary) -> String:
	var table: Variant = message.get("answers")
	if not table is Dictionary:
		return ""
	var options: Array = []
	var own: Variant = (table as Dictionary).get(String(contact))
	if own is Array:
		options.append_array(own)
	var general: Variant = (table as Dictionary).get("general")
	if general is Array and options.size() < 2:
		options.append_array(general)
	if options.is_empty():
		return ""
	return str(options[PhoneCalls.pick_index("answer_%s_%s" % [message["id"], contact], options.size())])


## True while a mission runs: then nobody has a blue heart in the agenda.
func _is_mission_running() -> bool:
	return phone != null and phone.parts != null and phone.parts.missions != null and phone.parts.missions.run != null


## A text from the data with the names of who plays which role: "Boone" becomes the name of the hero.
func _get_text(text: String) -> String:
	if phone == null or phone.parts == null:
		return text
	if phone.parts.missions != null:
		return phone.parts.missions.get_text(text)
	return Cast.swap_names(text, phone.parts.people.get_hero_names()) if phone.parts.people != null else text


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event != PhoneState.EVENT_MESSAGE and event != PhoneState.EVENT_SENT:
		return
	if not is_visible_in_tree():
		return
	if not _thread.is_empty() and str(data.get("contact", "")) == String(_thread):
		PhoneState.mark_read(_thread)
	_refresh()


func _show_thread() -> void:
	if not _thread.is_empty():
		PhoneState.mark_read(_thread)
		_choices = pick_choices(_thread)
	_refresh()


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override(&"separation", 4)
	add_child(column)
	var header := PanelContainer.new()
	header.add_theme_stylebox_override(&"panel", _make_box(HEADER, 0, 10))
	column.add_child(header)
	_title = _make_label("", FONT_TITLE, Color.WHITE)
	_title.clip_text = true
	header.add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	# Keeps the newest message in view when messages are added.
	bar.changed.connect(func() -> void:
		if not _thread.is_empty():
			_scroll.scroll_vertical = ceili(bar.max_value))
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 8)
	_scroll.add_child(margin)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override(&"separation", 6)
	margin.add_child(_rows)
	_typing = _make_label("", FONT_SMALL, TEXT_DIM)
	_typing.name = "Typing"
	column.add_child(_typing)
	_footer = VBoxContainer.new()
	_footer.name = "Footer"
	_footer.add_theme_constant_override(&"separation", 4)
	column.add_child(_footer)


func _refresh() -> void:
	if not is_node_ready():
		return
	for parent: Node in [_rows, _footer]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	if _thread.is_empty():
		_fill_talks()
	else:
		_fill_thread()
	_focus_first.call_deferred()


func _fill_talks() -> void:
	_title.text = get_title()
	_typing.hide()
	var talks := PhoneState.get_talks()
	if talks.is_empty():
		var empty := _make_label(tr("PHONE_MSG_EMPTY"), FONT_TEXT, TEXT_DIM)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(empty)
	for talk in talks:
		_rows.add_child(_make_talk_row(talk))
	if phone != null and phone.get_app(ContactsApp.ID) != null:
		var contacts := _make_button(tr("PHONE_MSG_NEW"))
		contacts.name = "New"
		contacts.pressed.connect(func() -> void: phone.show_app(ContactsApp.ID))
		_footer.add_child(contacts)


func _fill_thread() -> void:
	_title.text = ContactsApp.get_display_name(phone, _thread)
	var last_day := -1
	for message in PhoneState.get_thread(_thread):
		var day := int(_get_number(message.get("day"), 1.0))
		if day != last_day:
			last_day = day
			var date := _make_label(DayNight.get_date_text_at(day), FONT_SMALL, TEXT_DIM)
			date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_rows.add_child(date)
		_rows.add_child(_make_bubble(message))
	_typing.visible = has_pending(_thread)
	_typing.text = tr("PHONE_MSG_TYPING") % _title.text if tr("PHONE_MSG_TYPING").contains("%s") else "..."
	if not can_write(_thread):
		return
	if not _is_writing:
		var write_button := _make_button(tr("PHONE_MSG_WRITE"))
		write_button.name = "Write"
		write_button.disabled = has_pending(_thread)
		write_button.pressed.connect(func() -> void:
			_is_writing = true
			_refresh())
		_footer.add_child(write_button)
		return
	for choice in _choices:
		var id := str(choice["id"])
		var button := _make_button(_get_text(str(choice["text"])))
		button.name = "Choice_" + id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(func() -> void:
			if not write(_thread, id):
				_is_writing = false
			_refresh())
		_footer.add_child(button)
	var cancel := _make_button(tr("PHONE_MSG_CANCEL"))
	cancel.name = "Cancel"
	cancel.pressed.connect(func() -> void:
		_is_writing = false
		_refresh())
	_footer.add_child(cancel)


## One talk in the list: the name, the start of the last message, when it came and how many are unread.
func _make_talk_row(contact: StringName) -> Button:
	var thread := PhoneState.get_thread(contact)
	var last := thread[-1]
	var unread := PhoneState.get_unread(contact)
	var row := Button.new()
	row.name = "Talk_" + String(contact)
	row.custom_minimum_size.y = ROW_HEIGHT
	row.pressed.connect(func() -> void: open_thread(contact))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 10)
	row.add_child(margin)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(line)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	var contact_name := _make_label(ContactsApp.get_display_name(phone, contact), FONT_TEXT + 1, Color.WHITE)
	contact_name.clip_text = true
	texts.add_child(contact_name)
	var preview := str(last.get("text", "")).replace("\n", " ")
	if preview.length() > PREVIEW_LENGTH:
		preview = preview.left(PREVIEW_LENGTH).strip_edges() + "..."
	if str(last.get("from", "")) == PhoneState.ME and tr("PHONE_MSG_ME").contains("%s"):
		preview = tr("PHONE_MSG_ME") % preview
	var preview_label := _make_label(preview, FONT_SMALL + 1, Color.WHITE if unread > 0 else TEXT_DIM)
	preview_label.clip_text = true
	texts.add_child(preview_label)
	var side_texts := VBoxContainer.new()
	side_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(side_texts)
	var when := get_day_text(int(_get_number(last.get("day"), 1.0)))
	if when.is_empty():
		when = get_hour_text(_get_number(last.get("hour"), 0.0))
	var when_label := _make_label(when, FONT_SMALL, TEXT_DIM)
	when_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side_texts.add_child(when_label)
	var unread_label := _make_label(str(unread) if unread > 0 else "", FONT_TEXT, UNREAD)
	unread_label.name = "Unread"
	unread_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side_texts.add_child(unread_label)
	return row


## One message: on the right when the hero wrote it, on the left when it came in.
func _make_bubble(message: Dictionary) -> BoxContainer:
	var is_mine := str(message.get("from", "")) == PhoneState.ME
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_END if is_mine else BoxContainer.ALIGNMENT_BEGIN
	var bubble := PanelContainer.new()
	bubble.name = "Mine" if is_mine else "Theirs"
	bubble.add_theme_stylebox_override(&"panel", _make_box(BUBBLE_MINE if is_mine else BUBBLE_THEIRS, 10, 8))
	line.add_child(bubble)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 0)
	bubble.add_child(texts)
	var text := _make_label(str(message.get("text", "")), FONT_TEXT, Color.WHITE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var width := get_theme_default_font().get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_TEXT).x
	text.custom_minimum_size.x = clampf(ceilf(width) + 2.0, 40.0, BUBBLE_WIDTH)
	texts.add_child(text)
	var when := _make_label(get_hour_text(_get_number(message.get("hour"), 0.0)), FONT_SMALL, TEXT_DIM)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	texts.add_child(when)
	return line


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override(&"font_size", FONT_TEXT)
	return button


func _make_box(color: Color, radius: int, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


## A save can be damaged or edited.
func _get_number(value: Variant, fallback: float) -> float:
	return float(value) if value is float or value is int else fallback


## Puts the keys of the keyboard on the first button, so the app works without a mouse.
func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	var parents: Array[Node] = [_rows, _footer] if _thread.is_empty() else [_footer, _rows]
	for parent in parents:
		for child in parent.get_children():
			if child is Button and not (child as Button).disabled:
				(child as Button).grab_focus()
				return
