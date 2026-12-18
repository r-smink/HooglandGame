class_name FriendCalls
extends Node
## Lets a friend answer when a mission waits for a call (step type "call"). Outside such a step it takes no call,
## so the usual chat of the phone plays. A part of GameParts.

## The script that asks its handlers who takes a call. Without it this part listens to the game event of a call.
const PHONE_CALLS: String = "res://phone/phone_calls.gd"
const HANDLERS: StringName = &"handlers"

var _missions: Missions = null
var _handler: Callable = Callable()


## Called once, before the part enters the tree.
func setup(parts: GameParts) -> void:
	_missions = parts.missions


func _ready() -> void:
	var handlers: Variant = _get_handlers()
	if handlers is Array:
		_handler = take_call
		(handlers as Array).append(_handler)
	else:
		EventBus.game_event.connect(_on_game_event)


func _exit_tree() -> void:
	var handlers: Variant = _get_handlers()
	if handlers is Array and _handler.is_valid():
		(handlers as Array).erase(_handler)
	_handler = Callable()


## True when the running mission waited for this call: the friend talks and the step is done.
func take_call(person: StringName) -> bool:
	return _missions != null and is_instance_valid(_missions) and _missions.answer_call(person)


## The list of PhoneCalls, or null when that script is not in the game.
func _get_handlers() -> Variant:
	if not ResourceLoader.exists(PHONE_CALLS):
		return null
	var script := load(PHONE_CALLS) as GDScript
	return script.get(HANDLERS) if script != null else null


func _on_game_event(event: StringName, data: Dictionary) -> void:
	if event == PhoneState.EVENT_CALLED:
		take_call(StringName(str(data.get("person", ""))))
