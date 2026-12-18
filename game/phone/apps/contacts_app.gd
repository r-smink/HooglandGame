class_name ContactsApp
extends PhoneApp
## The app Contacts: the friends of the hero with their street, a button to write to them and a button to call.
## The friends are the adults in FRIENDS_FILE. The children have no phone, and the hero is not in his own list.

const ID: StringName = &"contacts"
const FRIENDS_FILE: String = "res://people/data/friends.json"
const ADULT: String = "adult"
const BACKGROUND := Color(0.09, 0.1, 0.12)
const HEADER := Color(0.14, 0.17, 0.22)
const CARD := Color(0.16, 0.18, 0.23)
const TEXT_DIM := Color(1, 1, 1, 0.55)
const CALLING := Color(0.55, 0.9, 0.6)
const ICON := Color(0.3, 0.5, 0.85)
const FONT_TITLE: int = 18
const FONT_TEXT: int = 15
const FONT_SMALL: int = 12

static var _friends: Dictionary[StringName, Dictionary] = {}

var _is_calling_shown: bool = false
var _status: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer


## The adults among the friends by id, in the order of the file.
static func get_friends() -> Dictionary[StringName, Dictionary]:
	if _friends.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FRIENDS_FILE))
		var people: Variant = (data as Dictionary).get("people") if data is Dictionary else null
		if not people is Array:
			push_error("Not a people file: " + FRIENDS_FILE)
			return _friends
		for person: Variant in people:
			if person is Dictionary and str((person as Dictionary).get("kind", "")) == ADULT:
				_friends[StringName(str((person as Dictionary).get("id", "")))] = person
	return _friends


## Who the hero can write to and call: every friend but himself. Who is "first" in the data leads the list.
static func get_contacts() -> Array[StringName]:
	var contacts: Array[StringName] = []
	var friends := get_friends()
	for first: Variant in PhoneCalls.get_data().get("first", []):
		var id := StringName(str(first))
		if friends.has(id) and id != GameState.hero and not contacts.has(id):
			contacts.append(id)
	for id in friends:
		if id != GameState.hero and not contacts.has(id):
			contacts.append(id)
	return contacts


static func is_contact(person: StringName) -> bool:
	return person != GameState.hero and get_friends().has(person)


## The name on screen: the nickname if there is one, otherwise the first name. For somebody who is not in the
## people data, a shop for example, the id with a capital.
static func get_display_name(owner_phone: Phone, person: StringName) -> String:
	if owner_phone != null and owner_phone.parts != null and owner_phone.parts.people != null:
		var known := owner_phone.parts.people.get_display_name(person)
		if not known.is_empty():
			return known
	var friend: Dictionary = get_friends().get(person, {})
	for key: String in ["nickname", "name"]:
		if not str(friend.get(key, "")).is_empty():
			return str(friend[key])
	return String(person).capitalize()


## The first name of a friend who is shown with a nickname, otherwise empty.
static func get_first_name(person: StringName) -> String:
	var friend: Dictionary = get_friends().get(person, {})
	return "" if str(friend.get("nickname", "")).is_empty() else str(friend.get("name", ""))


## The street where a friend lives, without a house number. Empty when it is not in the data.
static func get_street(person: StringName) -> String:
	var friend: Dictionary = get_friends().get(person, {})
	var streets: Variant = PhoneCalls.get_data().get("streets")
	return str((streets as Dictionary).get(str(friend.get("household", "")), "")) if streets is Dictionary else ""


func get_id() -> StringName:
	return ID


func get_title() -> String:
	return tr("PHONE_CALL_TITLE")


func get_color() -> Color:
	return ICON


func _ready() -> void:
	_build()
	_refresh()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and PhoneCalls.is_calling() != _is_calling_shown:
		_refresh()


func opened() -> void:
	_refresh()
	_scroll.scroll_vertical = 0


## Opens the messages with a friend. Returns false when that cannot be.
func message_contact(person: StringName) -> bool:
	if phone == null or not is_contact(person):
		return false
	var messages := phone.get_app(MessagesApp.ID) as MessagesApp
	if messages == null:
		return false
	messages.open_thread(person)
	return true


## Calls a friend. Returns false when that cannot be: no friend, or a call is going on.
func call_contact(person: StringName) -> bool:
	if not is_contact(person) or PhoneCalls.is_calling():
		return false
	PhoneCalls.call_person(person, phone)
	_refresh()
	return true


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
	header.add_child(_make_label(get_title(), FONT_TITLE, Color.WHITE))
	_status = _make_label("", FONT_TEXT, CALLING)
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 8)
	_scroll.add_child(margin)
	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.add_theme_constant_override(&"separation", 6)
	margin.add_child(_rows)


func _refresh() -> void:
	if not is_node_ready():
		return
	_is_calling_shown = PhoneCalls.is_calling()
	_status.visible = _is_calling_shown
	if _is_calling_shown and tr("PHONE_CALL_CALLING").contains("%s"):
		_status.text = tr("PHONE_CALL_CALLING") % get_display_name(phone, PhoneCalls.get_person())
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for person in get_contacts():
		_rows.add_child(_make_row(person))
	_focus_first.call_deferred()


## One friend: the name, the first name and the street, and the two buttons.
func _make_row(person: StringName) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Contact_" + String(person)
	card.add_theme_stylebox_override(&"panel", _make_box(CARD, 8, 8))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 2)
	card.add_child(texts)
	var person_name := _make_label(get_display_name(phone, person), FONT_TEXT + 1, Color.WHITE)
	person_name.name = "Name"
	texts.add_child(person_name)
	var details := PackedStringArray()
	for detail: String in [get_first_name(person), get_street(person)]:
		if not detail.is_empty() and detail != person_name.text:
			details.append(detail)
	var details_label := _make_label(" - ".join(details), FONT_SMALL + 1, TEXT_DIM)
	details_label.name = "Details"
	texts.add_child(details_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	texts.add_child(buttons)
	var message := _make_button(tr("PHONE_CALL_MESSAGE"))
	message.name = "Message"
	message.pressed.connect(func() -> void: message_contact(person))
	buttons.add_child(message)
	var call_button := _make_button(tr("PHONE_CALL_CALL"))
	call_button.name = "Call"
	call_button.disabled = _is_calling_shown
	call_button.pressed.connect(func() -> void: call_contact(person))
	buttons.add_child(call_button)
	return card


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override(&"font_size", FONT_TEXT)
	return button


func _make_box(color: Color, radius: int, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


## Puts the keys of the keyboard on the first button, so the app works without a mouse.
func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		return
	var first := _rows.find_child("Message", true, false) as Button
	if first != null:
		first.grab_focus()
