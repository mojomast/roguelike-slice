class_name InputProfiles
extends RefCounted
## Named control profiles built on top of InputSetup's binding tables.
## `classic` matches the shipped bindings exactly; `reflect` moves gamepad
## parry onto the right shoulder while keeping R3 as a secondary, frees the
## shoulder from power and adds a second keyboard parry key. Applying a profile
## rebuilds only the actions whose events differ from what InputMap holds now.

const CLASSIC_ID := &"classic"
const REFLECT_ID := &"reflect"

## Comfortable keyboard parry key, currently unbound in the classic profile.
const SECOND_PARRY_KEY := KEY_G
const REFLECT_PARRY_PAD := JOY_BUTTON_RIGHT_SHOULDER
const FREED_POWER_PAD := JOY_BUTTON_RIGHT_SHOULDER

const _AXIS_DEADZONE := 0.4


## Returns profile id -> {keys, pad_buttons, pad_axes}. Every table is a fresh
## deep copy, so callers may inspect or edit it without touching InputSetup.
static func profiles() -> Dictionary:
	var classic_keys := _clone_table(InputSetup.KEY_BINDINGS)
	var classic_buttons := _clone_table(InputSetup.PAD_BUTTONS)
	var classic_axes := _clone_axes()
	var classic := {
		"keys": classic_keys,
		"pad_buttons": classic_buttons,
		"pad_axes": classic_axes,
	}

	var reflect_keys := _clone_table(InputSetup.KEY_BINDINGS)
	var reflect_buttons := _clone_table(InputSetup.PAD_BUTTONS)
	var reflect_axes := _clone_axes()
	var parry_keys: Array = reflect_keys.get("parry", [])
	if not parry_keys.has(SECOND_PARRY_KEY):
		parry_keys.append(SECOND_PARRY_KEY)
	reflect_keys["parry"] = parry_keys
	var parry_buttons: Array = []
	if not reflect_buttons.get("parry", []).has(REFLECT_PARRY_PAD):
		parry_buttons.append(REFLECT_PARRY_PAD)
	for button: Variant in reflect_buttons.get("parry", []):
		if not parry_buttons.has(button):
			parry_buttons.append(button)
	reflect_buttons["parry"] = parry_buttons
	var power_buttons: Array = []
	for button: Variant in reflect_buttons.get("power", []):
		if int(button) != FREED_POWER_PAD:
			power_buttons.append(button)
	reflect_buttons["power"] = power_buttons
	var reflect := {
		"keys": reflect_keys,
		"pad_buttons": reflect_buttons,
		"pad_axes": reflect_axes,
	}

	return {
		String(CLASSIC_ID): classic,
		String(REFLECT_ID): reflect,
	}


## Rebuilds InputMap events for actions whose desired events differ from the
## current map. Returns false for an unknown profile id.
static func apply(profile_id: StringName) -> bool:
	var all := profiles()
	var id := String(profile_id)
	if not all.has(id):
		return false
	var profile: Dictionary = all[id]
	InputSetup.ensure_actions()
	for action: String in _profile_actions(profile):
		var desired := _events_for(profile, action)
		if _same_events(action, desired):
			continue
		InputMap.action_erase_events(action)
		for event: InputEvent in desired:
			InputMap.action_add_event(action, event)
	return true


static func _profile_actions(profile: Dictionary) -> Array[String]:
	var actions: Array[String] = []
	for table_key: String in ["keys", "pad_buttons", "pad_axes"]:
		var table: Dictionary = profile.get(table_key, {})
		for action: Variant in table:
			var name := String(action)
			if not actions.has(name):
				actions.append(name)
	return actions


static func _events_for(profile: Dictionary, action: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	var keys: Dictionary = profile.get("keys", {})
	for key: Variant in keys.get(action, []):
		var ev := InputEventKey.new()
		ev.physical_keycode = int(key) as Key
		out.append(ev)
	var buttons: Dictionary = profile.get("pad_buttons", {})
	for button: Variant in buttons.get(action, []):
		var ev := InputEventJoypadButton.new()
		ev.button_index = int(button) as JoyButton
		out.append(ev)
	var axes: Dictionary = profile.get("pad_axes", {})
	if axes.has(action):
		var pair: Array = axes[action]
		var ev := InputEventJoypadMotion.new()
		ev.axis = int(pair[0]) as JoyAxis
		ev.axis_value = float(pair[1])
		out.append(ev)
	return out


static func _same_events(action: String, desired: Array[InputEvent]) -> bool:
	if not InputMap.has_action(action):
		return false
	var current := InputMap.action_get_events(action)
	if current.size() != desired.size():
		return false
	var unmatched: Array[InputEvent] = []
	for event: InputEvent in current:
		unmatched.append(event)
	for want: InputEvent in desired:
		var found := -1
		for i in unmatched.size():
			if _event_matches(unmatched[i], want):
				found = i
				break
		if found < 0:
			return false
		unmatched.remove_at(found)
	return unmatched.is_empty()


static func _event_matches(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var ka := a as InputEventKey
		var kb := b as InputEventKey
		var ca := ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var cb := kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return ca == cb
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var ma := a as InputEventJoypadMotion
		var mb := b as InputEventJoypadMotion
		if ma.axis != mb.axis:
			return false
		return (ma.axis_value >= 0.0) == (mb.axis_value >= 0.0)
	return false


static func _clone_table(source: Dictionary) -> Dictionary:
	var out := {}
	for action: Variant in source:
		var copies: Array = []
		for value: Variant in source[action]:
			copies.append(value)
		out[String(action)] = copies
	return out


static func _clone_axes() -> Dictionary:
	var out := {}
	for action: Variant in InputSetup.PAD_AXES:
		var pair: Array = InputSetup.PAD_AXES[action]
		out[String(action)] = [pair[0], pair[1]]
	return out
