extends Node
## Registers all input actions. Keys use physical positions, so WASD works on every layout.

const STICK_DEADZONE: float = 0.2


func _enter_tree() -> void:
	register_defaults()


func register_defaults() -> void:
	_bind("move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_bind("move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_bind("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_bind("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_bind("look_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_bind("look_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_bind("look_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_bind("look_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_bind("sprint", [_key(KEY_SHIFT), _button(JOY_BUTTON_A)])
	_bind("jump", [_key(KEY_SPACE), _button(JOY_BUTTON_X)])
	_bind("interact", [_key(KEY_E), _button(JOY_BUTTON_Y)])
	_bind("camera_zoom", [_key(KEY_V), _button(JOY_BUTTON_BACK)])
	_bind("vehicle_accelerate", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_bind("vehicle_brake", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_bind("vehicle_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_bind("vehicle_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_bind("vehicle_handbrake", [_key(KEY_SPACE), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind("vehicle_reset", [_key(KEY_R), _button(JOY_BUTTON_DPAD_UP)])
	_bind("mission_log", [_key(KEY_TAB), _button(JOY_BUTTON_DPAD_LEFT)])
	_bind("cancel_mission", [_key(KEY_BACKSPACE)])
	_bind("refuel", [_key(KEY_T), _button(JOY_BUTTON_DPAD_RIGHT)])
	# The controller eats through the action menu: its button opens that menu instead.
	_bind("eat", [_key(KEY_G)])
	_bind("action_menu", [_key(KEY_F), _button(JOY_BUTTON_DPAD_DOWN)])
	_bind("attack", [_mouse(MOUSE_BUTTON_LEFT), _button(JOY_BUTTON_B)])
	_bind("aim", [_mouse(MOUSE_BUTTON_RIGHT), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_bind("switch_weapon", [_key(KEY_Q), _button(JOY_BUTTON_LEFT_STICK)])
	_bind("toggle_help", [_key(KEY_H)])
	_bind("toggle_debug_overlay", [_key(KEY_F3)])
	_bind("toggle_teleport_menu", [_key(KEY_F1)])
	_bind("release_mouse", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_bind("skills", [_key(KEY_L), _button(JOY_BUTTON_RIGHT_STICK)])
	_bind("bike_bell", [_key(KEY_B), _button(JOY_BUTTON_X)])
	_bind("scope", [_key(KEY_Z), _button(JOY_BUTTON_DPAD_UP)])
	# No standard controller button is left: the share button and the touchpad take the phone out.
	_bind("phone", [_key(KEY_P), _button(JOY_BUTTON_MISC1), _button(JOY_BUTTON_TOUCHPAD)])
	_bind("smoke", [_key(KEY_K)])


func _bind(action: StringName, events: Array[InputEvent]) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, STICK_DEADZONE)
	for event in events:
		InputMap.action_add_event(action, event)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	return event


func _mouse(index: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.device = -1
	event.button_index = index
	return event


func _button(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = index
	return event


func _axis(axis: JoyAxis, direction: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis
	event.axis_value = direction
	return event
