class_name TitleScreen
extends Control
## Launch menu. A single clock drives the type impacts, SFX and control reveal.
## The cinematic runs first on boot; skip and autoplay remain independent.

const HERO_KEY := "player_ship_hero"
const HERO_SIZE := Vector2(160, 80)
const PROMPT_AT := LaunchLogo.REVEAL
## Right-hand meta column (menu_root offsets -260..-24) plus a gap, so the
## tagline cannot run into the pilot / loadout buttons.
const MENU_RESERVE := 270.0

@onready var seed_edit: LineEdit = %SeedEdit
@onready var start_button: Button = %StartButton
@onready var credits_button: Button = %CreditsButton
@onready var prompt: Label = %Prompt
@onready var title: Label = %Title
@onready var tagline: Label = %Tagline

var intro: IntroCinematic
var options_panel: RunOptionsPanel
var codex: CodexPanel
var stages_button: Button
var training_button: Button
var weapon_lab_button: Button
var how_to_button: Button
var stage_select: StageSelectScreen
var how_to: HowToPlay
var tutorial_offer: Panel
var _shell: MetaShell
var _training := false
## Seconds since the logo sequence (re)started.
var logo_t := 0.0

var _time := 0.0
var _sting := AudioStreamPlayer.new()


func _ready() -> void:
	SfxMix.ensure_bus()
	_sting.bus = SfxMix.BUS
	_sting.stream = preload("res://assets/audio/title_drop.wav")
	_sting.volume_db = -4.0
	add_child(_sting)
	visibility_changed.connect(_stop_when_hidden)
	$VBox.modulate.a = 0.0
	start_button.pressed.connect(_start)
	credits_button.pressed.connect(open_credits)
	MetaOverlay.ensure_credits_strings()
	credits_button.text = MetaShell.loc_key(MetaOverlay.CREDITS_LOC_KEY)
	seed_edit.text_submitted.connect(func(_t: String) -> void: _start())
	EventBus.state_changed.connect(func(s: String) -> void:
		var was := visible
		visible = s == "title"
		if visible and not was:
			logo_t = 0.0
			if stage_select != null:
				stage_select.close()
			_refresh_offer()
		if visible:
			_focus_start.call_deferred())
	_build_stage_select()
	_build_help()
	_build_meta_ui()
	_fit_tagline.call_deferred()
	if should_play_intro(CliArgs.from_os()):
		intro = IntroCinematic.new()
		intro.name = "IntroCinematic"
		intro.finished.connect(func() -> void:
			intro = null
			logo_t = 0.0)
		add_child(intro)


func _build_meta_ui() -> void:
	options_panel = RunOptionsPanel.new()
	options_panel.name = "RunOptions"
	add_child(options_panel)
	codex = CodexPanel.new()
	codex.name = "Codex"
	add_child(codex)
	options_panel.codex_requested.connect(func() -> void: codex.open(options_panel.profile))
	_ensure_shell()


func _ensure_shell() -> void:
	var host := get_parent()
	if host == null:
		return
	# main.tscn is still entering the tree here, and add_child fails. Wait
	# until the UI layer is ready. The call is on this title, so freeing the
	# scene before that frame never creates a shell to leak.
	if host.is_node_ready():
		_spawn_shell(host)
	else:
		_spawn_shell.call_deferred(host)


func _spawn_shell(host: Node) -> void:
	if not is_inside_tree() or not is_instance_valid(host):
		return
	var existing := host.get_node_or_null("MetaShell") as MetaShell
	if existing == null:
		existing = MetaShell.new()
		existing.name = "MetaShell"
		host.add_child(existing)
	_shell = existing
	_shell.attach_title(self)
	_shell.attach_pause_if_present()


func _exit_tree() -> void:
	# The shell lives on the UI layer, so it dies with that layer. Freeing it
	# here crashes when the layer is already removing its children.
	if _shell == null or not is_instance_valid(_shell):
		return
	_shell.release_session()
	_shell.detach_title(self)
	_shell = null


## The cinematic plays once per boot, never for the bot, film B-roll with
## --skip-intro, or headless runs (tests, CI).
static func should_play_intro(cli: Dictionary) -> bool:
	if IntroCinematic.played or bool(cli.get("autoplay", false)) or bool(cli.get("skip_intro", false)):
		return false
	return DisplayServer.get_name() != "headless"


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_fit_tagline()
		_place_offer()


## Shrinks the tagline until its ink, including the outline, ends before the
## menu column. The label stays centred.
func _focus_start() -> void:
	if is_inside_tree() and start_button.is_visible_in_tree():
		start_button.grab_focus()


func _fit_tagline() -> void:
	if tagline == null or size.x < 200.0:
		return
	var font := tagline.get_theme_font("font")
	if font == null:
		return
	var outline := float(tagline.get_theme_constant("outline_size"))
	var limit := maxf(200.0, size.x - MENU_RESERVE * 2.0 - outline * 2.0)
	var text := tagline.text
	var fs := 19
	while fs > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > limit:
		fs -= 1
	tagline.add_theme_font_size_override("font_size", fs)


func _stop_when_hidden() -> void:
	if not visible:
		_sting.stop()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if intro == null:
		if logo_t == 0.0 and DisplayServer.get_name() != "headless":
			_sting.play()
		logo_t += delta
	var reveal := smoothstep(LaunchLogo.IMPACT, PROMPT_AT, logo_t)
	prompt.modulate.a = reveal
	$VBox.modulate.a = reveal
	options_panel.modulate.a = reveal
	tutorial_offer.modulate.a = reveal
	if _shell != null and _shell.menu_root != null:
		_shell.menu_root.modulate.a = reveal
	queue_redraw()


func _build_stage_select() -> void:
	var row := $VBox/Row as HBoxContainer
	stages_button = Button.new()
	stages_button.name = "StagesButton"
	stages_button.text = "STAGES"
	stages_button.tooltip_text = "Stage select (S)"
	stages_button.pressed.connect(open_stage_select)
	row.add_child(stages_button)
	stage_select = StageSelectScreen.new()
	stage_select.name = "StageSelect"
	stage_select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_select.launch_requested.connect(_on_stage_launch)
	add_child(stage_select)


func _build_help() -> void:
	var row := HBoxContainer.new()
	row.name = "HelpRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var vbox := $VBox as VBoxContainer
	vbox.add_child(row)
	vbox.move_child(row, ($VBox/Row as Node).get_index() + 1)
	how_to_button = Button.new()
	how_to_button.name = "HowToPlayButton"
	how_to_button.text = "HOW TO PLAY"
	how_to_button.pressed.connect(open_how_to_play)
	row.add_child(how_to_button)
	training_button = Button.new()
	training_button.name = "TrainingButton"
	training_button.text = "TRAINING"
	training_button.tooltip_text = "A short run that teaches the inputs, then starts region 1"
	training_button.pressed.connect(start_training)
	row.add_child(training_button)
	weapon_lab_button = Button.new()
	weapon_lab_button.name = "WeaponLabButton"
	weapon_lab_button.text = "WEAPON LAB"
	weapon_lab_button.tooltip_text = "Freeplay: test any weapon, Fusion and Weave"
	weapon_lab_button.focus_mode = Control.FOCUS_ALL
	weapon_lab_button.pressed.connect(open_weapon_lab)
	row.add_child(weapon_lab_button)
	how_to = HowToPlay.new()
	how_to.name = "HowToPlay"
	how_to.mount_on(self)
	how_to.closed.connect(_refresh_offer)
	_build_offer()
	_refresh_offer()


func _build_offer() -> void:
	tutorial_offer = Panel.new()
	tutorial_offer.name = "TutorialOffer"
	tutorial_offer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tutorial_offer.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.1, 0.94)
	style.border_color = Color(0.45, 1.0, 1.05, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	tutorial_offer.add_theme_stylebox_override("panel", style)
	var copy := Label.new()
	copy.name = "OfferCopy"
	copy.position = Vector2(12, 8)
	copy.size = Vector2(168, 84)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	copy.text = "Optional. TRAINING teaches the inputs, then starts region 1."
	copy.add_theme_font_override("font", preload("res://assets/fonts/ChakraPetch-SemiBold.ttf"))
	copy.add_theme_font_size_override("font_size", 14)
	copy.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98))
	tutorial_offer.add_child(copy)
	var dismiss := Button.new()
	dismiss.name = "NotNowButton"
	dismiss.position = Vector2(186, 24)
	dismiss.size = Vector2(100, 48)
	dismiss.text = "NOT NOW"
	dismiss.add_theme_font_size_override("font_size", 14)
	dismiss.pressed.connect(dismiss_tutorial_offer)
	tutorial_offer.add_child(dismiss)
	add_child(tutorial_offer)
	_place_offer()


func _place_offer() -> void:
	if tutorial_offer == null:
		return
	var view_h := size.y
	if view_h < 200.0:
		view_h = 720.0
	# Keep the tutorial below the run options and above the footer.
	tutorial_offer.position = Vector2(24, view_h - 162)
	tutorial_offer.size = Vector2(300, 96)
	tutorial_offer.custom_minimum_size = Vector2(300, 96)


func _refresh_offer() -> void:
	if tutorial_offer == null:
		return
	tutorial_offer.visible = _offer_wanted()


func _offer_wanted() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var cli := CliArgs.from_os()
	if bool(cli.get("autoplay", false)):
		return false
	return not Profile.load_default().tutorial_seen


func dismiss_tutorial_offer() -> void:
	var saved := Profile.load_default()
	if not saved.read_only:
		saved.tutorial_seen = true
		saved.save()
	var rc := _run_controller()
	if rc != null and rc.profile != null:
		rc.profile.tutorial_seen = true
	if tutorial_offer != null:
		tutorial_offer.visible = false


func open_how_to_play() -> void:
	if how_to == null:
		return
	if tutorial_offer != null:
		tutorial_offer.visible = false
	if stage_select != null and stage_select.is_open():
		stage_select.close()
	var layout: PowerBarDef = preload("res://data/power_bar/classic.tres")
	var rc := _run_controller()
	if rc != null and rc.power_layout != null:
		layout = rc.power_layout
	how_to.open(layout)


func start_training() -> void:
	_training = true
	_start()


## Entry to the isolated Weapon Lab. This is not a campaign start, so it never
## touches the seed field, StageCampaign or start_requested.
func open_weapon_lab() -> void:
	if _shell != null and _shell.is_open():
		return
	if stage_select != null and stage_select.is_open():
		stage_select.close()
	if how_to != null and how_to.visible:
		how_to.close()
	if codex != null and codex.visible:
		codex.close()
	if tutorial_offer != null:
		tutorial_offer.visible = false
	_training = false
	EventBus.weapon_lab_requested.emit()


func _run_controller() -> RunController:
	var node: Node = self
	while node != null:
		var found := node.get_node_or_null("RunController") as RunController
		if found != null:
			return found
		node = node.get_parent()
	return null


func open_stage_select() -> void:
	if stage_select == null or stage_select.is_open():
		return
	if _shell != null and _shell.is_open():
		return
	if codex != null and codex.visible:
		codex.close()
	if how_to != null and how_to.visible:
		how_to.close()
	stage_select.open()
	EventBus.sound_requested.emit("ui_confirm", 1.0)


func _on_stage_launch(stage_number: int) -> void:
	_request_start(stage_number)


func _start() -> void:
	_request_start(1)


func _request_start(stage_number: int) -> void:
	if _shell != null and _shell.is_open():
		return
	if stage_select != null and stage_select.is_open():
		stage_select.close()
	var text := seed_edit.text.strip_edges()
	var seed := -1
	if _shell != null:
		seed = _shell.consume_seed_text(text, options_panel)
		if seed == MetaShell.SEED_REJECTED:
			prompt.text = MetaShell.loc_key("meta.bad_code")
			return
	elif text.is_valid_int():
		seed = int(text)
	StageCampaign.arm(stage_number)
	var rc := _run_controller()
	if rc != null:
		rc.tutorial_pending = _training
	_training = false
	if how_to != null and how_to.visible:
		how_to.close()
	EventBus.start_requested.emit(seed)


## Opens the scrolling credits page through the shell overlay.
func open_credits() -> void:
	var shell := _shell if _shell != null and is_instance_valid(_shell) else MetaShell.find_from(self)
	if shell != null and shell.overlay != null:
		shell.overlay.open_credits()


func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed or pad.is_echo() or _menu_input_blocked():
		return
	if pad.button_index == JOY_BUTTON_DPAD_DOWN:
		if not _move_title_focus(1):
			return
	elif pad.button_index == JOY_BUTTON_DPAD_UP:
		if not _move_title_focus(-1):
			return
	elif pad.button_index == JOY_BUTTON_A:
		# ui_accept is keyboard-only in this project. Activate only the new lab
		# affordance here; normal start keeps its existing Start/confirm path.
		if get_viewport().gui_get_focus_owner() != weapon_lab_button \
				or weapon_lab_button == null or not weapon_lab_button.is_visible_in_tree() \
				or weapon_lab_button.disabled or weapon_lab_button.focus_mode == Control.FOCUS_NONE:
			return
		weapon_lab_button.pressed.emit()
	else:
		# In particular, left/right remain RunOptionsPanel's pressure controls.
		return
	get_viewport().set_input_as_handled()


func _menu_input_blocked() -> bool:
	return not visible \
		or (intro != null and intro.is_visible_in_tree()) \
		or (how_to != null and how_to.visible) \
		or (stage_select != null and stage_select.is_open()) \
		or (codex != null and codex.visible) \
		or (_shell != null and _shell.is_open())


func _move_title_focus(direction: int) -> bool:
	var ordered: Array[Button] = [start_button, stages_button, how_to_button,
		training_button, weapon_lab_button, credits_button]
	var current := get_viewport().gui_get_focus_owner()
	# Seed editing and MetaShell have their own focus domains. Never trap them
	# in this local title-button list or consume their d-pad input.
	if current != null and (not (current is Button) or not ordered.has(current as Button)):
		return false
	var available: Array[Button] = []
	for button in ordered:
		if button != null and is_instance_valid(button) and button.is_visible_in_tree() \
				and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			available.append(button)
	if available.is_empty():
		return false
	var index := -1
	if current is Button:
		index = available.find(current as Button)
	if index < 0:
		index = 0 if direction > 0 else available.size() - 1
	else:
		index = posmod(index + direction, available.size())
	available[index].grab_focus()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if how_to != null and how_to.visible:
		return
	if stage_select != null and stage_select.is_open():
		return
	if _shell != null and _shell.is_open():
		return
	if StageSelectScreen.is_open_shortcut(event) and not (get_viewport().gui_get_focus_owner() is LineEdit):
		open_stage_select()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("confirm") or seed_edit.has_focus():
		return
	var owner := get_viewport().gui_get_focus_owner()
	if owner is Button and owner != start_button:
		return
	if owner is LineEdit:
		return
	if logo_t < PROMPT_AT:
		logo_t = PROMPT_AT
	else:
		_start()
	get_viewport().set_input_as_handled()


func _draw() -> void:
	if intro != null:
		return
	ReefFlyby.draw(self, _time, true)
	LaunchLogo.draw(self, logo_t)
	var reveal := smoothstep(LaunchLogo.IMPACT, PROMPT_AT, logo_t)
	if reveal <= 0.0:
		return
	var font := title.get_theme_font("font")
	for section in [[24.0, "01   RUN SETUP", LaunchLogo.ICE, 292],
			[size.x - 260, "02   PILOT DECK", LaunchLogo.ROSE, 236]]:
		var x: float = section[0]
		var tint := Color(section[2], reveal)
		draw_rect(Rect2(x, 65, 5, 20), tint)
		draw_string(font, Vector2(x + 14, 82), section[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tint)
		draw_line(Vector2(x, 96), Vector2(x + section[3], 96), Color(tint, 0.5 * reveal))
	draw_rect(Rect2(0, size.y - 48, size.x, 48), Color(0.025, 0.035, 0.08, reveal * 0.93))
