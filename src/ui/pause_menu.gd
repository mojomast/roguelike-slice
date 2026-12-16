class_name PauseMenu
extends Control
## Pause overlay: Resume / Restart seed / Settings / Fusion Codex / Quit.
##
## WIRE-5: FUSION CODEX opens the same CodexPanel the title screen uses (SPP-2),
## reading the saved Profile, so discoveries made earlier in this run show up.
##
## RunController owns the Esc toggle: it flips `get_tree().paused` and emits
## `EventBus.pause_toggled`. This menu mirrors that contract when the player
## picks Resume (unpause, then emit false) and marks Escape handled so the
## controller cannot toggle a second time in the same event.
##
## The settings panel writes straight to the `Settings` singleton, which owns
## persistence and the audio buses. VFX systems read `Settings.reduced_motion()`
## and `Settings.shake_scale()`. Difficulty is the run setting (Story, Easy,
## Normal, Hard). It is saved immediately and used the next time a run starts.

signal restart_requested
signal quit_requested

## Ignore the Escape that opened the menu; it keeps travelling after
## RunController emits `pause_toggled(true)`.
const CANCEL_SUPPRESS_MSEC := 150
const PERCENT := 100.0
## OptionButton index maps straight to `Settings.gore_intensity` (0..3).
const GORE_LABELS: Array[String] = ["Off", "Low", "Medium", "High"]
## Typing difficulty index maps straight to `Settings.typing_difficulty` (0..3).
const TYPING_LABELS: Array[String] = ["Super Easy", "Easy", "Medium", "Hard"]

@onready var menu: VBoxContainer = %Menu
@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var settings_button: Button = %SettingsButton
@onready var codex_button: Button = %CodexButton
@onready var quit_button: Button = %QuitButton
@onready var center: Control = $Center

@onready var settings_panel: VBoxContainer = %SettingsPanel
@onready var master_slider: HSlider = %MasterSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var shake_slider: HSlider = %ShakeSlider
@onready var gore_option: OptionButton = %GoreOption
@onready var reduced_motion_toggle: CheckButton = %ReducedMotionToggle
@onready var crt_toggle: CheckButton = %CrtToggle
@onready var auto_fire_toggle: CheckButton = %AutoFireToggle
@onready var typing_difficulty_option: OptionButton = %TypingDifficultyOption
@onready var typing_segments_toggle: CheckButton = %TypingSegmentsToggle
@onready var typing_speed_slider: HSlider = %TypingSpeedSlider
@onready var typing_text_slider: HSlider = %TypingTextSlider
@onready var typing_speed_value: Label = %TypingSpeedValue
@onready var typing_text_value: Label = %TypingTextValue
@onready var back_button: Button = %BackButton

var difficulty_option: OptionButton
var help_button: Button
var edit_build_button: Button
var skip_lesson_button: Button
var replay_lesson_button: Button
var end_training_button: Button
var help: HowToPlay
var _settings_scroll: ScrollContainer

var _settings: Settings
var _buttons: Array[Button] = []
var _syncing := false
var _weapon_lab_active := false
var _suppress_cancel_until := 0
var _run_seed := -1
var codex: CodexPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_settings = Settings.instance()
	_buttons = [resume_button, restart_button, settings_button, codex_button, quit_button]
	_build_help()

	for label in GORE_LABELS:
		gore_option.add_item(label)
	for label in TYPING_LABELS:
		typing_difficulty_option.add_item(label)
	_build_difficulty_row()

	resume_button.pressed.connect(resume)
	restart_button.pressed.connect(restart_seed)
	settings_button.pressed.connect(_show_settings)
	codex_button.pressed.connect(show_codex)
	quit_button.pressed.connect(_quit)
	back_button.pressed.connect(_show_main)

	codex = CodexPanel.new()
	codex.name = "Codex"
	add_child(codex)
	codex.closed.connect(_on_codex_closed)

	master_slider.value_changed.connect(_on_master_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	music_slider.value_changed.connect(_on_music_changed)
	shake_slider.value_changed.connect(_on_shake_changed)
	gore_option.item_selected.connect(_on_gore_selected)
	difficulty_option.item_selected.connect(_on_difficulty_selected)
	typing_difficulty_option.item_selected.connect(_on_typing_difficulty_selected)
	typing_segments_toggle.toggled.connect(_on_typing_segments_toggled)
	typing_speed_slider.value_changed.connect(_on_typing_speed_changed)
	typing_text_slider.value_changed.connect(_on_typing_text_changed)
	reduced_motion_toggle.toggled.connect(_on_reduced_motion_toggled)
	crt_toggle.toggled.connect(_on_crt_toggled)
	auto_fire_toggle.toggled.connect(_on_auto_fire_toggled)

	_settings.changed.connect(_on_settings_changed)
	EventBus.pause_toggled.connect(_on_pause_toggled)
	EventBus.run_started.connect(_on_run_started)
	EventBus.weapon_lab_active_changed.connect(_on_weapon_lab_active_changed)
	EventBus.state_changed.connect(_on_state_changed)
	var shell := MetaShell.find_from(self)
	if shell != null:
		shell.attach_pause(self)

	_contain_settings()
	_sync_controls()
	# Deferred so MusicDirector has created the Music bus before we set it.
	_settings.apply_audio.call_deferred()
	_fit_pause_panel.call_deferred()


## Resume, Restart and Quit all leave the pause state through the same path:
## unpause first, then emit `pause_toggled(false)` so the menu closes itself.
func resume() -> void:
	get_tree().paused = false
	EventBus.pause_toggled.emit(false)


func restart_seed() -> void:
	get_tree().paused = false
	EventBus.pause_toggled.emit(false)
	restart_requested.emit()
	EventBus.start_requested.emit(_run_seed)


func _quit() -> void:
	var shell := MetaShell.find_from(self)
	if shell != null:
		shell.quit_to_title()
	else:
		get_tree().paused = false
		EventBus.pause_toggled.emit(false)
	quit_requested.emit()


func _on_pause_toggled(paused: bool) -> void:
	if paused:
		_open()
	else:
		_close()


func _open() -> void:
	_hide_codex()
	_hide_help()
	menu.visible = true
	_set_settings_open(false)
	_sync_training_buttons()
	_sync_lab_edit_button()
	_sync_controls()
	visible = true
	_suppress_cancel_until = Time.get_ticks_msec() + CANCEL_SUPPRESS_MSEC
	resume_button.grab_focus.call_deferred()


func _close() -> void:
	visible = false
	_hide_codex()
	_hide_help()
	_set_settings_open(false)
	menu.visible = true
	_settings.save()


func _show_settings() -> void:
	menu.visible = false
	_set_settings_open(true)
	_fit_pause_panel()
	master_slider.grab_focus.call_deferred()


## Opens the Fusion Codex over the pause menu with the saved profile.
func show_codex(p_profile: Profile = null) -> void:
	center.visible = false
	codex.open(p_profile if p_profile != null else Profile.load_default())


func codex_open() -> bool:
	return codex != null and codex.visible


func _on_codex_closed() -> void:
	center.visible = true
	if visible:
		codex_button.grab_focus.call_deferred()


func _hide_codex() -> void:
	if codex != null and codex.visible:
		codex.visible = false
	center.visible = true


func show_help() -> void:
	_hide_codex()
	center.visible = false
	var layout: PowerBarDef = preload("res://data/power_bar/classic.tres")
	var rc := _run_controller()
	if rc != null and rc.power_layout != null:
		layout = rc.power_layout
	help.open(layout)


func help_open() -> bool:
	return help != null and help.visible


func _hide_help() -> void:
	if help != null and help.visible:
		help.visible = false
	if not codex_open():
		center.visible = true


func _on_help_closed() -> void:
	if not codex_open():
		center.visible = true
	if visible and help_button != null:
		help_button.grab_focus.call_deferred()


func _build_help() -> void:
	help_button = Button.new()
	help_button.name = "HowToPlayButton"
	help_button.text = "HOW TO PLAY"
	help_button.pressed.connect(show_help)
	menu.add_child(help_button)
	menu.move_child(help_button, quit_button.get_index())
	_build_lab_edit()
	_buttons.clear()
	for child in menu.get_children():
		if child is Button:
			_buttons.append(child as Button)
	_build_training_buttons()
	help = HowToPlay.new()
	help.name = "HowToPlay"
	help.mount_on(self)
	help.closed.connect(_on_help_closed)


func _build_lab_edit() -> void:
	edit_build_button = Button.new()
	edit_build_button.name = "EditBuildButton"
	edit_build_button.text = "EDIT BUILD"
	edit_build_button.tooltip_text = "Reopen the Weapon Lab build editor"
	edit_build_button.visible = false
	edit_build_button.disabled = true
	edit_build_button.focus_mode = Control.FOCUS_NONE
	edit_build_button.pressed.connect(edit_weapon_lab_build)
	menu.add_child(edit_build_button)
	menu.move_child(edit_build_button, resume_button.get_index() + 1)


## The lab owns the world only while RunController says so. Close the pause
## overlay before asking core to reopen the editor so no modal stacks remain.
func edit_weapon_lab_build() -> void:
	if not _weapon_lab_active or edit_build_button == null:
		return
	get_tree().paused = false
	EventBus.pause_toggled.emit(false)
	EventBus.weapon_lab_edit_requested.emit()


func _on_weapon_lab_active_changed(active: bool) -> void:
	_weapon_lab_active = active
	_sync_lab_edit_button()


func _on_state_changed(state_name: String) -> void:
	if state_name == "title":
		_weapon_lab_active = false
		_sync_lab_edit_button()


func _sync_lab_edit_button() -> void:
	if edit_build_button == null:
		return
	edit_build_button.visible = _weapon_lab_active
	edit_build_button.disabled = not _weapon_lab_active
	edit_build_button.focus_mode = Control.FOCUS_ALL if _weapon_lab_active else Control.FOCUS_NONE
	if not _weapon_lab_active and edit_build_button.has_focus():
		edit_build_button.release_focus()
		if visible:
			resume_button.grab_focus()


func _build_training_buttons() -> void:
	skip_lesson_button = _training_button("SkipLessonButton", "SKIP LESSON", _skip_lesson)
	replay_lesson_button = _training_button("ReplayLessonButton", "REPLAY LESSON", _replay_lesson)
	end_training_button = _training_button("EndTrainingButton", "END TRAINING", _end_training)


func _training_button(node_name: String, label: String, call: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.visible = false
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(call)
	menu.add_child(button)
	menu.move_child(button, quit_button.get_index())
	return button


func _sync_training_buttons() -> void:
	var rc := _run_controller()
	var training := rc != null and rc.training_session and rc.tutorial != null
	for button in [skip_lesson_button, replay_lesson_button, end_training_button]:
		if button == null:
			continue
		button.visible = training
		button.focus_mode = Control.FOCUS_ALL if training else Control.FOCUS_NONE


func _skip_lesson() -> void:
	var rc := _run_controller()
	if rc != null and rc.tutorial != null:
		rc.tutorial.skip_lesson()
	resume()


func _replay_lesson() -> void:
	var rc := _run_controller()
	if rc != null and rc.tutorial != null:
		rc.tutorial.replay_lesson()
	resume()


func _end_training() -> void:
	var rc := _run_controller()
	if rc != null and rc.tutorial != null:
		rc.tutorial.skip()
	resume()


func _run_controller() -> RunController:
	var node: Node = self
	while node != null:
		var found := node.get_node_or_null("RunController") as RunController
		if found != null:
			return found
		node = node.get_parent()
	return null


func _show_main() -> void:
	menu.visible = true
	_set_settings_open(false)
	settings_button.grab_focus.call_deferred()


func _on_run_started(run_seed: int) -> void:
	_run_seed = run_seed


func _on_master_changed(value: float) -> void:
	if _syncing:
		return
	_settings.master_volume = value


func _on_sfx_changed(value: float) -> void:
	if _syncing:
		return
	_settings.sfx_volume = value


func _on_music_changed(value: float) -> void:
	if _syncing:
		return
	_settings.music_volume = value


func _on_shake_changed(value: float) -> void:
	if _syncing:
		return
	_settings.screen_shake = value / PERCENT


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_fit_pause_panel()


## Settings used to be taller than a 720-tall view, so CenterContainer pushed
## "PAUSED" off the top and BACK off the bottom. The column scrolls inside the
## viewport instead, and the title stays outside the scroll.
func _contain_settings() -> void:
	if settings_panel == null or _settings_scroll != null:
		return
	settings_panel.add_theme_constant_override("separation", 4)
	_shrink_settings_fonts(settings_panel)
	var host := settings_panel.get_parent()
	var scroll := ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.visible = false
	var index := settings_panel.get_index()
	host.remove_child(settings_panel)
	host.add_child(scroll)
	host.move_child(scroll, index)
	scroll.add_child(settings_panel)
	settings_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll = scroll


func _shrink_settings_fonts(node: Node) -> void:
	if node is Label:
		(node as Label).add_theme_font_size_override("font_size", 16)
	if node is Button:
		_tighten_button(node as Button)
	if node is HSlider:
		var slider := node as HSlider
		slider.custom_minimum_size = Vector2(slider.custom_minimum_size.x, 18.0)
	for child in node.get_children():
		_shrink_settings_fonts(child)


func _tighten_button(button: Button) -> void:
	button.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "focus"]:
		var source := button.get_theme_stylebox(state)
		if source == null or not (source is StyleBoxFlat):
			continue
		var flat := source.duplicate() as StyleBoxFlat
		flat.content_margin_top = 2.0
		flat.content_margin_bottom = 2.0
		button.add_theme_stylebox_override(state, flat)


func _set_settings_open(open: bool) -> void:
	settings_panel.visible = open
	if _settings_scroll != null:
		_settings_scroll.visible = open
		if not open:
			_settings_scroll.custom_minimum_size = Vector2.ZERO


func _fit_pause_panel() -> void:
	if _settings_scroll == null or not _settings_scroll.visible:
		return
	var limit := maxf(240.0, size.y - 24.0)
	var title := get_node_or_null("Center/Panel/VBox/Title") as Control
	var title_h := title.get_combined_minimum_size().y if title != null else 64.0
	var available := maxf(160.0, limit - title_h - 36.0)
	var content_h := settings_panel.get_combined_minimum_size().y
	_settings_scroll.custom_minimum_size = Vector2(520.0, minf(content_h, available))


func _build_difficulty_row() -> void:
	var row := HBoxContainer.new()
	row.name = "DifficultyRow"
	row.add_theme_constant_override("separation", 12)
	var caption := Label.new()
	caption.text = "Difficulty"
	caption.custom_minimum_size = Vector2(190, 0)
	row.add_child(caption)
	difficulty_option = OptionButton.new()
	difficulty_option.name = "DifficultyOption"
	difficulty_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for level_name in DifficultyLevel.LABELS:
		difficulty_option.add_item(level_name)
	row.add_child(difficulty_option)
	settings_panel.add_child(row)
	settings_panel.move_child(row, 0)


func _on_difficulty_selected(index: int) -> void:
	if _syncing:
		return
	_settings.difficulty = index
	_settings.save()


func _on_gore_selected(index: int) -> void:
	if _syncing:
		return
	_settings.gore_intensity = index


func _on_typing_difficulty_selected(index: int) -> void:
	if _syncing:
		return
	_settings.typing_difficulty = index


func _on_typing_segments_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	_settings.typing_segments_enabled = toggled_on


func _on_typing_speed_changed(value: float) -> void:
	if _syncing:
		return
	_settings.typing_speed_scale = value
	typing_speed_value.text = _percent_text(value)


func _on_typing_text_changed(value: float) -> void:
	if _syncing:
		return
	_settings.typing_text_scale = value
	typing_text_value.text = _percent_text(value)


func _percent_text(value: float) -> String:
	return "%d%%" % roundi(value * PERCENT)


func _on_reduced_motion_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	_settings.reduced_motion_enabled = toggled_on


func _on_crt_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	_settings.crt = toggled_on


func _on_auto_fire_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	_settings.auto_fire = toggled_on


func _on_settings_changed() -> void:
	_sync_controls()
	_settings.apply_audio()


func _sync_controls() -> void:
	_syncing = true
	master_slider.value = _settings.master_volume
	sfx_slider.value = _settings.sfx_volume
	music_slider.value = _settings.music_volume
	shake_slider.value = _settings.screen_shake * PERCENT
	gore_option.select(_settings.gore_intensity)
	if difficulty_option != null:
		difficulty_option.select(DifficultyLevel.clamp_id(_settings.difficulty))
	typing_difficulty_option.select(_settings.typing_difficulty)
	typing_segments_toggle.button_pressed = _settings.typing_segments_enabled
	typing_speed_slider.value = _settings.typing_speed_scale
	typing_text_slider.value = _settings.typing_text_scale
	typing_speed_value.text = _percent_text(_settings.typing_speed_scale)
	typing_text_value.text = _percent_text(_settings.typing_text_scale)
	reduced_motion_toggle.button_pressed = _settings.reduced_motion_enabled
	crt_toggle.button_pressed = _settings.crt
	auto_fire_toggle.button_pressed = _settings.auto_fire
	_syncing = false


func _input(event: InputEvent) -> void:
	if not visible or codex_open() or help_open():
		return
	var shell := MetaShell.find_from(self)
	if shell != null and shell.is_open():
		return
	if event.is_action_pressed("ui_cancel"):
		if Time.get_ticks_msec() < _suppress_cancel_until:
			return
		_on_cancel()
		get_viewport().set_input_as_handled()
		return
	if settings_panel.visible:
		return
	var pad := event as InputEventJoypadButton
	if _is_pad_press(pad, JOY_BUTTON_A):
		# Keep this local to the conditional lab action. Other pause buttons
		# retain their existing keyboard and controller/confirm behaviour.
		if _weapon_lab_active and get_viewport().gui_get_focus_owner() == edit_build_button \
				and edit_build_button.is_visible_in_tree() and not edit_build_button.disabled:
			edit_build_button.pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_down") or _is_pad_press(pad, JOY_BUTTON_DPAD_DOWN):
		_move_focus(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up") or _is_pad_press(pad, JOY_BUTTON_DPAD_UP):
		_move_focus(-1)
		get_viewport().set_input_as_handled()


static func _is_pad_press(pad: InputEventJoypadButton, button: JoyButton) -> bool:
	return pad != null and pad.pressed and not pad.is_echo() and pad.button_index == button


func _on_cancel() -> void:
	if settings_panel.visible:
		_show_main()
	else:
		resume()


func _move_focus(direction: int) -> void:
	var available: Array[Button] = []
	for button: Button in _buttons:
		if button != null and is_instance_valid(button) and button.is_visible_in_tree() \
				and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			available.append(button)
	if available.is_empty():
		return
	var current := get_viewport().gui_get_focus_owner()
	var index := -1
	if current is Button:
		index = available.find(current as Button)
	if index < 0:
		index = 0 if direction > 0 else available.size() - 1
	else:
		index = posmod(index + direction, available.size())
	available[index].grab_focus()
