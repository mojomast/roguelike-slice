extends GutTest
## WI-FREEPLAY panel contract: modest 1280x720 layout, separate edit A/B vs
## swap active controls, keyboard/pad/mouse dropdown editing, pending drafts,
## validation before Apply, and no gameplay input leaking out of the editor.


class ApplyCatcher:
	extends RefCounted
	var count := 0
	var slot := -1
	var build: WeaponLabConfig.BuildConfig

	func on_apply(p_slot: int, p_build: WeaponLabConfig.BuildConfig) -> void:
		count += 1
		slot = p_slot
		build = p_build


func before_each() -> void:
	WeaponLabConfig.clear_archetype_provider()


func after_each() -> void:
	WeaponLabConfig.clear_archetype_provider()
	get_tree().paused = false


func _panel(config: WeaponLabConfig = null) -> WeaponLabPanel:
	var panel: WeaponLabPanel = add_child_autofree(WeaponLabPanel.new())
	panel.open(config if config != null else WeaponLabConfig.new(), 0,
		WeaponLabTargets.SCENARIO_DURABLE, true)
	return panel


func _key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	return event


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func test_panel_layout_fits_1280x720_and_starts_with_rail_and_arc() -> void:
	assert_true(WeaponLabPanel.layout_fits(Vector2(1280, 720)))
	var rects := WeaponLabPanel.section_rects()
	var bounds := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for key: String in rects:
		var rect: Rect2 = rects[key]
		assert_true(bounds.encloses(rect), "%s stays inside 1280x720" % key)
		assert_gt(rect.size.x, 0.0)
		assert_gt(rect.size.y, 0.0)
	assert_gt(WeaponLabPanel.dropdown_size().x, 0.0)
	assert_gt(WeaponLabPanel.dropdown_size().y, 0.0)
	var panel := _panel()
	await get_tree().process_frame
	assert_true(panel.is_open())
	assert_true(panel.is_visible_in_tree())
	assert_eq(panel.current_slot(), 0)
	assert_eq(panel.current_draft().primary, &"rail")
	assert_eq(panel.editor.draft.primary, &"rail")
	assert_eq(panel.editor.slot, 0)
	assert_eq(panel.editor.field_buttons().size(), 6, "no archetype row until a live installer exists")
	assert_string_contains(panel.editor.button_for_field(&"primary").text, "Rail")
	assert_string_contains(panel.button("scenario").text, "DURABLE")
	assert_string_contains(panel.button("safe").text, "ON")
	assert_string_contains(panel.status_text(), "Ready")
	for action in ["edit_a", "edit_b", "apply", "reset", "swap", "scenario", "safe", "close", "exit"]:
		assert_not_null(panel.button(action), "action button exists: %s" % action)
	var config := WeaponLabConfig.new()
	var configured := _panel(config)
	await get_tree().process_frame
	configured.select_edit_slot(1)
	assert_eq(configured.current_draft().primary, &"arc")


func test_edit_a_b_buttons_are_separate_from_swap_active() -> void:
	var panel := _panel()
	await get_tree().process_frame
	watch_signals(panel)
	panel._input(_key(KEY_2))
	assert_eq(panel.current_slot(), 1)
	assert_eq(panel.current_draft().primary, &"arc")
	assert_signal_emitted_with_parameters(panel, "edit_slot_changed", [1])
	assert_signal_not_emitted(panel, "swap_requested")
	panel._input(_key(KEY_1))
	assert_eq(panel.current_slot(), 0)
	panel.button("edit_b").pressed.emit()
	assert_eq(panel.current_slot(), 1)
	assert_signal_emit_count(panel, "swap_requested", 0)
	panel.button("swap").pressed.emit()
	assert_signal_emit_count(panel, "swap_requested", 1)
	assert_eq(panel.current_slot(), 1, "swap active does not change which slot is being edited")
	panel.set_live_state(1, WeaponLabTargets.SCENARIO_REFLECT, false)
	assert_string_contains(panel._active_label.text, "ACTIVE: B")
	assert_string_contains(panel.button("scenario").text, "REFLECT")
	assert_string_contains(panel.button("safe").text, "OFF")
	panel.button("edit_a").pressed.emit()
	assert_eq(panel.current_slot(), 0)
	assert_signal_emit_count(panel, "swap_requested", 1)


func test_keyboard_pad_and_mouse_edit_the_pending_draft_then_apply() -> void:
	var panel := _panel()
	await get_tree().process_frame
	var caught := ApplyCatcher.new()
	panel.apply_requested.connect(Callable(caught, "on_apply"))
	panel.open_field(&"primary")
	assert_true(panel.dropdown_open())
	assert_eq(panel.editor.dropdown_field(), &"primary")
	assert_eq(panel.editor.option_count(), WeaponLabConfig.weapon_catalog().size())
	assert_true(panel.editor.option_button(0) != null)
	panel._input(_action(&"ui_down"))
	panel._input(_action(&"ui_accept"))
	assert_false(panel.dropdown_open(), "single choice closes its dropdown")
	assert_ne(panel.current_draft().primary, &"rail")
	assert_eq(caught.count, 0, "editing alone does not Apply")
	var picked_primary := panel.current_draft().primary
	# Pending drafts survive switching edit slots.
	panel._input(_key(KEY_1))
	panel.open_field(&"weave")
	panel.editor.activate_option(&"homing")
	assert_true(panel.current_draft().weave_layers.has(&"homing"))
	assert_true(panel.dropdown_open(), "multi-select stays open for another toggle")
	# A real option Button activation (the mouse path) chooses a value.
	panel.editor.close_dropdown()
	panel.open_field(&"missile")
	panel.editor.option_button(0).pressed.emit()
	assert_eq(panel.current_draft().missile, &"")
	panel._input(_key(KEY_2))
	assert_eq(panel.current_slot(), 1)
	assert_true(panel.editor.draft.primary == &"arc")
	panel._input(_key(KEY_1))
	assert_eq(panel.current_draft().primary, picked_primary)
	assert_true(panel.current_draft().weave_layers.has(&"homing"))
	panel.apply()
	assert_eq(caught.count, 1)
	assert_eq(caught.slot, 0)
	assert_not_null(caught.build)
	assert_eq(caught.build.primary, picked_primary)
	assert_true(caught.build.weave_layers.has(&"homing"))
	# Mutating the panel draft after Apply does not mutate the emitted copy.
	panel.current_draft().primary = &"shot"
	assert_eq(caught.build.primary, picked_primary)
	panel.close()


func test_dropdown_caps_and_validation_gate_apply() -> void:
	var panel := _panel()
	await get_tree().process_frame
	var caught := ApplyCatcher.new()
	panel.apply_requested.connect(Callable(caught, "on_apply"))
	panel.current_draft().primary = &"missing_gun"
	panel.apply()
	assert_eq(caught.count, 0)
	assert_string_contains(panel.status_text(), "FIX BEFORE APPLY")
	assert_string_contains(panel.status_text(), "unknown primary")
	assert_true(panel.is_open())
	panel.current_draft().primary = &"rail"
	panel.open_field(&"absorbed")
	panel.editor.activate_option(&"arc")
	panel.editor.activate_option(&"shot")
	assert_eq(panel.current_draft().absorbed.size(), 2)
	panel.editor.activate_option(&"double")
	assert_eq(panel.current_draft().absorbed.size(), 2, "fusion cap blocks a third absorbed gun")
	assert_string_contains(panel.editor.current_message(), "Fusion cap reached")
	panel.editor.close_dropdown()
	panel.open_field(&"upgrades")
	panel.editor.activate_option(&"fusion_reactor")
	assert_true(panel.current_draft().upgrade_ids.has(&"fusion_reactor"))
	assert_string_contains(panel._detail_caps.text, "fusion slots 3")
	panel.editor.close_dropdown()
	panel.apply()
	assert_eq(caught.count, 1)
	assert_true(caught.build.upgrade_ids.has(&"fusion_reactor"))
	assert_string_contains(panel.status_text(), "Ready")


func test_closing_dropdowns_and_editor_never_fires_swaps_restarts_or_exits() -> void:
	var panel := _panel()
	await get_tree().process_frame
	watch_signals(panel)
	# Gameplay keys are swallowed while the panel owns input.
	for key in [KEY_Q, KEY_E, KEY_F, KEY_TAB, KEY_R, KEY_P, KEY_SPACE, KEY_ENTER]:
		panel._input(_key(key))
	assert_signal_not_emitted(panel, "swap_requested")
	assert_signal_not_emitted(panel, "reset_requested")
	assert_signal_not_emitted(panel, "exit_requested")
	assert_signal_not_emitted(panel, "close_requested")
	assert_signal_not_emitted(panel, "apply_requested")
	assert_true(panel.is_open())
	panel.open_field(&"primary")
	panel.button("apply").pressed.emit()
	assert_true(panel.dropdown_open() == false, "the first click closes the dropdown")
	assert_signal_not_emitted(panel, "apply_requested")
	panel.open_field(&"primary")
	panel.button("swap").pressed.emit()
	assert_signal_not_emitted(panel, "swap_requested")
	assert_false(panel.dropdown_open())
	panel.open_field(&"primary")
	panel.button("exit").pressed.emit()
	assert_signal_not_emitted(panel, "exit_requested")
	assert_true(panel.is_open())
	panel.open_field(&"primary")
	panel._input(_key(KEY_ESCAPE))
	assert_false(panel.dropdown_open())
	assert_true(panel.is_open())
	assert_signal_not_emitted(panel, "close_requested")
	assert_signal_not_emitted(panel, "exit_requested")
	panel._input(_key(KEY_ESCAPE))
	assert_false(panel.is_open())
	assert_signal_emit_count(panel, "close_requested", 1)
	assert_signal_not_emitted(panel, "exit_requested")
	panel.open(WeaponLabConfig.new(), 0, WeaponLabTargets.SCENARIO_DURABLE, true)
	await get_tree().process_frame
	panel.button("exit").pressed.emit()
	assert_signal_emit_count(panel, "exit_requested", 1)


func test_keyboard_and_gamepad_focus_survives_dropdowns() -> void:
	var panel := _panel()
	await get_tree().process_frame
	assert_true(panel.button("edit_a").has_focus(), "opening focuses the first editable-slot control")
	panel._input(_action(&"ui_down"))
	assert_true(panel.button("edit_b").has_focus())
	panel._input(_pad(JOY_BUTTON_DPAD_DOWN))
	assert_true(panel.editor.button_for_field(&"primary").has_focus(), "d-pad moves into the build fields")
	panel._input(_pad(JOY_BUTTON_A))
	assert_true(panel.dropdown_open(), "pad A opens the focused field")
	var option_owner := panel.get_viewport().gui_get_focus_owner() as Button
	assert_not_null(option_owner)
	panel._input(_pad(JOY_BUTTON_DPAD_DOWN))
	panel._input(_pad(JOY_BUTTON_A))
	assert_false(panel.dropdown_open())
	assert_ne(panel.current_draft().primary, &"rail", "pad down + A chose another primary")
	assert_true(panel.editor.button_for_field(&"primary").has_focus(), "closing a dropdown returns focus to its field")
	panel._input(_action(&"ui_down"))
	panel._input(_pad(JOY_BUTTON_DPAD_DOWN))
	panel._input(_key(KEY_1))
	assert_eq(panel.current_slot(), 0)
	panel._input(_pad(JOY_BUTTON_Y))
	assert_eq(panel.current_slot(), 1, "pad Y switches the edited slot, not the active weapon")
	panel._input(_pad(JOY_BUTTON_B))
	assert_false(panel.is_open(), "pad B closes the editor without leaving the lab")


func test_scenario_safe_and_reset_buttons_emit_intents_only() -> void:
	var panel := _panel()
	await get_tree().process_frame
	watch_signals(panel)
	panel.button("scenario").pressed.emit()
	assert_eq(panel.scenario_id(), WeaponLabTargets.SCENARIO_GROUP)
	panel.button("scenario").pressed.emit()
	assert_eq(panel.scenario_id(), WeaponLabTargets.SCENARIO_REFLECT)
	assert_signal_emit_count(panel, "scenario_changed", 2)
	panel.button("safe").pressed.emit()
	assert_false(panel.safe_mode())
	assert_signal_emitted_with_parameters(panel, "safe_mode_changed", [false])
	panel.button("reset").pressed.emit()
	assert_signal_emit_count(panel, "reset_requested", 1)
	var before := panel.current_draft().primary
	panel.button("scenario").pressed.emit()
	assert_eq(panel.current_draft().primary, before, "live controls do not mutate builds")
