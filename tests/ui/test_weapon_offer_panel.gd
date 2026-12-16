extends GutTest
## WI-ACQUIRE contract: the real weapon offer panel shows actual weapon names,
## roles and A/B destinations, emits explicit Equip/Keep and slot intents, and
## supports keyboard/pad focus without leaking input to gameplay.

var _catalog: WeaponOfferCatalog


func before_all() -> void:
	_catalog = WeaponOfferCatalog.load_live()


func _panel() -> WeaponOfferPanel:
	var panel := WeaponOfferPanel.new()
	add_child_autofree(panel)
	return panel


func _key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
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


func test_opening_panel_shows_real_names_roles_destination_and_explicit_keep() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 321)
	assert_eq(entries.size(), 3)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	assert_true(panel.is_open())
	assert_true(panel.is_visible_in_tree())
	assert_string_contains(panel.title_label.text, "OPENING")
	assert_string_contains(panel.hint_label.text, "actual weapon")
	assert_string_contains(panel.keep_button.text, "KEEP STANDARD GUN")
	assert_eq(panel.current_offer().size(), 3)
	assert_eq(panel.selected_index(), 0)
	assert_eq(panel.card_buttons().size(), 3)
	for i in entries.size():
		var entry := entries[i]
		var card := panel.card_buttons()[i]
		assert_string_contains(card.text, entry.display_name, "card %d names the real weapon" % i)
		assert_string_contains(card.text, entry.role, "card %d names its role" % i)
		assert_true(card.focus_mode == Control.FOCUS_ALL, "card %d is focusable" % i)
	var selected := panel.selected_entry()
	assert_not_null(selected)
	if selected == null:
		return
	assert_eq(selected.weapon_id, entries[0].weapon_id)
	assert_string_contains(panel.detail_label.text, selected.display_name)
	assert_string_contains(panel.detail_label.text, selected.role)
	assert_string_contains(panel.detail_label.text, "slot A")
	assert_string_contains(panel.slot_button.text, "SLOT A")
	assert_string_contains(panel.equip_button.text, "EQUIP")
	assert_string_contains(panel.equip_button.text, selected.display_name.to_upper())
	assert_string_contains(panel.equip_button.text, "SLOT A")
	assert_false(panel.equip_button.disabled)
	assert_false(panel.keep_button.disabled)
	assert_true(panel.card_buttons()[0].has_focus(), "opening focuses the first card")


func test_recurring_panel_shows_missile_secondary_role_and_skip_action() -> void:
	var panel := _panel()
	var secondary := _catalog.get_entry(&"missile_photon")
	assert_not_null(secondary)
	if secondary == null:
		return
	panel.open_recurring(secondary, 1)
	await get_tree().process_frame
	assert_true(panel.is_open())
	assert_string_contains(panel.title_label.text, "WEAPON ACQUISITION")
	assert_string_contains(panel.hint_label.text, "not an upgrade card")
	assert_string_contains(panel.keep_button.text, "SKIP WEAPON OFFER")
	assert_eq(panel.card_buttons().size(), 1)
	assert_string_contains(panel.card_buttons()[0].text, "Photon Torpedo")
	assert_string_contains(panel.card_buttons()[0].text, secondary.role)
	assert_string_contains(panel.card_buttons()[0].text, "Secondary")
	assert_string_contains(panel.detail_label.text, "Photon Torpedo")
	assert_string_contains(panel.detail_label.text, "slot B")
	assert_string_contains(panel.detail_label.text, "missile secondary")
	assert_string_contains(panel.detail_label.text, "no card or purchase")
	assert_string_contains(panel.equip_button.text, "PHOTON TORPEDO")
	assert_string_contains(panel.equip_button.text, "SLOT B")
	assert_string_contains(panel.slot_button.text, "SLOT B")


func test_explicit_equip_emits_selected_weapon_and_slot_then_closes() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 444)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	watch_signals(panel)
	assert_true(panel.select_weapon(1))
	assert_eq(panel.selected_index(), 1)
	assert_signal_emitted_with_parameters(panel, "selection_changed", [entries[1].weapon_id])
	assert_string_contains(panel.detail_label.text, entries[1].display_name)
	assert_true(panel.toggle_slot())
	assert_eq(panel.destination_slot(), 1)
	assert_string_contains(panel.slot_button.text, "SLOT B")
	assert_string_contains(panel.equip_button.text, "SLOT B")
	assert_signal_emitted_with_parameters(panel, "slot_changed", [1])
	panel.equip_button.pressed.emit()
	assert_signal_emit_count(panel, "equip_requested", 1)
	assert_signal_emitted_with_parameters(panel, "equip_requested", [entries[1].weapon_id, 1])
	assert_signal_not_emitted(panel, "keep_requested")
	assert_false(panel.visible)
	assert_false(panel.is_open())
	assert_true(panel.is_locked())
	assert_false(panel.equip_selected(), "a hidden locked panel cannot emit twice")
	assert_signal_emit_count(panel, "equip_requested", 1)


func test_explicit_keep_and_skip_emit_keep_once_without_equip() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 555)
	panel.open_opening(entries, 0)
	watch_signals(panel)
	panel.keep_button.pressed.emit()
	assert_signal_emit_count(panel, "keep_requested", 1)
	assert_signal_not_emitted(panel, "equip_requested")
	assert_false(panel.visible)
	assert_false(panel.request_keep())
	assert_signal_emit_count(panel, "keep_requested", 1)
	var entry := _catalog.get_entry(&"arc")
	assert_not_null(entry)
	if entry == null:
		return
	var second := _panel()
	second.open_recurring(entry, 0)
	await get_tree().process_frame
	watch_signals(second)
	second._input(_key(KEY_K))
	assert_signal_emit_count(second, "keep_requested", 1)
	assert_signal_not_emitted(second, "equip_requested")
	assert_false(second.visible)


func test_keyboard_focus_selection_slot_and_equip_work() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 808)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	assert_true(panel.card_buttons()[0].has_focus(), "first card starts focused")
	watch_signals(panel)
	panel._input(_action(&"ui_right"))
	assert_true(panel.card_buttons()[1].has_focus(), "right arrow moves card focus")
	assert_eq(panel.selected_index(), 1, "focus move selects the focused card")
	assert_signal_emitted_with_parameters(panel, "selection_changed", [entries[1].weapon_id])
	panel._input(_action(&"ui_down"))
	assert_true(panel.equip_button.has_focus(), "down moves focus to the explicit Equip action")
	panel._input(_key(KEY_TAB))
	assert_eq(panel.destination_slot(), 1)
	assert_signal_emitted_with_parameters(panel, "slot_changed", [1])
	assert_string_contains(panel.equip_button.text, "SLOT B")
	panel._input(_key(KEY_ENTER))
	assert_signal_emit_count(panel, "equip_requested", 1)
	assert_signal_emitted_with_parameters(panel, "equip_requested", [entries[1].weapon_id, 1])
	assert_signal_not_emitted(panel, "keep_requested")
	assert_false(panel.visible)


func test_number_keys_pick_and_focus_equip_for_an_immediate_keyboard_flow() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 809)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	watch_signals(panel)
	panel._input(_key(KEY_3))
	assert_eq(panel.selected_index(), 2)
	assert_string_contains(panel.detail_label.text, entries[2].display_name)
	assert_true(panel.equip_button.has_focus(), "number pick moves focus to Equip")
	panel._input(_key(KEY_SPACE))
	assert_signal_emit_count(panel, "equip_requested", 1)
	assert_signal_emitted_with_parameters(panel, "equip_requested", [entries[2].weapon_id, 0])


func test_pad_dpad_l3_and_accept_move_focus_toggle_slot_and_equip() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 909)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	assert_true(panel.card_buttons()[0].has_focus())
	watch_signals(panel)
	panel._input(_pad(JOY_BUTTON_DPAD_RIGHT))
	assert_true(panel.card_buttons()[1].has_focus(), "d-pad right moves card focus")
	assert_eq(panel.selected_index(), 1)
	panel._input(_pad(JOY_BUTTON_LEFT_STICK))
	assert_eq(panel.destination_slot(), 1, "L3 toggles A/B destination")
	assert_signal_emitted_with_parameters(panel, "slot_changed", [1])
	panel._input(_pad(JOY_BUTTON_DPAD_DOWN))
	assert_true(panel.equip_button.has_focus(), "d-pad down reaches Equip")
	panel._input(_pad(JOY_BUTTON_A))
	assert_signal_emit_count(panel, "equip_requested", 1)
	assert_signal_emitted_with_parameters(panel, "equip_requested", [entries[1].weapon_id, 1])
	assert_false(panel.visible)


func test_pad_focus_reaches_keep_and_accept_skips_or_keeps() -> void:
	var panel := _panel()
	var entry := _catalog.get_entry(&"mine_layer")
	assert_not_null(entry)
	if entry == null:
		return
	panel.open_recurring(entry, 0)
	await get_tree().process_frame
	assert_true(panel.card_buttons()[0].has_focus())
	watch_signals(panel)
	panel._input(_pad(JOY_BUTTON_DPAD_DOWN))
	assert_true(panel.equip_button.has_focus())
	panel._input(_pad(JOY_BUTTON_DPAD_RIGHT))
	assert_true(panel.keep_button.has_focus(), "d-pad moves focus to explicit Skip/Keep")
	panel._input(_pad(JOY_BUTTON_A))
	assert_signal_emit_count(panel, "keep_requested", 1)
	assert_signal_not_emitted(panel, "equip_requested")
	assert_false(panel.visible)


func test_open_panel_swallows_gameplay_keys_and_hidden_panel_is_inert() -> void:
	var panel := _panel()
	var entries := WeaponAcquisition.opening_offer(_catalog, 606)
	panel.open_opening(entries, 0)
	await get_tree().process_frame
	watch_signals(panel)
	panel._input(_key(KEY_Z))
	assert_true(panel.visible, "fire key does not close or equip")
	assert_eq(panel.selected_index(), 0, "gameplay key does not change selection")
	assert_signal_not_emitted(panel, "equip_requested")
	assert_signal_not_emitted(panel, "keep_requested")
	assert_signal_not_emitted(panel, "slot_changed")
	panel.request_keep()
	assert_false(panel.visible)
	panel._input(_key(KEY_2))
	assert_false(panel.visible)
	assert_eq(panel.selected_index(), 0, "hidden panel ignores input")
	assert_signal_emit_count(panel, "keep_requested", 1)


func test_empty_offer_disables_equip_but_keeps_explicit_keep_available() -> void:
	var panel := _panel()
	var empty: Array[WeaponOfferCatalog.Entry] = []
	panel.open_opening(empty, 0)
	await get_tree().process_frame
	assert_true(panel.is_open())
	assert_null(panel.selected_entry())
	assert_eq(panel.selected_index(), -1)
	assert_true(panel.equip_button.disabled)
	assert_false(panel.keep_button.disabled)
	assert_false(panel.equip_selected())
	watch_signals(panel)
	panel.keep_button.pressed.emit()
	assert_signal_emit_count(panel, "keep_requested", 1)
	assert_signal_not_emitted(panel, "equip_requested")
