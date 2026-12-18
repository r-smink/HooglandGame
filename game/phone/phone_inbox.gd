class_name PhoneInbox
extends Node
## Tells the hero what comes in on the phone: a banner for every message and every new app, and once per game a
## hint about the key that takes the phone out.

## The app that a banner of a message opens.
const MESSAGES_APP: StringName = &"messages"
## Key in the saved state of the phone: the hint about the key was shown.
const HINT_KEY: String = "hint_shown"

var _parts: GameParts = null


func setup(parts: GameParts) -> void:
	_parts = parts


func _ready() -> void:
	EventBus.game_event.connect(_on_game_event)
	if not has_seen_hint():
		get_tree().create_timer(Phone.SETTINGS.hint_delay_seconds, false).timeout.connect(show_hint)


## The banner of a message: the name of the sender and the start of the text.
func announce_message(contact: StringName, text: String) -> void:
	var phone := _get_phone()
	if phone != null:
		phone.notify(get_sender_name(contact), get_preview(text, Phone.SETTINGS.preview_length), MESSAGES_APP)


## The banner of a new app.
func announce_app(app: StringName) -> void:
	var phone := _get_phone()
	if phone == null:
		return
	phone.refresh()
	var installed := phone.get_app(app)
	var title := installed.get_title() if installed != null else String(app).capitalize()
	phone.notify(tr("PHONE_APP_INSTALLED_TITLE"), tr("PHONE_APP_INSTALLED") % title, app if installed != null else &"")


## Tells once per game which key takes the phone out. Returns false when it was told before.
func show_hint() -> bool:
	var phone := _get_phone()
	if phone == null or has_seen_hint():
		return false
	if not GameState.extra.get(PhoneState.KEY) is Dictionary:
		GameState.extra[PhoneState.KEY] = {}
	GameState.extra[PhoneState.KEY][HINT_KEY] = true
	phone.notify(tr("PHONE_HINT_TITLE"), tr("PHONE_HINT") % Phone.get_key_text())
	return true


static func has_seen_hint() -> bool:
	var state: Variant = GameState.extra.get(PhoneState.KEY)
	return state is Dictionary and (state as Dictionary).get(HINT_KEY) == true


## The name on screen of who sent a message.
func get_sender_name(contact: StringName) -> String:
	var sender := ""
	if _parts != null and is_instance_valid(_parts.people):
		sender = _parts.people.get_display_name(contact)
	return sender if not sender.is_empty() else String(contact).capitalize()


## The start of a text on one line, cut at a word.
static func get_preview(text: String, length: int) -> String:
	var line := " ".join(text.split("\n", false)).strip_edges()
	if line.length() <= length:
		return line
	var cut := line.left(length)
	var space := cut.rfind(" ")
	if space > length / 2.0:
		cut = cut.left(space)
	return cut.rstrip(" ,.;:!?") + "..."


func _get_phone() -> Phone:
	if _parts != null and is_instance_valid(_parts.phone):
		return _parts.phone
	return Phone.find(self)


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == PhoneState.EVENT_MESSAGE:
		announce_message(StringName(str(data.get("contact", ""))), str(data.get("text", "")))
	elif event == PhoneState.EVENT_APP:
		announce_app(StringName(str(data.get("app", ""))))
