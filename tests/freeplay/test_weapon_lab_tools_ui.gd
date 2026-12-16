extends GutTest

var previous_provider: Callable


func before_each() -> void:
	previous_provider = WeaponLabConfig._archetype_provider
	WeaponLabConfig.set_archetype_provider(WeaponSystem.supported_archetypes)


func after_each() -> void:
	WeaponLabConfig.set_archetype_provider(previous_provider)


func _panel() -> WeaponLabPanel:
	var panel: WeaponLabPanel = add_child_autofree(WeaponLabPanel.new())
	panel.open(WeaponLabConfig.new(), 0, WeaponLabTargets.SCENARIO_DURABLE, true)
	return panel


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	return event


func test_component_locks_survive_slot_changes_and_reopening_and_rolls_stay_pending() -> void:
	var panel := _panel()
	await get_tree().process_frame
	watch_signals(panel)
	panel.editor.lock_button_for_field(&"primary").grab_focus()
	panel._input(_key(KEY_ENTER))
	assert_true(bool(panel.editor.locks.get(&"primary", false)))
	panel.randomize_draft()
	assert_eq(panel.current_draft().primary, &"rail")
	assert_true(panel.current_draft().validate().is_empty())
	assert_signal_not_emitted(panel, "apply_requested")
	panel.select_edit_slot(1)
	assert_false(bool(panel.editor.locks.get(&"primary", false)))
	assert_eq(panel.current_draft().primary, &"arc", "rolling A did not touch B")
	panel.select_edit_slot(0)
	assert_eq(panel.editor.lock_button_for_field(&"primary").text, "LOCKED")
	panel.close()
	panel.open(WeaponLabConfig.new(), 0, WeaponLabTargets.SCENARIO_DURABLE, true)
	assert_true(bool(panel.editor.locks.get(&"primary", false)))
	panel.open_field(&"primary")
	panel.editor.activate_option(&"arc")
	assert_eq(panel.current_draft().primary, &"arc", "locks constrain rolls, not manual edits")
	panel.apply()
	assert_signal_emit_count(panel, "apply_requested", 1)


func test_all_locked_randomization_is_a_clear_noop_and_dropdown_guards_roll() -> void:
	var panel := _panel()
	await get_tree().process_frame
	for field in panel.editor._fields:
		panel.editor.toggle_lock(field)
	var before := panel.current_draft().to_dict()
	panel.button("randomize").pressed.emit()
	assert_eq(panel.current_draft().to_dict(), before)
	assert_string_contains(panel.status_text(), "No change")
	panel.editor.toggle_lock(&"primary")
	panel.open_field(&"primary")
	panel.button("randomize").pressed.emit()
	assert_false(panel.dropdown_open())
	assert_eq(panel.current_draft().to_dict(), before, "first click dismisses the dropdown")


func test_range_controls_support_keyboard_pad_selection_and_emit_only_intents() -> void:
	var panel := _panel()
	await get_tree().process_frame
	watch_signals(panel)
	var controls := panel.range_controls
	assert_true(controls.select_enemy(&"dart"))
	controls.button("count").grab_focus()
	panel._input(_key(KEY_ENTER))
	assert_eq(controls.COUNTS[controls.count_index], 3)
	controls.button("mode").grab_focus()
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_A
	panel._input(pad)
	assert_false(controls.stationary)
	controls.button("spawn").grab_focus()
	panel._input(pad)
	assert_signal_emitted_with_parameters(panel, "spawn_requested", [&"dart", 3, false])
	controls.button("damage").pressed.emit()
	assert_signal_emitted_with_parameters(panel, "damage_numbers_changed", [false])
	controls.button("clear").pressed.emit()
	assert_signal_emit_count(panel, "clear_enemies_requested", 1)
	assert_signal_not_emitted(panel, "apply_requested")
	assert_signal_not_emitted(panel, "swap_requested")
	assert_true(panel.is_open())
	for control in controls.focus_buttons():
		assert_true(panel._focusables.has(control), "new controls are reachable by keyboard/pad")


func test_editor_and_range_controls_fit_the_baseline_viewport() -> void:
	var panel := _panel()
	await get_tree().process_frame
	await get_tree().process_frame
	var bounds := Rect2(Vector2.ZERO, WeaponLabPanel.VIEW)
	for button in panel._focusables:
		assert_true(bounds.encloses(button.get_global_rect()), button.text)
	var detail := panel._detail_panel.get_global_rect()
	for button in panel.range_controls.focus_buttons():
		assert_true(detail.encloses(button.get_global_rect()), "range control inside detail panel: " + button.text)
