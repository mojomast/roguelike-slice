extends GutTest
## WI-ACCESS-UI: the title WEAPON LAB entry and the lab-only pause EDIT BUILD
## affordance. Core consumers and real lab lifecycle are integration-owned.

const TITLE := preload("res://src/ui/title_screen.tscn")
const PAUSE := preload("res://src/ui/pause_menu.tscn")
const TMP_PATH := "user://test_weapon_lab_menu_settings.cfg"

var _saved_settings_path := ""


func before_each() -> void:
	InputSetup.ensure_actions()
	_saved_settings_path = Settings.instance().path
	Settings.instance().path = TMP_PATH
	get_tree().paused = false
	_wipe()


func after_each() -> void:
	get_tree().paused = false
	Settings.instance().path = _saved_settings_path
	_wipe()
	var shells: Array[MetaShell] = []
	_collect_shells(self, shells)
	for shell in shells:
		if is_instance_valid(shell):
			shell.release_session()
			if shell.get_parent() == self:
				shell.free()
	AccessibilityOptions.live = null


func test_title_weapon_lab_button_emits_exactly_one_intent_and_no_campaign_start() -> void:
	var title := _title()
	assert_not_null(title.weapon_lab_button)
	if title.weapon_lab_button == null:
		return
	assert_eq(title.weapon_lab_button.text, "WEAPON LAB")
	await get_tree().process_frame
	title.weapon_lab_button.grab_focus()
	watch_signals(EventBus)
	await _tap_key(KEY_ENTER)
	assert_signal_emit_count(EventBus, "weapon_lab_requested", 1)
	assert_signal_not_emitted(EventBus, "start_requested")
	assert_signal_not_emitted(EventBus, "restart_requested")


func test_title_weapon_lab_button_is_keyboard_and_pad_focusable() -> void:
	var title := _title()
	var button := title.weapon_lab_button
	assert_not_null(button)
	if button == null:
		return
	assert_true(button.visible)
	assert_true(button.is_visible_in_tree())
	assert_false(button.disabled)
	assert_eq(button.focus_mode, Control.FOCUS_ALL)
	button.grab_focus()
	assert_true(button.has_focus(), "keyboard and pad focus reaches WEAPON LAB")


func test_title_dpad_reaches_weapon_lab_and_a_emits_once_without_campaign_start() -> void:
	var title := _title()
	await get_tree().process_frame
	title.start_button.grab_focus()
	for _step in range(6):
		await _tap_pad(JOY_BUTTON_DPAD_DOWN)
		if title.weapon_lab_button.has_focus():
			break
	assert_true(title.weapon_lab_button.has_focus(), "real d-pad events navigate from START RUN to WEAPON LAB")
	watch_signals(EventBus)
	await _tap_pad(JOY_BUTTON_A)
	assert_signal_emit_count(EventBus, "weapon_lab_requested", 1)
	assert_signal_not_emitted(EventBus, "start_requested")


func test_title_gamepad_focus_skips_hidden_controls() -> void:
	var title := _title()
	title.stages_button.visible = false
	title.how_to_button.visible = false
	title.training_button.visible = false
	title.start_button.grab_focus()
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(title.weapon_lab_button.has_focus(), "hidden title buttons are not focus stops")


func test_title_dpad_preserves_seed_editing_focus() -> void:
	var title := _title()
	await get_tree().process_frame
	title.seed_edit.text = "4242"
	var native_focus := await _native_pad_focus(title, title.seed_edit, JOY_BUTTON_DPAD_DOWN)
	title.seed_edit.grab_focus()
	assert_true(title.seed_edit.has_focus())
	watch_signals(EventBus)
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(get_viewport().gui_get_focus_owner(), native_focus,
		"d-pad preserves native GUI navigation from the seed editor")
	assert_eq(title.seed_edit.text, "4242")
	assert_false(title.weapon_lab_button.has_focus())
	assert_signal_not_emitted(EventBus, "weapon_lab_requested")
	assert_signal_not_emitted(EventBus, "start_requested")


func test_title_dpad_preserves_metashell_button_and_name_focus() -> void:
	var title := _title()
	await get_tree().process_frame
	var shell := MetaShell.find_from(title)
	assert_not_null(shell)
	if shell == null:
		return
	var native_scores := await _native_pad_focus(title, shell.scores_button, JOY_BUTTON_DPAD_DOWN)
	shell.scores_button.grab_focus()
	assert_true(shell.scores_button.has_focus())
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(get_viewport().gui_get_focus_owner(), native_scores,
		"title-local navigation preserves the shell's native focus path")
	shell.name_edit.text = "PILOT"
	var native_name := await _native_pad_focus(title, shell.name_edit, JOY_BUTTON_DPAD_UP)
	shell.name_edit.grab_focus()
	assert_true(shell.name_edit.has_focus())
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	assert_eq(get_viewport().gui_get_focus_owner(), native_name,
		"title-local navigation preserves the pilot editor's native focus path")
	assert_eq(shell.name_edit.text, "PILOT")
	assert_false(title.weapon_lab_button.has_focus())


func test_title_gamepad_lab_activation_respects_open_modals() -> void:
	var title := _title()
	watch_signals(EventBus)
	title.how_to.open()
	title.weapon_lab_button.grab_focus()
	title._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_requested")
	title.how_to.close()
	title.codex.open(title.options_panel.profile)
	title.weapon_lab_button.grab_focus()
	title._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_requested")
	title.codex.close()
	var shell := MetaShell.find_from(title)
	assert_not_null(shell)
	if shell == null:
		return
	shell.open_scores()
	title.weapon_lab_button.grab_focus()
	title._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_requested")
	assert_signal_not_emitted(EventBus, "start_requested")
	shell.overlay.hide_page()


func test_pause_edit_build_hidden_and_unfocusable_in_ordinary_play() -> void:
	var menu := _pause()
	assert_not_null(menu.edit_build_button)
	if menu.edit_build_button == null:
		return
	assert_eq(menu.edit_build_button.text, "EDIT BUILD")
	assert_false(menu.edit_build_button.visible)
	assert_eq(menu.edit_build_button.focus_mode, Control.FOCUS_NONE)
	EventBus.pause_toggled.emit(true)
	assert_false(menu.edit_build_button.visible)
	assert_true(menu.edit_build_button.disabled)
	assert_eq(menu.edit_build_button.focus_mode, Control.FOCUS_NONE)
	watch_signals(EventBus)
	menu.edit_build_button.pressed.emit()
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")
	menu.resume_button.grab_focus()
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(menu.restart_button.has_focus(), "hidden EDIT BUILD stays out of real d-pad navigation")


func test_weapon_lab_activation_exposes_pause_edit_build() -> void:
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	assert_true(menu.edit_build_button.visible)
	assert_false(menu.edit_build_button.disabled)
	assert_eq(menu.edit_build_button.focus_mode, Control.FOCUS_ALL)
	EventBus.pause_toggled.emit(true)
	menu.edit_build_button.grab_focus()
	assert_true(menu.edit_build_button.has_focus(), "EDIT BUILD is focusable during a lab session")
	menu.resume_button.grab_focus()
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(menu.edit_build_button.has_focus(), "real d-pad navigation reaches EDIT BUILD")


func test_pause_edit_build_closes_pause_and_emits_exactly_one_edit_intent() -> void:
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	get_tree().paused = true
	EventBus.pause_toggled.emit(true)
	assert_true(menu.visible)
	assert_true(get_tree().paused)
	await get_tree().process_frame
	watch_signals(EventBus)
	var at_emit: Array = []
	var on_edit: Callable = func() -> void:
		at_emit.append({"visible": menu.visible, "paused": get_tree().paused})
	EventBus.weapon_lab_edit_requested.connect(on_edit, CONNECT_ONE_SHOT)
	menu.edit_build_button.grab_focus()
	await _tap_pad(JOY_BUTTON_A)
	assert_signal_emit_count(EventBus, "weapon_lab_edit_requested", 1)
	assert_signal_emit_count(EventBus, "pause_toggled", 1)
	assert_signal_emitted_with_parameters(EventBus, "pause_toggled", [false])
	assert_false(menu.visible)
	assert_false(get_tree().paused)
	assert_eq(at_emit.size(), 1)
	var seen: Dictionary = at_emit[0]
	assert_false(bool(seen["visible"]), "pause overlay closes before the edit intent")
	assert_false(bool(seen["paused"]), "tree unpauses before the edit intent")


func test_pause_edit_build_keyboard_enter_activates_exactly_once() -> void:
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	get_tree().paused = true
	EventBus.pause_toggled.emit(true)
	await get_tree().process_frame
	menu.edit_build_button.grab_focus()
	watch_signals(EventBus)
	await _tap_key(KEY_ENTER)
	assert_signal_emit_count(EventBus, "weapon_lab_edit_requested", 1)
	assert_signal_emit_count(EventBus, "pause_toggled", 1)
	assert_signal_emitted_with_parameters(EventBus, "pause_toggled", [false])
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_pause_gamepad_edit_activation_respects_settings_and_open_modals() -> void:
	_title() # Builds the real MetaShell that PauseMenu discovers through its parent.
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	EventBus.pause_toggled.emit(true)
	menu.edit_build_button.grab_focus()
	watch_signals(EventBus)
	menu._show_settings()
	menu._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")
	menu._show_main()
	menu.show_help()
	menu.edit_build_button.grab_focus()
	menu._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")
	menu._hide_help()
	menu.show_codex()
	menu.edit_build_button.grab_focus()
	menu._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")
	menu._hide_codex()
	var shell := MetaShell.find_from(menu)
	assert_not_null(shell)
	if shell == null:
		return
	shell.open_scores()
	menu.edit_build_button.grab_focus()
	menu._input(_pad_event(JOY_BUTTON_A))
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")
	shell.overlay.hide_page()
	assert_true(menu.visible, "rejected pad input never closes the pause overlay")


func test_weapon_lab_exit_clears_pause_edit_build_affordance() -> void:
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	EventBus.pause_toggled.emit(true)
	menu.edit_build_button.grab_focus()
	assert_true(menu.edit_build_button.has_focus())
	EventBus.weapon_lab_active_changed.emit(false)
	assert_false(menu.edit_build_button.visible)
	assert_eq(menu.edit_build_button.focus_mode, Control.FOCUS_NONE)
	assert_false(menu.edit_build_button.has_focus())
	watch_signals(EventBus)
	menu.edit_build_button.pressed.emit()
	assert_signal_not_emitted(EventBus, "weapon_lab_edit_requested")


func test_title_state_clears_pause_edit_build_affordance() -> void:
	var menu := _pause()
	EventBus.weapon_lab_active_changed.emit(true)
	assert_true(menu.edit_build_button.visible)
	EventBus.state_changed.emit("title")
	assert_false(menu.edit_build_button.visible)
	assert_eq(menu.edit_build_button.focus_mode, Control.FOCUS_NONE)


func _tap_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _native_pad_focus(title: TitleScreen, origin: Control, button: JoyButton) -> Control:
	title.set_process_input(false)
	origin.grab_focus()
	await _tap_pad(button)
	var result := get_viewport().gui_get_focus_owner()
	title.set_process_input(true)
	return result


func _tap_pad(button: JoyButton) -> void:
	var event := _pad_event(button)
	Input.parse_input_event(event)
	await get_tree().process_frame
	var release := event.duplicate() as InputEventJoypadButton
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _pad_event(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _title() -> TitleScreen:
	return add_child_autofree(TITLE.instantiate()) as TitleScreen


func _pause() -> PauseMenu:
	return add_child_autofree(PAUSE.instantiate()) as PauseMenu


func _wipe() -> void:
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func _collect_shells(node: Node, out: Array[MetaShell]) -> void:
	if node is MetaShell:
		out.append(node as MetaShell)
	for child in node.get_children():
		_collect_shells(child, out)
