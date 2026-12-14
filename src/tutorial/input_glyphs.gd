class_name InputGlyphs
extends RefCounted
## Labels for the bindings registered in InputSetup. Keyboard and pad names
## are display text for those bindings, so a rebound action changes the glyph.
## `device` is "key" or "pad", updated from the last real input event.

const DEVICE_KEY := "key"
const DEVICE_PAD := "pad"

## Last device that sent a real press. Defaults to the keyboard.
static var device := DEVICE_KEY

const _KEY_NAMES := {
	KEY_SPACE: "SPACE",
	KEY_SHIFT: "SHIFT",
	KEY_ESCAPE: "ESC",
	KEY_ENTER: "ENTER",
	KEY_KP_ENTER: "ENTER",
	KEY_TAB: "TAB",
	KEY_UP: "UP",
	KEY_DOWN: "DOWN",
	KEY_LEFT: "LEFT",
	KEY_RIGHT: "RIGHT",
	KEY_BACKSPACE: "BACKSPACE",
}

const _PAD_NAMES := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_START: "START",
	JOY_BUTTON_BACK: "BACK",
	JOY_BUTTON_DPAD_UP: "D-PAD UP",
	JOY_BUTTON_DPAD_DOWN: "D-PAD DOWN",
	JOY_BUTTON_DPAD_LEFT: "D-PAD LEFT",
	JOY_BUTTON_DPAD_RIGHT: "D-PAD RIGHT",
}

const _AXIS_NAMES := {
	JOY_AXIS_TRIGGER_LEFT: "LT",
	JOY_AXIS_TRIGGER_RIGHT: "RT",
	JOY_AXIS_LEFT_X: "LEFT STICK",
	JOY_AXIS_LEFT_Y: "LEFT STICK",
	JOY_AXIS_RIGHT_X: "RIGHT STICK",
	JOY_AXIS_RIGHT_Y: "RIGHT STICK",
}


static func note_event(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		device = DEVICE_KEY
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		device = DEVICE_PAD
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if absf(motion.axis_value) >= 0.6:
			device = DEVICE_PAD


## Replaces `{action}` tokens with the active device's glyph, other device in
## parentheses. Unknown tokens are left alone.
static func format(text: String) -> String:
	var out := text
	for action in ["move", "fire", "power", "dash", "bomb", "parry", "charge", "lock_on", "pause", "confirm", "weapon_swap"]:
		var token := "{%s}" % action
		if out.contains(token):
			out = out.replace(token, line(action))
	return out


## The active device's labels only, for keycaps and short footers.
static func short(action: String) -> String:
	return _join(pad_labels(action) if device == DEVICE_PAD else key_labels(action))


## Active glyph first, the other device after it.
## One key cap for the active device: the first binding, for a control chip.
static func chip(action: String) -> String:
	var labels := pad_labels(action) if device == DEVICE_PAD else key_labels(action)
	return labels[0] if not labels.is_empty() else action.to_upper()


static func line(action: String) -> String:
	var key := _join(key_labels(action))
	var pad := _join(pad_labels(action))
	if device == DEVICE_PAD:
		return "%s  (key %s)" % [pad, key]
	return "%s  (pad %s)" % [key, pad]


## Every keyboard label bound to `action`, in InputSetup order, without dupes.
static func key_labels(action: String) -> PackedStringArray:
	if action == "move":
		return _move_keys()
	var out := PackedStringArray()
	var keys: Array = InputSetup.KEY_BINDINGS.get(action, [])
	for key: Variant in keys:
		var label := _key_name(int(key) as Key)
		if label != "" and not out.has(label):
			out.append(label)
	if out.is_empty():
		out.append(action.to_upper())
	return out


## Every pad label bound to `action` (buttons, then axes).
static func pad_labels(action: String) -> PackedStringArray:
	if action == "move":
		return _move_pad()
	var out := PackedStringArray()
	var buttons: Array = InputSetup.PAD_BUTTONS.get(action, [])
	for button: Variant in buttons:
		var label := String(_PAD_NAMES.get(int(button), ""))
		if label != "" and not out.has(label):
			out.append(label)
	if InputSetup.PAD_AXES.has(action):
		var axis: int = int(InputSetup.PAD_AXES[action][0])
		var label := String(_AXIS_NAMES.get(axis, ""))
		if label != "" and not out.has(label):
			out.append(label)
	if out.is_empty():
		out.append(action.to_upper())
	return out


static func _move_keys() -> PackedStringArray:
	var out := PackedStringArray()
	if _has_key("move_up", KEY_W) and _has_key("move_left", KEY_A) and _has_key("move_down", KEY_S) and _has_key("move_right", KEY_D):
		out.append("WASD")
	if _has_key("move_up", KEY_UP) and _has_key("move_down", KEY_DOWN) and _has_key("move_left", KEY_LEFT) and _has_key("move_right", KEY_RIGHT):
		out.append("ARROWS")
	if out.is_empty():
		out.append("MOVE")
	return out


static func _move_pad() -> PackedStringArray:
	var out := PackedStringArray()
	if InputSetup.PAD_AXES.has("move_left") or InputSetup.PAD_AXES.has("move_up"):
		out.append("LEFT STICK")
	if _has_button("move_up", JOY_BUTTON_DPAD_UP):
		out.append("D-PAD")
	if out.is_empty():
		out.append("MOVE")
	return out


static func _has_key(action: String, key: Key) -> bool:
	var keys: Array = InputSetup.KEY_BINDINGS.get(action, [])
	return keys.has(key)


static func _has_button(action: String, button: JoyButton) -> bool:
	var buttons: Array = InputSetup.PAD_BUTTONS.get(action, [])
	return buttons.has(button)


static func _key_name(key: Key) -> String:
	if _KEY_NAMES.has(key):
		return String(_KEY_NAMES[key])
	var named := OS.get_keycode_string(key)
	if named == "":
		return ""
	return named.to_upper()


static func _join(labels: PackedStringArray) -> String:
	var parts: PackedStringArray = labels
	return " / ".join(parts)
