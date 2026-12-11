class_name InputSetup
extends RefCounted
## Registers input actions in code so they diff cleanly and every worker sees
## the same bindings. Safe to call more than once.

const KEY_BINDINGS := {
	"move_up": [KEY_UP, KEY_W],
	"move_down": [KEY_DOWN, KEY_S],
	"move_left": [KEY_LEFT, KEY_A],
	"move_right": [KEY_RIGHT, KEY_D],
	"confirm": [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER],
	"restart": [KEY_R],
	"pause": [KEY_ESCAPE, KEY_P],
	"pick_1": [KEY_1, KEY_KP_1],
	"pick_2": [KEY_2, KEY_KP_2],
	"pick_3": [KEY_3, KEY_KP_3],
	"toggle_fullscreen": [KEY_F11],
	"toggle_film_mode": [KEY_F2],
}

const PAD_BINDINGS := {
	"move_up": [JOY_BUTTON_DPAD_UP],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"confirm": [JOY_BUTTON_A],
	"restart": [JOY_BUTTON_Y],
	"pause": [JOY_BUTTON_START],
}

const MOVE_ACTIONS := {
	"move_up": Vector2i.UP,
	"move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT,
	"move_right": Vector2i.RIGHT,
}


static func ensure_actions() -> void:
	for action: String in KEY_BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEY_BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for button: JoyButton in PAD_BINDINGS.get(action, []):
			var jev := InputEventJoypadButton.new()
			jev.button_index = button
			InputMap.action_add_event(action, jev)
