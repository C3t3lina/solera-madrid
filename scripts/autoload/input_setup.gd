extends Node
## Acciones de teclado y mando. Un solo sitio para no duplicar el mapa de entrada.

func _ready() -> void:
	_action("move_forward", [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("run", [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_action("interact", [_key(KEY_E), _button(JOY_BUTTON_X)])
	_action("melee", [_key(KEY_F), _button(JOY_BUTTON_B)])
	_action("shoot", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("reload", [_key(KEY_R), _button(JOY_BUTTON_Y)])
	_action("weapon_fists", [_key(KEY_1)])
	_action("weapon_pistol", [_key(KEY_2)])
	_action("weapon_toggle", [_button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_action("hilo", [_key(KEY_H), _button(JOY_BUTTON_BACK)])
	_action("director", [_key(KEY_T), _button(JOY_BUTTON_DPAD_UP)])
	_action("call_taxi", [_key(KEY_G), _button(JOY_BUTTON_DPAD_DOWN)])
	_action("neighbors", [_key(KEY_V), _button(JOY_BUTTON_DPAD_LEFT)])
	_action("society", [_key(KEY_B)])
	_action("music_toggle", [_key(KEY_M)])
	_action("music_next", [_key(KEY_PERIOD)])
	_action("music_back", [_key(KEY_COMMA)])
	_action("call_guard", [_key(KEY_N), _button(JOY_BUTTON_DPAD_RIGHT)])
	_action("steal", [_key(KEY_X), _button(JOY_BUTTON_RIGHT_STICK)])
	_action("hide_help", [_key(KEY_C)])
	_action("debug_fps", [_key(KEY_F3)])
	_action("zoom_in", [_mouse(MOUSE_BUTTON_WHEEL_UP)])
	_action("zoom_out", [_mouse(MOUSE_BUTTON_WHEEL_DOWN)])


func _action(action_name: String, events: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.22)
	else:
		InputMap.action_set_deadzone(action_name, 0.22)
		InputMap.action_erase_events(action_name)
	for event in events:
		InputMap.action_add_event(action_name, event)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


func _button(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	return event


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func _mouse(index: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = index
	return event
