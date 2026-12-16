class_name InputSetup
extends RefCounted
## Registers input actions in code so they diff cleanly and every worker sees
## the same bindings. Safe to call more than once.

const KEY_BINDINGS := {
	"move_up": [KEY_UP, KEY_W],
	"move_down": [KEY_DOWN, KEY_S],
	"move_left": [KEY_LEFT, KEY_A],
	"move_right": [KEY_RIGHT, KEY_D],
	"fire": [KEY_Z, KEY_J, KEY_SPACE],
	"power": [KEY_X, KEY_K, KEY_SHIFT],
	"dash": [KEY_C],
	"bomb": [KEY_V],
	"parry": [KEY_Q],
	"lock_on": [KEY_E],
	"charge": [KEY_F],
	"focus": [KEY_ALT],
	"overdrive": [KEY_H],
	"weapon_swap": [KEY_TAB],
	"confirm": [KEY_ENTER, KEY_KP_ENTER],
	"restart": [KEY_R],
	"pause": [KEY_ESCAPE, KEY_P],
	"pick_1": [KEY_1, KEY_KP_1],
	"pick_2": [KEY_2, KEY_KP_2],
	"pick_3": [KEY_3, KEY_KP_3],
	"toggle_fullscreen": [KEY_F11],
	"toggle_film_mode": [KEY_F2],
	"skin_next": [KEY_F3],
	"skin_prev": [KEY_F4],
	"toggle_crt": [KEY_F6],
}

const PAD_BUTTONS := {
	"move_up": [JOY_BUTTON_DPAD_UP],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"fire": [JOY_BUTTON_A],
	"power": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
	"dash": [JOY_BUTTON_LEFT_SHOULDER],
	"bomb": [JOY_BUTTON_X],
	"parry": [JOY_BUTTON_RIGHT_STICK],
	"weapon_swap": [JOY_BUTTON_LEFT_STICK],
	"confirm": [JOY_BUTTON_START],
	"restart": [JOY_BUTTON_Y],
	"pause": [JOY_BUTTON_BACK],
}

const PAD_AXES := {
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"charge": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"lock_on": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"focus": [JOY_AXIS_RIGHT_Y, 1.0],
	"overdrive": [JOY_AXIS_RIGHT_Y, -1.0],
}


static func key_event(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	if key == KEY_ALT:
		ev.location = KEY_LOCATION_LEFT
	return ev


static func ensure_actions() -> void:
	for action: String in KEY_BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.4)
		for key: Key in KEY_BINDINGS[action]:
			InputMap.action_add_event(action, key_event(key))
		for button: JoyButton in PAD_BUTTONS.get(action, []):
			var jev := InputEventJoypadButton.new()
			jev.button_index = button
			InputMap.action_add_event(action, jev)
		if PAD_AXES.has(action):
			var mev := InputEventJoypadMotion.new()
			mev.axis = PAD_AXES[action][0]
			mev.axis_value = PAD_AXES[action][1]
			InputMap.action_add_event(action, mev)
