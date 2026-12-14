class_name RunOptionsPanel
extends Control
## Title-screen run options, drawn in code on the left of the title as two
## boxes that leave a gap for the tagline (and stay clear of the logo, the sun
## and the ship lane): the Pew Pressure ladder on top; the Daily Run toggle
## with today's gift and best, the best score for the selected mode and the
## Fusion Codex button below. Never takes focus, so Enter still starts the
## run. Left/Right change pressure, [ and ] cycle difficulty, D toggles daily,
## T toggles Type Pew and C opens the codex; mouse clicks work on every
## control. Emits run_options_changed on every change.

signal codex_requested

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const PANEL_RECT := Rect2(24, 118, 292, 434)
## Local boxes: the gap between them is where the title's tagline runs.
const PRESSURE_BOX := Rect2(0, 0, 292, 244)
const META_BOX := Rect2(0, 300, 292, 134)
const ROW_H := 17.0
const LADDER_Y := 60.0
const ARROW_L := Rect2(196, 8, 22, 26)
const ARROW_R := Rect2(260, 8, 22, 26)
const DAILY_ROW := Rect2(8, 302, 276, 24)
const TYPE_ROW := Rect2(8, 326, 276, 24)
const CODEX_BUTTON := Rect2(10, 408, 272, 24)
## Sits on the pressure subtitle row, clear of the pressure arrows.
const DIFF_CHIP := Rect2(156, 36, 126, 18)

var profile: Profile
var registry: UpgradeRegistry
var pressure := 0
var daily := false
var typing := false
## --pressure=N on the command line unlocks the whole ladder (testing, filming).
var unlock_override := false
var date := ""
var gift: UpgradeDef

var _time := 0.0


func _ready() -> void:
	position = PANEL_RECT.position
	size = PANEL_RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var cli := CliArgs.from_os()
	unlock_override = int(cli.pressure) >= 0
	pressure = maxi(0, int(cli.pressure))
	daily = bool(cli.daily)
	typing = bool(cli.typepew)
	if typing:
		daily = false
	if registry == null:
		registry = UpgradeRegistry.load_dir()
	if profile == null:
		profile = Profile.load_default()
	refresh()
	EventBus.state_changed.connect(func(s: String) -> void:
		if s == "title":
			setup(Profile.load_default()))
	_emit.call_deferred()


## Swaps in a profile (tests, or a fresh read on returning to the title).
func setup(p_profile: Profile) -> void:
	profile = p_profile
	refresh()
	_emit()


func refresh() -> void:
	date = RunOptions.today()
	gift = RunOptions.daily_gift(registry, date)
	pressure = mini(pressure, max_selectable())
	queue_redraw()


func max_selectable() -> int:
	if unlock_override:
		return RunOptions.MAX_PRESSURE
	return profile.max_selectable_pressure() if profile != null else 0


func is_locked(level: int) -> bool:
	return level > max_selectable()


## Selects a pressure level. Locked levels are refused (returns false).
func set_pressure(level: int) -> bool:
	if level < 0 or level > RunOptions.MAX_PRESSURE or is_locked(level):
		EventBus.sound_requested.emit("ui_move", 0.6)
		return false
	if level == pressure:
		return true
	pressure = level
	EventBus.sound_requested.emit("ui_move", 1.0 + 0.05 * level)
	_changed()
	return true


func step_pressure(direction: int) -> bool:
	return set_pressure(pressure + direction)


func toggle_daily() -> void:
	daily = not daily
	if daily:
		typing = false
	EventBus.sound_requested.emit("ui_confirm", 1.0)
	_changed()


func toggle_type_pew() -> void:
	typing = not typing
	if typing:
		daily = false
	EventBus.sound_requested.emit("ui_confirm", 1.0)
	_changed()


## Selects a difficulty and saves it. The next run reads Settings.
func set_difficulty(id: int) -> void:
	var settings := Settings.instance()
	var next := DifficultyLevel.clamp_id(id)
	if settings.difficulty == next:
		queue_redraw()
		return
	settings.difficulty = next
	settings.save()
	EventBus.sound_requested.emit("ui_move", 1.0)
	queue_redraw()


func cycle_difficulty(direction: int) -> void:
	set_difficulty(posmod(Settings.instance().difficulty + direction, DifficultyLevel.COUNT))


func open_codex() -> void:
	EventBus.sound_requested.emit("ui_confirm", 1.1)
	codex_requested.emit()


func _changed() -> void:
	_emit()
	queue_redraw()


func _emit() -> void:
	EventBus.run_options_changed.emit(pressure, daily)
	_ensure_type_pew_signal()
	EventBus.emit_signal(RunOptions.TYPE_PEW_OPTIONS_SIGNAL, typing)


func _ensure_type_pew_signal() -> void:
	if not EventBus.has_user_signal(RunOptions.TYPE_PEW_OPTIONS_SIGNAL):
		EventBus.add_user_signal(RunOptions.TYPE_PEW_OPTIONS_SIGNAL, [{"name": "enabled", "type": TYPE_BOOL}])


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	# The stage select owns arrows and brackets while it is open.
	if StageSelectScreen.is_blocking():
		return
	# Stick motion repeats while held; the d-pad and arrow keys step cleanly.
	if not is_visible_in_tree() or event is InputEventJoypadMotion or event.is_echo() or not event.is_pressed():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var handled := true
	if event.is_action_pressed("ui_left"):
		step_pressure(-1)
	elif event.is_action_pressed("ui_right"):
		step_pressure(1)
	elif _is_key(event, KEY_BRACKETLEFT):
		cycle_difficulty(-1)
	elif _is_key(event, KEY_BRACKETRIGHT):
		cycle_difficulty(1)
	elif _is_key(event, KEY_D) or _is_button(event, JOY_BUTTON_X):
		toggle_daily()
	elif _is_key(event, KEY_T):
		toggle_type_pew()
	elif _is_key(event, KEY_C) or _is_button(event, JOY_BUTTON_Y):
		open_codex()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var p := mb.position
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or ARROW_R.grow(4).has_point(p):
		step_pressure(1)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or ARROW_L.grow(4).has_point(p):
		step_pressure(-1)
	elif mb.button_index != MOUSE_BUTTON_LEFT:
		return
	elif DIFF_CHIP.has_point(p):
		cycle_difficulty(1)
	elif DAILY_ROW.has_point(p):
		toggle_daily()
	elif TYPE_ROW.has_point(p):
		toggle_type_pew()
	elif CODEX_BUTTON.has_point(p):
		open_codex()
	elif p.y >= LADDER_Y and p.y < LADDER_Y + ROW_H * RunOptions.MAX_PRESSURE:
		var level := int((p.y - LADDER_Y) / ROW_H) + 1
		set_pressure(level)
	accept_event()


## Clicks in the gap between the boxes fall through to the title.
func _has_point(point: Vector2) -> bool:
	return PRESSURE_BOX.has_point(point) or META_BOX.has_point(point)


static func _is_key(event: InputEvent, key: Key) -> bool:
	var k := event as InputEventKey
	return k != null and (k.keycode == key or k.physical_keycode == key)


static func _is_button(event: InputEvent, button: JoyButton) -> bool:
	var j := event as InputEventJoypadButton
	return j != null and j.button_index == button


func _accent() -> Color:
	var defs := RunOptions.conditions(pressure)
	if not defs.is_empty() and not daily and not typing:
		return defs[-1].color
	if daily:
		return Palette.GOLD
	return Palette.SHIELD if typing else Palette.PLAYER


## Width of the pressure subtitle before it meets the difficulty chip.
static func pressure_subtitle_width() -> float:
	return maxf(40.0, DIFF_CHIP.position.x - 18.0)


## Label, difficulty and key-hint slots inside a toggle row. The three rects
## do not overlap.
static func type_row_slots(row: Rect2) -> Dictionary:
	var key := Rect2(row.end.x - 36.0, row.position.y, 36.0, row.size.y)
	var body_left := row.position.x + 46.0
	var body_right := key.position.x - 6.0
	var body_w := maxf(0.0, body_right - body_left)
	var label_w := minf(96.0, body_w * 0.52)
	var label := Rect2(body_left, row.position.y, label_w, row.size.y)
	var diff := Rect2(label.end.x + 6.0, row.position.y, maxf(0.0, body_right - label.end.x - 6.0), row.size.y)
	return {"label": label, "difficulty": diff, "key": key}


static func fitted_font_size(font: Font, text: String, width: float, max_size: int, min_size: int) -> int:
	var size := max_size
	if font == null or width <= 0.0:
		return min_size
	while size > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


static func fitted_text(font: Font, text: String, width: float, size: int) -> String:
	if font == null or text == "" or width <= 0.0:
		return ""
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	var ellipsis := "..."
	var cut := text
	while cut.length() > 0 and font.get_string_size(cut + ellipsis, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		cut = cut.substr(0, cut.length() - 1)
	return (cut + ellipsis) if cut != "" else ""


func _draw() -> void:
	var accent := _accent()
	var pulse := 0.7 + 0.3 * sin(_time * 3.0)
	_draw_box(PRESSURE_BOX, accent, pulse)
	_draw_box(META_BOX, Palette.GOLD if daily else (Palette.SHIELD if typing else Color(0.6, 0.45, 1.0)), pulse)
	_draw_pressure(accent)
	_draw_daily()
	_draw_type_pew()
	draw_line(Vector2(10, 381), Vector2(size.x - 10, 381), Color(Palette.TEXT_DIM, 0.35), 1.0)
	_draw_best_and_codex()


func _draw_box(r: Rect2, accent: Color, pulse: float) -> void:
	draw_rect(r.grow(3), Color(accent, 0.12 * pulse), false, 6.0)
	draw_rect(r, Color(0.03, 0.04, 0.1, 0.84))
	draw_rect(r, Color(accent, 0.45 + 0.35 * pulse), false, 2.0)


func _draw_pressure(accent: Color) -> void:
	var font := ThemeDB.fallback_font
	var dim := daily or typing
	draw_string(DISPLAY_FONT, Vector2(10, 28), "PEW PRESSURE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
		Color(1.0, 0.45, 0.8, 0.5 if dim else 1.0))
	_draw_arrow(ARROW_L, -1, pressure > 0)
	_draw_arrow(ARROW_R, 1, pressure < RunOptions.MAX_PRESSURE and not is_locked(pressure + 1))
	draw_string(DISPLAY_FONT, Vector2(ARROW_L.end.x, 31), str(pressure), HORIZONTAL_ALIGNMENT_CENTER,
		ARROW_R.position.x - ARROW_L.end.x, 22, Color(accent.lightened(0.2), 0.5 if dim else 1.0))
	var bonus := RunOptions.score_bonus_percent(pressure)
	var sub := "+%d%% SCORE" % bonus if pressure > 0 else "CLASSIC RULES"
	var sub_limit := pressure_subtitle_width()
	var sub_size := fitted_font_size(DISPLAY_FONT, sub, sub_limit, 11, 8)
	var sub_text := fitted_text(DISPLAY_FONT, sub, sub_limit, sub_size)
	draw_string(DISPLAY_FONT, Vector2(10, 50), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size,
		Palette.GOLD if pressure > 0 else Palette.TEXT_DIM)
	var diff_name := DifficultyLevel.label(Settings.instance().difficulty).to_upper()
	var name_limit := DIFF_CHIP.size.x - 36.0
	var name_size := fitted_font_size(DISPLAY_FONT, diff_name, name_limit, 12, 8)
	var name_text := fitted_text(DISPLAY_FONT, diff_name, name_limit, name_size)
	draw_string(ThemeDB.fallback_font, Vector2(DIFF_CHIP.position.x, 50), "DIFF",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.TEXT_DIM)
	draw_string(DISPLAY_FONT, Vector2(DIFF_CHIP.position.x + 34, 50), name_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Palette.PLAYER)
	var defs := RunOptions.pressure_defs()
	for k in defs.size():
		var level := k + 1
		var def := defs[k]
		var y := LADDER_Y + k * ROW_H
		var active := level <= pressure and not dim
		if level == pressure:
			draw_rect(Rect2(6, y, size.x - 12, ROW_H - 1), Color(def.color, 0.18 if not dim else 0.08))
		var col := def.color if active else Color(Palette.TEXT_DIM, 0.75)
		if is_locked(level):
			col = Color(0.4, 0.4, 0.5, 0.55)
			_draw_lock(Vector2(size.x - 22, y + 3))
		draw_string(DISPLAY_FONT, Vector2(12, y + 13), str(level), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
		draw_string(DISPLAY_FONT, Vector2(30, y + 13), def.display_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
	var y2 := LADDER_Y + defs.size() * ROW_H + 14.0
	if daily or typing:
		var mode_note := "The Daily Run is always played at Pressure 0." if daily else "Type Pew is always played at Pressure 0."
		draw_string(font, Vector2(10, y2), mode_note, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 12, Palette.TEXT_DIM)
	elif pressure > 0 and pressure <= defs.size():
		draw_string(font, Vector2(10, y2), "NEW: " + defs[pressure - 1].description, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Palette.TEXT)
	else:
		draw_string(font, Vector2(10, y2), "Stack hostile conditions for more score.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Palette.TEXT_DIM)
	var top := max_selectable()
	if top < RunOptions.MAX_PRESSURE and not daily:
		var hint := "Win a run to unlock Pressure 1" if top == 0 else \
			"Win at Pressure %d to unlock %d" % [top, top + 1]
		_draw_lock(Vector2(10, y2 + 6))
		draw_string(font, Vector2(26, y2 + 17), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Palette.TEXT_DIM, 0.9))


func _draw_daily() -> void:
	var font := ThemeDB.fallback_font
	var on_col := Palette.GOLD
	var pill := Rect2(DAILY_ROW.position + Vector2(2, 5), Vector2(34, 16))
	draw_rect(pill, Color(on_col, 0.85) if daily else Color(0.12, 0.13, 0.22, 0.95))
	draw_rect(pill, Color(on_col, 0.9) if daily else Color(Palette.TEXT_DIM, 0.6), false, 1.5)
	var knob_x := pill.end.x - 9.0 if daily else pill.position.x + 9.0
	draw_circle(Vector2(knob_x, pill.get_center().y), 5.5, Palette.BG if daily else Palette.TEXT_DIM)
	var daily_slots := type_row_slots(DAILY_ROW)
	var daily_label := daily_slots["label"] as Rect2
	var daily_diff := daily_slots["difficulty"] as Rect2
	var daily_key := daily_slots["key"] as Rect2
	var daily_room := daily_label.size.x + daily_diff.size.x
	var daily_size := fitted_font_size(DISPLAY_FONT, "DAILY RUN", daily_room, 14, 10)
	draw_string(DISPLAY_FONT, Vector2(daily_label.position.x, DAILY_ROW.position.y + 19),
		fitted_text(DISPLAY_FONT, "DAILY RUN", daily_room, daily_size),
		HORIZONTAL_ALIGNMENT_LEFT, -1, daily_size, on_col if daily else Palette.TEXT)
	draw_string(DISPLAY_FONT, Vector2(daily_key.position.x, DAILY_ROW.position.y + 19), "[D]",
		HORIZONTAL_ALIGNMENT_RIGHT, daily_key.size.x, 11, Palette.TEXT_DIM)
	if typing:
		return
	var a := 1.0 if daily else 0.45
	draw_string(font, Vector2(10, 362), "%s   ·   seed %d" % [RunOptions.pretty_date(date), RunOptions.daily_seed(date)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Palette.TEXT_DIM, a))
	var gift_name := gift.display_name if gift != null else "-"
	var today_best := profile.daily_best(date) if profile != null else 0
	draw_string(font, Vector2(10, 375), "Gift: %s   ·   Best: %s" % [gift_name, str(today_best) if today_best > 0 else "-"],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Palette.TEXT, a))


func _draw_type_pew() -> void:
	var font := ThemeDB.fallback_font
	var on_col := Palette.SHIELD
	var pill := Rect2(TYPE_ROW.position + Vector2(2, 5), Vector2(34, 16))
	draw_rect(pill, Color(on_col, 0.85) if typing else Color(0.12, 0.13, 0.22, 0.95))
	draw_rect(pill, Color(on_col, 0.9) if typing else Color(Palette.TEXT_DIM, 0.6), false, 1.5)
	var knob_x := pill.end.x - 9.0 if typing else pill.position.x + 9.0
	draw_circle(Vector2(knob_x, pill.get_center().y), 5.5, Palette.BG if typing else Palette.TEXT_DIM)
	var slots := type_row_slots(TYPE_ROW)
	var label_rect := slots["label"] as Rect2
	var diff_rect := slots["difficulty"] as Rect2
	var key_rect := slots["key"] as Rect2
	var label_size := fitted_font_size(DISPLAY_FONT, "TYPE PEW", label_rect.size.x, 14, 10)
	draw_string(DISPLAY_FONT, Vector2(label_rect.position.x, TYPE_ROW.position.y + 19),
		fitted_text(DISPLAY_FONT, "TYPE PEW", label_rect.size.x, label_size),
		HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, on_col if typing else Palette.TEXT)
	draw_string(DISPLAY_FONT, Vector2(key_rect.position.x, TYPE_ROW.position.y + 19), "[T]",
		HORIZONTAL_ALIGNMENT_RIGHT, key_rect.size.x, 11, Palette.TEXT_DIM)
	var difficulty := TypingSettings.difficulty_name(Settings.instance().typing_difficulty).to_upper()
	var diff_size := fitted_font_size(DISPLAY_FONT, difficulty, diff_rect.size.x, 10, 8)
	draw_string(DISPLAY_FONT, Vector2(diff_rect.position.x, TYPE_ROW.position.y + 18),
		fitted_text(DISPLAY_FONT, difficulty, diff_rect.size.x, diff_size),
		HORIZONTAL_ALIGNMENT_LEFT, -1, diff_size, Color(on_col, 1.0 if typing else 0.45))
	if typing:
		draw_string(font, Vector2(10, 362), "%s typing   ·   words replace the waves" % difficulty,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(on_col, 0.95))


func _draw_best_and_codex() -> void:
	var mode := Profile.typing_mode_key(Settings.instance().typing_difficulty) if typing else RunOptions.mode_for(0 if daily else pressure, daily)
	var label := RunOptions.mode_label(0 if daily else pressure, daily, "", typing).to_upper()
	var best := profile.best(mode) if profile != null else 0
	var score := str(best) if best > 0 else "-"
	var score_w := DISPLAY_FONT.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 10.0
	var label_w := maxf(40.0, size.x - 24.0 - score_w)
	var best_label := "BEST · " + label
	var best_size := fitted_font_size(DISPLAY_FONT, best_label, label_w, 11, 8)
	draw_string(DISPLAY_FONT, Vector2(10, 396), fitted_text(DISPLAY_FONT, best_label, label_w, best_size),
		HORIZONTAL_ALIGNMENT_LEFT, -1, best_size, Palette.TEXT_DIM)
	draw_string(DISPLAY_FONT, Vector2(10, 396), score, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 20, 13, Palette.GOLD)
	var b := CODEX_BUTTON
	draw_rect(b, Color(0.08, 0.06, 0.18, 0.95))
	draw_rect(b, Color(0.6, 0.45, 1.0, 0.65 + 0.25 * sin(_time * 2.0)), false, 1.5)
	draw_string(DISPLAY_FONT, b.position + Vector2(10, 20), codex_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
		Color(0.8, 0.7, 1.0))
	draw_string(DISPLAY_FONT, b.position + Vector2(0, 19), "[C]", HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 10, 11,
		Palette.TEXT_DIM)


func codex_label() -> String:
	var found := profile.discovered_count() if profile != null else 0
	return "CODEX  %d/%d" % [found, FusionLibrary.recipes().size()]


func _draw_arrow(r: Rect2, dir: int, enabled: bool) -> void:
	var c := r.get_center()
	var pts := PackedVector2Array([c + Vector2(7 * dir, 0), c + Vector2(-6 * dir, -9), c + Vector2(-6 * dir, 9)])
	draw_colored_polygon(pts, Color(Palette.PLAYER, 0.95) if enabled else Color(Palette.TEXT_DIM, 0.3))


func _draw_lock(at: Vector2) -> void:
	var col := Color(0.55, 0.55, 0.7, 0.8)
	draw_arc(at + Vector2(5, 5), 3.5, PI, TAU, 8, col, 1.5)
	draw_rect(Rect2(at + Vector2(0, 5), Vector2(10, 7)), col)
