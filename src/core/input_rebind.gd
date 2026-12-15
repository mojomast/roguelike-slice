class_name InputRebind
extends RefCounted
## Rebindable controls with conflict detection and a plain-type save shape.
## `overrides` maps an action name to an Array of InputEvents replacing that
## action's default bindings. Modal and typing-mode actions are protected from
## being unbound. This module never edits InputMap on its own; the options UI
## wires it later.

const PROTECTED: Array[String] = [
	"pause",
	"confirm",
	"restart",
	"pick_1",
	"pick_2",
	"pick_3",
	"weapon_swap",
]

const TYPE_KEY := "type"
const TYPE_PAD_BUTTON := "pad_button"
const TYPE_PAD_AXIS := "pad_axis"
const SAVE_TYPE := "type"
const SAVE_CODE := "code"
const SAVE_BUTTON := "button"
const SAVE_AXIS := "axis"
const SAVE_AXIS_VALUE := "axis_value"


static func is_protected(action: String) -> bool:
	return PROTECTED.has(action)


## Sets `action` to `event`. Pass null (or a key with no code) to unbind, which
## protected actions refuse. Conflicts leave the incoming overrides untouched.
## Returns {ok, conflicts: Array[String], overrides}.
static func rebind(overrides: Dictionary, action: String, event: InputEvent) -> Dictionary:
	var conflicts: Array[String] = []
	var current := _normalize(overrides)
	if not _is_known_action(action):
		return {"ok": false, "conflicts": conflicts, "overrides": current}
	if _is_unbind(event):
		if is_protected(action):
			return {"ok": false, "conflicts": conflicts, "overrides": current}
		var cleared := _normalize(overrides)
		cleared.erase(action)
		return {"ok": true, "conflicts": conflicts, "overrides": cleared}
	if not _is_supported(event):
		return {"ok": false, "conflicts": conflicts, "overrides": current}
	for other: String in _known_actions():
		if other == action:
			continue
		for existing: InputEvent in _effective_events(current, other):
			if _same_binding(existing, event):
				if not conflicts.has(other):
					conflicts.append(other)
				break
	if not conflicts.is_empty():
		return {"ok": false, "conflicts": conflicts, "overrides": current}
	var next := _normalize(overrides)
	next[action] = [event]
	return {"ok": true, "conflicts": conflicts, "overrides": next}


## Converts overrides into a plain Dictionary/Array/primitive shape suitable
## for ConfigFile or JSON.
static func to_save(overrides: Dictionary) -> Dictionary:
	var out := {}
	for action: Variant in overrides:
		var name := String(action)
		if not _is_known_action(name):
			continue
		var events: Array[InputEvent] = _as_events(overrides[action])
		var saved: Array = []
		for event: InputEvent in events:
			var entry := _event_to_save(event)
			if not entry.is_empty():
				saved.append(entry)
		if not saved.is_empty():
			out[name] = saved
	return out


## Rebuilds overrides from the save shape, ignoring unknown actions and events.
static func from_save(data: Dictionary) -> Dictionary:
	var out := {}
	for action: Variant in data:
		var name := String(action)
		if not _is_known_action(name):
			continue
		var raw: Variant = data[action]
		var entries: Array = raw if raw is Array else [raw]
		var events: Array[InputEvent] = []
		for entry: Variant in entries:
			var event := _event_from_save(entry)
			if event != null:
				events.append(event)
		if not events.is_empty():
			out[name] = events
	return out


static func _known_actions() -> Array[String]:
	var actions: Array[String] = []
	for table: Dictionary in [InputSetup.KEY_BINDINGS, InputSetup.PAD_BUTTONS, InputSetup.PAD_AXES]:
		for action: Variant in table:
			var name := String(action)
			if not actions.has(name):
				actions.append(name)
	for action: String in PROTECTED:
		if not actions.has(action):
			actions.append(action)
	return actions


static func _is_known_action(action: String) -> bool:
	return InputSetup.KEY_BINDINGS.has(action) or InputSetup.PAD_BUTTONS.has(action) or InputSetup.PAD_AXES.has(action) or PROTECTED.has(action)


static func _default_events(action: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	for key: Variant in InputSetup.KEY_BINDINGS.get(action, []):
		var ev := InputEventKey.new()
		ev.physical_keycode = int(key) as Key
		out.append(ev)
	for button: Variant in InputSetup.PAD_BUTTONS.get(action, []):
		var ev := InputEventJoypadButton.new()
		ev.button_index = int(button) as JoyButton
		out.append(ev)
	if InputSetup.PAD_AXES.has(action):
		var pair: Array = InputSetup.PAD_AXES[action]
		var ev := InputEventJoypadMotion.new()
		ev.axis = int(pair[0]) as JoyAxis
		ev.axis_value = float(pair[1])
		out.append(ev)
	return out


static func _effective_events(overrides: Dictionary, action: String) -> Array[InputEvent]:
	if overrides.has(action):
		return _as_events(overrides[action])
	return _default_events(action)


static func _normalize(overrides: Dictionary) -> Dictionary:
	var out := {}
	for action: Variant in overrides:
		var name := String(action)
		if not _is_known_action(name):
			continue
		var events := _as_events(overrides[action])
		if events.is_empty():
			continue
		out[name] = events
	return out


static func _as_events(value: Variant) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if value is Array:
		for item: Variant in value:
			if item is InputEvent and _is_supported(item as InputEvent):
				out.append(item as InputEvent)
	elif value is InputEvent and _is_supported(value as InputEvent):
		out.append(value as InputEvent)
	return out


static func _is_unbind(event: InputEvent) -> bool:
	if event == null:
		return true
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.physical_keycode == KEY_NONE and key.keycode == KEY_NONE
	return false


static func _is_supported(event: InputEvent) -> bool:
	return event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion


static func _same_binding(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := a as InputEventKey
		var kb := b as InputEventKey
		var ca := ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var cb := kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return ca != KEY_NONE and ca == cb
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var ma := a as InputEventJoypadMotion
		var mb := b as InputEventJoypadMotion
		if ma.axis != mb.axis:
			return false
		return (ma.axis_value >= 0.0) == (mb.axis_value >= 0.0)
	return false


static func _event_to_save(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := int(key.physical_keycode) if key.physical_keycode != KEY_NONE else int(key.keycode)
		if code == 0:
			return {}
		return {SAVE_TYPE: TYPE_KEY, SAVE_CODE: code}
	if event is InputEventJoypadButton:
		return {SAVE_TYPE: TYPE_PAD_BUTTON, SAVE_BUTTON: int((event as InputEventJoypadButton).button_index)}
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return {
			SAVE_TYPE: TYPE_PAD_AXIS,
			SAVE_AXIS: int(motion.axis),
			SAVE_AXIS_VALUE: float(motion.axis_value),
		}
	return {}


static func _event_from_save(entry: Variant) -> InputEvent:
	if not entry is Dictionary:
		return null
	var data: Dictionary = entry
	var kind := String(data.get(SAVE_TYPE, ""))
	match kind:
		TYPE_KEY:
			var code := int(data.get(SAVE_CODE, 0))
			if code == 0:
				return null
			var ev := InputEventKey.new()
			ev.physical_keycode = code as Key
			return ev
		TYPE_PAD_BUTTON:
			var button := int(data.get(SAVE_BUTTON, -1))
			if button < 0:
				return null
			var ev := InputEventJoypadButton.new()
			ev.button_index = button as JoyButton
			return ev
		TYPE_PAD_AXIS:
			var axis := int(data.get(SAVE_AXIS, -1))
			if axis < 0:
				return null
			var ev := InputEventJoypadMotion.new()
			ev.axis = axis as JoyAxis
			ev.axis_value = float(data.get(SAVE_AXIS_VALUE, 1.0))
			return ev
	return null
