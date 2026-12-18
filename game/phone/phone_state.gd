class_name PhoneState
extends RefCounted
## What is on the phone of the hero: messages, installed apps and the waypoint. This is the state only, saved in
## GameState. Every system reads and writes it through the static functions, without a reference to a node.
## The screen is Phone, the apps are PhoneApp.

## GameState.extra[KEY] is {"threads": {"colin": [{"from": "colin", "text": "...", "tag": "", "day": 3, "hour": 9.5,
## "read": false}]}, "apps": ["scanner"], "waypoint": [12.0, -40.5]}.
const KEY: String = "phone"
## The sender of a message that the hero wrote.
const ME: String = "me"
## Sent through EventBus.game_event. A message came in: {"contact", "text", "tag"}.
const EVENT_MESSAGE: StringName = &"phone_message"
## The hero sent a message: {"contact", "text", "tag"}.
const EVENT_SENT: StringName = &"phone_sent"
## The hero called somebody: {"person"}.
const EVENT_CALLED: StringName = &"phone_called"
## {"app"}.
const EVENT_APP: StringName = &"phone_app_installed"
## The waypoint was set or cleared: {"set": true}.
const EVENT_WAYPOINT: StringName = &"phone_waypoint"
const MAX_MESSAGES: int = 60


## A message comes in. `contact` is a person id, `text` is Dutch as shown on screen. A `tag` names the message, so
## the sender can ask has_message() and never sends it twice.
static func receive(contact: StringName, text: String, tag: String = "") -> void:
	_add(contact, String(contact), text, tag, false)
	EventBus.game_event.emit(EVENT_MESSAGE, {"contact": String(contact), "text": text, "tag": tag})


## The hero sends a message.
static func send(contact: StringName, text: String, tag: String = "") -> void:
	_add(contact, ME, text, tag, true)
	EventBus.game_event.emit(EVENT_SENT, {"contact": String(contact), "text": text, "tag": tag})


## The messages with somebody, oldest first: {"from", "text", "tag", "day", "hour", "read"}.
static func get_thread(contact: StringName) -> Array[Dictionary]:
	var thread: Array[Dictionary] = []
	var stored: Variant = _get_threads().get(String(contact))
	if stored is Array:
		for message: Variant in stored:
			if message is Dictionary:
				thread.append(message)
	return thread


## Everybody with at least one message, the newest talk first.
static func get_talks() -> Array[StringName]:
	var talks: Array[StringName] = []
	for contact: Variant in _get_threads():
		if not get_thread(StringName(str(contact))).is_empty():
			talks.append(StringName(str(contact)))
	talks.sort_custom(func(a: StringName, b: StringName) -> bool: return _get_age(a) > _get_age(b))
	return talks


## Unread messages of somebody, or of everybody with an empty contact.
static func get_unread(contact: StringName = &"") -> int:
	var count := 0
	for talk in get_talks() if contact.is_empty() else ([contact] as Array[StringName]):
		for message in get_thread(talk):
			if message.get("read") != true:
				count += 1
	return count


static func mark_read(contact: StringName) -> void:
	for message in get_thread(contact):
		message["read"] = true


## A message with this tag came in or was sent, with anybody.
static func has_message(tag: String) -> bool:
	for talk in get_talks():
		for message in get_thread(talk):
			if str(message.get("tag", "")) == tag:
				return true
	return false


## The hero calls somebody. Who listens decides what is said.
static func call_person(person: StringName) -> void:
	EventBus.game_event.emit(EVENT_CALLED, {"person": String(person)})


static func has_app(app: StringName) -> bool:
	var apps: Variant = _get_state().get("apps")
	return apps is Array and (apps as Array).has(String(app))


static func install_app(app: StringName) -> void:
	if has_app(app):
		return
	var state := _get_state()
	var apps: Array = state["apps"] if state.get("apps") is Array else []
	apps.append(String(app))
	state["apps"] = apps
	EventBus.game_event.emit(EVENT_APP, {"app": String(app)})


static func has_waypoint() -> bool:
	return get_waypoint().is_finite()


## The waypoint on the ground (y is 0), or INF when there is none.
static func get_waypoint() -> Vector3:
	var at: Variant = _get_state().get("waypoint")
	if at is Array and (at as Array).size() == 2 and _is_number((at as Array)[0]) and _is_number((at as Array)[1]):
		return Vector3(float((at as Array)[0]), 0.0, float((at as Array)[1]))
	return Vector3.INF


static func set_waypoint(at: Vector3) -> void:
	_get_state()["waypoint"] = [snappedf(at.x, 0.1), snappedf(at.z, 0.1)]
	EventBus.game_event.emit(EVENT_WAYPOINT, {"set": true})


static func clear_waypoint() -> void:
	if not has_waypoint():
		return
	_get_state().erase("waypoint")
	EventBus.game_event.emit(EVENT_WAYPOINT, {"set": false})


static func _add(contact: StringName, from: String, text: String, tag: String, is_read: bool) -> void:
	var threads := _get_threads()
	var thread: Array = threads[String(contact)] if threads.get(String(contact)) is Array else []
	thread.append({"from": from, "text": text, "tag": tag, "day": DayNight.get_day(),
			"hour": snappedf(DayNight.get_hour(), 0.01), "read": is_read})
	while thread.size() > MAX_MESSAGES:
		thread.pop_front()
	threads[String(contact)] = thread


## Day and hour of the newest message as one number.
static func _get_age(contact: StringName) -> float:
	var thread := get_thread(contact)
	if thread.is_empty():
		return 0.0
	var last := thread[-1]
	var day: Variant = last.get("day")
	var hour: Variant = last.get("hour")
	return (float(day) if _is_number(day) else 0.0) * 24.0 + (float(hour) if _is_number(hour) else 0.0)


## A save can be damaged or edited.
static func _get_state() -> Dictionary:
	if not GameState.extra.get(KEY) is Dictionary:
		GameState.extra[KEY] = {}
	return GameState.extra[KEY]


static func _get_threads() -> Dictionary:
	var state := _get_state()
	if not state.get("threads") is Dictionary:
		state["threads"] = {}
	return state["threads"]


static func _is_number(value: Variant) -> bool:
	return value is float or value is int
