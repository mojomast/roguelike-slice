class_name MetaOverlay
extends Control
## Full-screen neon page for scores, the bestiary, seed sharing, access and
## credits. Keyboard and controller: focus starts on the page, ui_cancel / Esc
## closes.

## Credits roll authored as text in a generic Resource: metadata holds the lines.
const CREDITS_PATH := "res://data/ui/credits.tres"
const CREDITS_TEXT_META := "credits_text"
const CREDITS_LOC_KEY := "meta.credits"
const CREDITS_LABEL := "CREDITS"
## Drawable lines shown at once; the model scrolls the rest past the top.
const CREDITS_WINDOW := 14
## Shown only if the data file is missing or empty.
const CREDITS_FALLBACK := "# Shotty Pew Pew 2\nA Gradius-style roguelite shooter (formerly Capsule Drive)\n# Engine\nGodot Engine\n# Art and code\nOrbit worker bees"

var shell: MetaShell
var title_label: Label
var body: Label
var code_edit: LineEdit
var close_button: Button
var access_box: VBoxContainer
var color_option: OptionButton
var speed_slider: HSlider
var contrast_toggle: CheckButton
var clarity_toggle: CheckButton
var fire_toggle: CheckButton
var flash_toggle: CheckButton
var captions_toggle: CheckButton
var hud_toggle: CheckButton
var hints_toggle: CheckButton
var telemetry_toggle: CheckButton

var credits: CreditsModel

var _syncing := false
var _credits_active := false


## Adds the one key this page owns to the shared shell table, the same table
## every other meta.* string lives in.
static func ensure_credits_strings() -> void:
	MetaShell.strings().add_locale(StringTable.DEFAULT_LOCALE, {CREDITS_LOC_KEY: CREDITS_LABEL})


func _ready() -> void:
	ensure_credits_strings()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	title_label.add_theme_color_override("font_color", Color(0.45, 1.4, 1.6))
	box.add_child(title_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 340)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(body)
	access_box = VBoxContainer.new()
	access_box.visible = false
	access_box.add_theme_constant_override("separation", 6)
	inner.add_child(access_box)
	_build_access()
	code_edit = LineEdit.new()
	code_edit.editable = false
	code_edit.focus_mode = Control.FOCUS_ALL
	code_edit.placeholder_text = MetaShell.loc_key("meta.share")
	box.add_child(code_edit)
	close_button = Button.new()
	close_button.text = MetaShell.loc_key("meta.close")
	close_button.pressed.connect(hide_page)
	box.add_child(close_button)


func _build_access() -> void:
	CaptionLabel.install_strings()
	MetaShell.strings().add_locale(StringTable.DEFAULT_LOCALE, {
		"meta.clarity": "Combat clarity: dim scenery and friendly shots",
	})
	var color_row := HBoxContainer.new()
	var color_label := Label.new()
	color_label.text = MetaShell.loc_key("meta.colorblind")
	color_label.custom_minimum_size = Vector2(220, 0)
	color_option = OptionButton.new()
	color_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in ["meta.cb_none", "meta.cb_protan", "meta.cb_deutan", "meta.cb_tritan"]:
		color_option.add_item(MetaShell.loc_key(key))
	color_option.item_selected.connect(_on_color)
	color_row.add_child(color_label)
	color_row.add_child(color_option)
	access_box.add_child(color_row)
	var speed_row := HBoxContainer.new()
	var speed_label := Label.new()
	speed_label.text = MetaShell.loc_key("meta.speed")
	speed_label.custom_minimum_size = Vector2(220, 0)
	speed_slider = HSlider.new()
	speed_slider.min_value = AccessibilityOptions.GAME_SPEED_MIN
	speed_slider.max_value = AccessibilityOptions.GAME_SPEED_MAX
	speed_slider.step = 0.05
	speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_slider.value_changed.connect(_on_speed)
	speed_row.add_child(speed_label)
	speed_row.add_child(speed_slider)
	access_box.add_child(speed_row)
	contrast_toggle = _check("meta.contrast", _on_contrast)
	clarity_toggle = _check("meta.clarity", _on_clarity)
	fire_toggle = _check("meta.fire_toggle", _on_fire)
	flash_toggle = _check("meta.flash", _on_flash)
	captions_toggle = _check("meta.captions", _on_captions)
	hud_toggle = _check("meta.large_hud", _on_hud)
	hints_toggle = _check("meta.hints", _on_hints)
	telemetry_toggle = _check("meta.telemetry", _on_telemetry)


func _check(key: String, handler: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = MetaShell.loc_key(key)
	toggle.toggled.connect(handler)
	access_box.add_child(toggle)
	return toggle


func open_scores() -> void:
	_show(MetaShell.loc_key("meta.scores"), scores_body(), "", false)


func open_bestiary() -> void:
	if shell != null:
		shell.flush_bestiary()
	_show(MetaShell.loc_key("meta.bestiary"), bestiary_body(), "", false)


func open_seed(code: String) -> void:
	_show(MetaShell.loc_key("meta.seed"), seed_body(), code, false)


func open_access() -> void:
	_sync_access()
	_show(MetaShell.loc_key("meta.access"), "", "", true)
	color_option.grab_focus.call_deferred()


## Credits are a scrolling page driven by CreditsModel. The authored text lives
## in CREDITS_PATH so no credit names are baked into code.
func open_credits() -> void:
	ensure_credits_strings()
	credits = CreditsModel.new()
	credits.parse(credits_text())
	_show(MetaShell.loc_key(CREDITS_LOC_KEY), "", "", false)
	_credits_active = true
	_refresh_credits()


func credits_text() -> String:
	if ResourceLoader.exists(CREDITS_PATH):
		var resource := load(CREDITS_PATH) as Resource
		if resource != null:
			var text := String(resource.get_meta(CREDITS_TEXT_META, ""))
			if not text.strip_edges().is_empty():
				return text
	return CREDITS_FALLBACK


func _refresh_credits() -> void:
	if credits == null:
		body.text = ""
		return
	var lines := PackedStringArray()
	for row in credits.visible_lines(CREDITS_WINDOW):
		lines.append(String(row.get("text", "")))
	body.text = "\n".join(lines)


func _process(delta: float) -> void:
	if not visible or not _credits_active or credits == null or credits.is_finished():
		return
	credits.tick(delta)
	_refresh_credits()


func hide_page() -> void:
	visible = false
	if shell != null and shell.title_screen != null and shell.title_screen.visible:
		shell.title_screen.start_button.grab_focus.call_deferred()


func _show(title: String, text: String, code: String, access: bool) -> void:
	_credits_active = false
	title_label.text = title
	body.text = text
	body.visible = not access
	access_box.visible = access
	code_edit.visible = code != ""
	code_edit.text = code
	visible = true
	if code != "":
		code_edit.grab_focus.call_deferred()
		code_edit.select_all.call_deferred()
	elif not access:
		close_button.grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		hide_page()
		get_viewport().set_input_as_handled()


func scores_body() -> String:
	if shell == null:
		return ""
	var lines: PackedStringArray = []
	var summary := shell.history.summary(0)
	lines.append(MetaShell.loc_key("meta.summary", {
		"best": RunStatsModel.format_score(int(summary.get("best_score", 0))),
		"runs": int(summary.get("runs", 0)),
		"rate": RunStatsModel.format_percent(float(summary.get("win_rate", 0.0))),
	}))
	lines.append(MetaShell.loc_key("meta.board"))
	var modes: Dictionary = {}
	for record_v in shell.history.records():
		if record_v is Dictionary:
			var record: Dictionary = record_v
			modes[String(record.get("mode", "normal"))] = true
	if modes.is_empty():
		modes["normal"] = true
	var any := false
	for mode_v in modes.keys():
		var mode := String(mode_v)
		var rows: Array = shell.leaderboard.top(mode, LocalLeaderboard.MAX_ENTRIES)
		if rows.is_empty():
			continue
		any = true
		lines.append(mode)
		var rank := 1
		for row_v in rows:
			if not (row_v is Dictionary):
				continue
			var row: Dictionary = row_v
			lines.append("%d  %s  %s" % [
				rank,
				String(row.get("name", LocalLeaderboard.DEFAULT_NAME)),
				RunStatsModel.format_score(int(row.get("score", 0))),
			])
			rank += 1
	if not any:
		lines.append(MetaShell.loc_key("meta.empty_scores"))
	lines.append(MetaShell.loc_key("meta.recent"))
	var recent: Array = RunStatsModel.history_rows(shell.history.records(), 5)
	if recent.is_empty():
		lines.append(MetaShell.loc_key("meta.empty_scores"))
	for recent_v in recent:
		if recent_v is Dictionary:
			var recent_row: Dictionary = recent_v
			lines.append("%s  %s  %s" % [
				String(recent_row.get("title", "")),
				String(recent_row.get("score", "")),
				String(recent_row.get("result", "")),
			])
	return "\n".join(lines)


func bestiary_body() -> String:
	if shell == null:
		return ""
	var lines: PackedStringArray = []
	var total := shell.enemy_total()
	lines.append(MetaShell.loc_key("meta.bestiary_count", {
		"seen": shell.bestiary.discovered_count(),
		"total": total,
	}))
	var rows: Array = shell.bestiary.entries()
	if rows.is_empty():
		lines.append(MetaShell.loc_key("meta.empty_bestiary"))
	for row_v in rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		var id := String(row.get("id", ""))
		var sector := int(row.get("sector", -1))
		var sector_text := "?" if sector < 0 else str(sector + 1)
		lines.append("%s  %s  x%d" % [
			shell.enemy_label(id),
			MetaShell.loc_key("meta.sector_short", {"n": sector_text}),
			int(row.get("kills", 0)),
		])
	return "\n".join(lines)


func seed_body() -> String:
	if shell == null:
		return ""
	var info := shell.weekly_info()
	var featured := PackedStringArray()
	var raw: Variant = info.get("featured", [])
	if raw is PackedStringArray:
		featured = raw
	elif raw is Array:
		for item in raw:
			featured.append(String(item))
	var date := "%04d-%02d-%02d" % [int(info.get("year", 0)), int(info.get("month", 0)), int(info.get("day", 0))]
	return "\n".join(PackedStringArray([
		MetaShell.loc_key("meta.seed_help"),
		MetaShell.loc_key("meta.daily_line", {"seed": int(info.get("daily_seed", 0)), "date": date}),
		MetaShell.loc_key("meta.weekly_line", {"week": String(info.get("week", "")), "seed": int(info.get("weekly_seed", 0))}),
		MetaShell.loc_key("meta.featured", {"ids": ", ".join(featured)}),
	]))


func _sync_access() -> void:
	if shell == null:
		return
	_syncing = true
	color_option.select(shell.access.colorblind_mode)
	speed_slider.value = shell.access.game_speed
	contrast_toggle.button_pressed = shell.access.high_contrast_bullets
	clarity_toggle.button_pressed = shell.access.combat_clarity
	fire_toggle.button_pressed = shell.access.hold_to_fire_toggle
	flash_toggle.button_pressed = shell.access.flash_reduction
	captions_toggle.button_pressed = shell.access.captions
	hud_toggle.button_pressed = shell.access.large_hud
	hints_toggle.button_pressed = shell.hints.enabled
	telemetry_toggle.button_pressed = shell.telemetry_opt_in
	_syncing = false


func _on_color(index: int) -> void:
	if _syncing or shell == null:
		return
	shell.access.colorblind_mode = index


func _on_speed(value: float) -> void:
	if _syncing or shell == null:
		return
	shell.access.game_speed = value


func _on_contrast(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.access.high_contrast_bullets = on


func _on_clarity(on: bool) -> void:
	if not _syncing and shell != null:
		shell.access.combat_clarity = on


func _on_fire(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.access.hold_to_fire_toggle = on


func _on_flash(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.access.flash_reduction = on


func _on_captions(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.access.captions = on


func _on_hud(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.access.large_hud = on


func _on_hints(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.hints.enabled = on
	shell.save_hints()


func _on_telemetry(on: bool) -> void:
	if _syncing or shell == null:
		return
	shell.set_telemetry(on)
