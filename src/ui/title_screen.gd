class_name TitleScreen
extends Control
## Title sequence for Shotty Pew Pew 2: a synthwave sky (stars, striped sun,
## scrolling perspective grid), stray "pew" laser streaks, the hero ship
## sweeping past the capsule bar, and the logo, whose letters slam in one by
## one before a giant "2" crashes down with a shockwave. Plays the intro
## cinematic first on boot (skippable; off for --autoplay and --skip-intro).
## Run options (Pew Pressure, Daily Run) and the Fusion Codex live in their
## own children, built in code: RunOptionsPanel and CodexPanel.
## Everything here is cosmetic and uses its own RNG.

const HERO_KEY := "player_ship_hero"
const HERO_SIZE := Vector2(160, 80)
const LINE_1 := "SHOTTY"
const LINE_2 := "PEW PEW"
const LOGO_SIZE := 92
const TWO_SIZE := 190
const LETTER_GAP := 0.07
const LETTER_SLAM := 0.18
const TWO_AT := 1.25
const PROMPT_AT := 1.9
## Right-hand meta column (menu_root offsets -250..-12) plus a gap, so the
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
var how_to_button: Button
var stage_select: StageSelectScreen
var how_to: HowToPlay
var tutorial_offer: Panel
var _shell: MetaShell
var _training := false
## Seconds since the logo sequence (re)started.
var logo_t := 0.0

var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _stars: Array[Vector3] = []
var _streaks: Array[Vector4] = []
var _next_streak := 0.0


func _ready() -> void:
	_rng.seed = 7
	for i in 140:
		_stars.append(Vector3(_rng.randf(), _rng.randf() * 0.7, _rng.randf_range(0.5, 2.2)))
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
			start_button.grab_focus.call_deferred())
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
func _fit_tagline() -> void:
	if tagline == null or size.x < 200.0:
		return
	var font := tagline.get_theme_font("font")
	if font == null:
		return
	var outline := float(tagline.get_theme_constant("outline_size"))
	var limit := maxf(200.0, size.x - MENU_RESERVE * 2.0 - outline * 2.0)
	var text := tagline.text
	var fs := 26
	while fs > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > limit:
		fs -= 1
	tagline.add_theme_font_size_override("font_size", fs)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if intro == null:
		logo_t += delta
	var show_ui := logo_t >= PROMPT_AT
	prompt.modulate.a = (0.45 + 0.55 * absf(sin(_time * 2.5))) if show_ui else 0.0
	tagline.modulate.a = clampf((logo_t - TWO_AT - 0.3) * 2.0, 0.0, 1.0)
	options_panel.modulate.a = clampf((logo_t - TWO_AT) * 2.0, 0.0, 1.0)
	if _shell != null and _shell.menu_root != null:
		_shell.menu_root.modulate.a = options_panel.modulate.a
	_update_streaks(delta)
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
	# Sits under the options panel (ends at y=552) and above the power bar (y=662).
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


func _update_streaks(delta: float) -> void:
	_next_streak -= delta
	if _next_streak <= 0.0:
		_next_streak = _rng.randf_range(0.25, 0.8)
		# x, y, speed, hue (0 = cyan, 1 = pink)
		_streaks.append(Vector4(-200.0, _rng.randf_range(80.0, size.y * 0.66), _rng.randf_range(1400, 2400),
			float(_rng.randi() % 2)))
	var alive: Array[Vector4] = []
	for s in _streaks:
		s.x += s.z * delta
		if s.x < size.x + 300.0:
			alive.append(s)
	_streaks = alive


func _shake() -> Vector2:
	var k := 0.0
	for i in LINE_1.length() + LINE_2.length():
		var land := logo_t - (0.15 + i * LETTER_GAP + LETTER_SLAM)
		if land > 0.0 and land < 0.12:
			k = maxf(k, 3.0 * (1.0 - land / 0.12))
	var two := logo_t - TWO_AT - LETTER_SLAM
	if two > 0.0 and two < 0.45:
		k = maxf(k, 16.0 * (1.0 - two / 0.45))
	return Vector2(sin(_time * 97.0), cos(_time * 83.0)) * k


func _draw() -> void:
	_draw_sky()
	_draw_grid()
	_draw_streaks()
	_draw_bar_and_ship()
	var rect := Rect2(title.global_position - global_position, title.size)
	_draw_logo(rect.get_center() + _shake())


func _draw_sky() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.7
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([Color(0.02, 0.01, 0.07), Color(0.02, 0.01, 0.07), Color(0.32, 0.04, 0.3), Color(0.32, 0.04, 0.3)]))
	draw_rect(Rect2(0, horizon, w, h - horizon), Color(0.03, 0.0, 0.06))
	for s in _stars:
		var tw := 0.5 + 0.5 * sin(_time * s.z * 2.0 + s.x * 40.0)
		draw_rect(Rect2(s.x * w, s.y * horizon, s.z, s.z), Color(1, 1, 1, 0.25 + 0.6 * tw))
	# Striped sun sitting on the horizon; the stripes widen toward the bottom.
	var r := 150.0
	var c := Vector2(w * 0.5, horizon)
	var y := -r
	while y < 0.0:
		var depth := (y + r) / r
		var band := 4.0
		var gap := 0.0 if depth < 0.45 else lerpf(1.0, 7.0, (depth - 0.45) / 0.55)
		var phase := fmod(_time * 12.0, band + gap) if gap > 0.0 else 0.0
		var yy := y + phase
		var half := sqrt(maxf(0.0, r * r - yy * yy))
		var col := Color(1.0, 0.85, 0.25).lerp(Color(1.0, 0.2, 0.6), depth)
		draw_rect(Rect2(c.x - half, c.y + yy, half * 2.0, band), Color(col, 0.75))
		y += band + gap


func _draw_grid() -> void:
	var w := size.x
	var h := size.y
	var horizon := h * 0.7
	var col := Color(1.0, 0.2, 0.75, 0.65)
	draw_line(Vector2(0, horizon), Vector2(w, horizon), Color(1.0, 0.5, 0.9, 0.9), 2.0)
	for k in range(-14, 15):
		draw_line(Vector2(w * 0.5 + k * 18.0, horizon), Vector2(w * 0.5 + k * 190.0, h), col, 1.0, true)
	var n := 12
	for i in n:
		var z := fmod(float(i) + _time * 1.4, float(n)) / float(n)
		var yy := horizon + (h - horizon) * z * z
		draw_line(Vector2(0, yy), Vector2(w, yy), Color(col, col.a * (0.3 + z)), 1.0 + z * 2.0)


func _draw_streaks() -> void:
	for s in _streaks:
		var col := Color(0.4, 1.0, 1.0) if s.w < 0.5 else Color(1.0, 0.35, 0.8)
		draw_line(Vector2(s.x - 160.0, s.y), Vector2(s.x, s.y), Color(col, 0.25), 8.0)
		draw_line(Vector2(s.x - 120.0, s.y), Vector2(s.x, s.y), Color(col.lightened(0.5), 0.9), 2.0)


func _draw_bar_and_ship() -> void:
	var labels := ["SPEED", "MISSILE", "DOUBLE", "LASER", "OPTION", "?"]
	var box := Vector2(150, 34)
	var start := Vector2(size.x * 0.5 - box.x * 3.0 - 15.0, size.y - 52.0)
	var lit := int(_time * 2.0) % labels.size()
	var font := ThemeDB.fallback_font
	for i in labels.size():
		var r := Rect2(start + Vector2(i * (box.x + 6.0), 0), box)
		var on := i == lit
		draw_rect(r, Color(Palette.CAPSULE, 0.85) if on else Color(0.08, 0.1, 0.2, 0.9))
		draw_rect(r, Palette.glow(Palette.PLAYER, 1.2), false, 2.0)
		draw_string(font, r.position + Vector2(0, 23), labels[i], HORIZONTAL_ALIGNMENT_CENTER, box.x, 17,
			Palette.TEXT if on else Palette.TEXT_DIM)
	var ship_x := fmod(_time * 260.0, size.x + 400.0) - 200.0
	var y := size.y * 0.86 + sin(_time * 2.0) * 10.0
	if int(_time * 6.0) % 2 == 0:
		draw_line(Vector2(ship_x + 50.0, y), Vector2(ship_x + 50.0 + 90.0, y), Color(0.5, 1.0, 1.0, 0.9), 3.0)
	var hero := SkinLibrary.lookup(HERO_KEY)
	if hero.is_empty():
		PlaceholderArt.draw(self, "player_ship", Vector2(96, 48), _time, false, Color.WHITE, Vector2(ship_x, y))
	else:
		var d := SkinnedSprite.draw_size_for(hero, HERO_SIZE)
		draw_texture_rect(hero.texture, Rect2(Vector2(ship_x, y) - d * 0.5, d), false)


## Two lines of slamming letters plus the giant crooked "2". Each letter
## is drawn with a red/cyan chromatic split that settles as it lands.
func _draw_logo(center: Vector2) -> void:
	var font := title.get_theme_font("font")
	var w1 := font.get_string_size(LINE_1, HORIZONTAL_ALIGNMENT_LEFT, -1, LOGO_SIZE).x
	var w2 := font.get_string_size(LINE_2, HORIZONTAL_ALIGNMENT_LEFT, -1, LOGO_SIZE).x
	var two_w := font.get_string_size("2", HORIZONTAL_ALIGNMENT_LEFT, -1, TWO_SIZE).x
	var block_w := maxf(w1, w2 + two_w * 0.8)
	var left := center.x - block_w * 0.5
	_draw_line(font, LINE_1, Vector2(left + (block_w - w1) * 0.5 - two_w * 0.3, center.y - 18.0), 0,
		Color(1.0, 0.85, 0.3))
	_draw_line(font, LINE_2, Vector2(left, center.y + LOGO_SIZE * 0.82), LINE_1.length(), Color(0.45, 1.0, 1.0))
	_draw_two(font, Vector2(left + w2 + two_w * 0.55, center.y + LOGO_SIZE * 0.6))


func _draw_line(font: Font, text: String, origin: Vector2, index0: int, base: Color) -> void:
	var x := origin.x
	for i in text.length():
		var ch := text[i]
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, LOGO_SIZE).x
		var k := clampf((logo_t - 0.15 - (index0 + i) * LETTER_GAP) / LETTER_SLAM, 0.0, 1.0)
		if k > 0.0 and ch != " ":
			var s := lerpf(3.2, 1.0, ease(k, 0.35))
			var wave := sin(_time * 3.0 + (index0 + i) * 0.55) * 5.0 * k
			var pos := Vector2(x + cw * 0.5, origin.y + wave)
			var hue := base.lerp(Color(1.0, 0.35, 0.8), 0.5 + 0.5 * sin(_time * 1.5 + (index0 + i) * 0.4))
			_draw_glyph(font, ch, pos, s, 0.0, LOGO_SIZE, hue, k, 1.0 - k)
		x += cw


func _draw_two(font: Font, pos: Vector2) -> void:
	var k := clampf((logo_t - TWO_AT) / LETTER_SLAM, 0.0, 1.0)
	if k <= 0.0:
		return
	var s := lerpf(5.0, 1.0, ease(k, 0.3)) * (1.0 + 0.04 * sin(_time * 4.0))
	var rot := lerpf(-1.2, -0.16, ease(k, 0.3))
	var land := logo_t - TWO_AT - LETTER_SLAM
	if land > 0.0 and land < 0.6:
		var q := land / 0.6
		draw_arc(pos, 30.0 + 480.0 * q, 0.0, TAU, 64, Color(1.0, 0.4, 0.8, 1.0 - q), 8.0 * (1.0 - q) + 1.0, true)
		draw_arc(pos, 20.0 + 300.0 * q, 0.0, TAU, 64, Color(1.0, 0.95, 0.6, 1.0 - q), 4.0, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5 * (1.0 - q) * (1.0 - q)))
	_draw_glyph(font, "2", pos, s, rot, TWO_SIZE, Color(1.0, 0.3, 0.6), k, maxf(0.0, 1.0 - k) + 0.15)


## One glyph centred on `pos`: fake bloom, red/cyan split, dark outline, fill.
func _draw_glyph(font: Font, ch: String, pos: Vector2, s: float, rot: float, fs: int, col: Color, alpha: float,
		split: float) -> void:
	var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var o := Vector2(-cw * 0.5, fs * 0.36)
	draw_set_transform(pos, rot, Vector2(s, s))
	draw_string_outline(font, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(col, 0.18 * alpha))
	var d := 2.0 + 14.0 * split
	draw_string(font, o + Vector2(-d, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.1, 0.3, 0.6 * alpha))
	draw_string(font, o + Vector2(d, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.9, 1.0, 0.6 * alpha))
	draw_string_outline(font, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.04, 0.0, 0.1, alpha))
	draw_string(font, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.15), alpha))
	draw_set_transform(Vector2.ZERO)
