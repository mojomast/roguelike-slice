extends GutTest
## Input profiles stay derived from InputSetup and the reflect profile removes
## the D4 parry-on-R3 friction without creating duplicate bindings.


func after_each() -> void:
	InputProfiles.apply(InputProfiles.CLASSIC_ID)


func test_classic_profile_matches_current_bindings() -> void:
	var all := InputProfiles.profiles()
	assert_true(all.has("classic"))
	assert_true(all.has("reflect"))
	var classic: Dictionary = all["classic"]
	assert_eq(classic["keys"], InputSetup.KEY_BINDINGS)
	assert_eq(classic["pad_buttons"], InputSetup.PAD_BUTTONS)
	assert_eq(classic["pad_axes"], InputSetup.PAD_AXES)
	# Tables are copies, not shared references to the constants.
	var keys: Dictionary = classic["keys"]
	var fire: Array = keys["fire"]
	fire.append(KEY_G)
	assert_false(InputSetup.KEY_BINDINGS["fire"].has(KEY_G))


func test_reflect_profile_moves_parry_to_a_shoulder_without_conflicts() -> void:
	var reflect: Dictionary = InputProfiles.profiles()["reflect"]
	var keys: Dictionary = reflect["keys"]
	var buttons: Dictionary = reflect["pad_buttons"]
	var axes: Dictionary = reflect["pad_axes"]

	var parry_buttons: Array = buttons["parry"]
	assert_true(parry_buttons.has(JOY_BUTTON_RIGHT_SHOULDER), "shoulder parry")
	assert_true(parry_buttons.has(JOY_BUTTON_RIGHT_STICK), "R3 stays as secondary")
	var power_buttons: Array = buttons["power"]
	assert_false(power_buttons.has(JOY_BUTTON_RIGHT_SHOULDER), "power frees the shoulder")
	assert_true(power_buttons.has(JOY_BUTTON_B), "power keeps B")

	var parry_keys: Array = keys["parry"]
	assert_true(parry_keys.has(KEY_Q), "Q stays bound")
	assert_eq(parry_keys.size(), 2, "one extra comfortable key")
	var extra: int = int(parry_keys[1])
	assert_ne(extra, int(KEY_Q))
	var classic: Dictionary = InputProfiles.profiles()["classic"]
	var classic_keys: Dictionary = classic["keys"]
	for action: Variant in classic_keys:
		assert_false((classic_keys[action] as Array).has(extra), "second key must be unbound before: %s" % action)

	# No keyboard key, pad button or pad axis is bound to two actions.
	var seen_keys := {}
	var seen_buttons := {}
	var seen_axes := {}
	for action: Variant in keys:
		for key: Variant in keys[action]:
			assert_false(seen_keys.has(int(key)), "%s shares key %d with %s" % [action, int(key), seen_keys.get(int(key), "")])
			seen_keys[int(key)] = action
	for action: Variant in buttons:
		for button: Variant in buttons[action]:
			assert_false(seen_buttons.has(int(button)), "%s shares pad button %d" % [action, int(button)])
			seen_buttons[int(button)] = action
	for action: Variant in axes:
		var pair: Array = axes[action]
		var token := "%d:%s" % [int(pair[0]), str(signf(float(pair[1])))]
		assert_false(seen_axes.has(token), "%s shares pad axis %s" % [action, token])
		seen_axes[token] = action

	InputSetup.ensure_actions()
	assert_true(InputProfiles.apply(InputProfiles.REFLECT_ID))
	assert_true(_has_button("parry", JOY_BUTTON_RIGHT_SHOULDER))
	assert_true(_has_button("parry", JOY_BUTTON_RIGHT_STICK))
	assert_false(_has_button("power", JOY_BUTTON_RIGHT_SHOULDER))
	assert_true(_has_button("power", JOY_BUTTON_B))
	assert_true(InputProfiles.apply(InputProfiles.CLASSIC_ID))
	assert_false(_has_button("parry", JOY_BUTTON_RIGHT_SHOULDER))
	assert_true(_has_button("power", JOY_BUTTON_RIGHT_SHOULDER))


func _has_button(action: String, button: JoyButton) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false
