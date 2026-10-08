class_name InputConfig
extends RefCounted
## Acciones de entrada del juego. Se registran por código para que teclado,
## mando y controles táctiles compartan exactamente las mismas acciones.

const ACCELERATE := &"accelerate"
const BRAKE := &"brake"
const LEAN_BACK := &"lean_back"
const LEAN_FORWARD := &"lean_forward"
const RESTART := &"restart"
const PAUSE := &"pause"

const DRIVE_ACTIONS: Array[StringName] = [ACCELERATE, BRAKE, LEAN_BACK, LEAN_FORWARD]


static func register_defaults() -> void:
	_bind(ACCELERATE, [KEY_W, KEY_UP], [JOY_BUTTON_A], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_bind(BRAKE, [KEY_S, KEY_DOWN], [JOY_BUTTON_X], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_bind(LEAN_BACK, [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind(LEAN_FORWARD, [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind(RESTART, [KEY_R], [JOY_BUTTON_Y], [])
	_bind(PAUSE, [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])


static func _bind(action: StringName, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for k: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)
	for b: int in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b as JoyButton
		InputMap.action_add_event(action, jb)
	for a: Array in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[0] as JoyAxis
		jm.axis_value = a[1]
		InputMap.action_add_event(action, jm)
