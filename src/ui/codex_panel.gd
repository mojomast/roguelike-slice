class_name CodexPanel
extends Control
## The Fusion Codex: a full-screen overlay on the title listing every
## FusionRecipeDef as a card. Discovered recipes show their name in colour,
## tagline and ingredient chips (plus an OVERLOAD tag for broken ones);
## undiscovered ones show "???" and grey chips, and once three recipes are
## known each mystery card reveals one ingredient as a hint. Reads only the
## Profile it is opened with. Esc, C, Enter or a click closes it.

signal closed

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const VIEW := Vector2(1280, 720)
const COLUMNS := 6
## Past 30 recipes six columns would squeeze cards below 100 px at 720p, so
## the grid widens: seven columns up to 35 recipes, eight up to 40.
const COLUMNS_MID := 7
const COLUMNS_MAX := 8
const BASE_CAPACITY := 30
const MID_CAPACITY := 35
const MARGIN := 36.0
const GAP := 10.0
const TOP := 92.0
const BOTTOM := 26.0
const CHIP := 22.0
## Discoveries needed before mystery cards reveal an ingredient.
const HINT_AFTER := 3

var profile: Profile

var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false


func open(p_profile: Profile) -> void:
	profile = p_profile
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	EventBus.sound_requested.emit("ui_move", 0.9)
	closed.emit()


func discovered_count() -> int:
	var n := 0
	for r in FusionLibrary.recipes():
		if _known(r):
			n += 1
	return n


func header_text() -> String:
	return "FUSION CODEX   %d / %d   DISCOVERED" % [discovered_count(), FusionLibrary.recipes().size()]


## Columns used for `count` cards. Thirty or fewer keep the original six so
## the common layout is untouched; larger sets widen to keep cards readable.
static func columns_for(count: int) -> int:
	if count > MID_CAPACITY:
		return COLUMNS_MAX
	if count > BASE_CAPACITY:
		return COLUMNS_MID
	return COLUMNS


## Card rectangles for `recipes` in a `view`-sized panel. `_draw` uses this
## same layout, so tests can exercise capacity without a renderer.
func card_rects(recipes: Array[FusionRecipeDef], view: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var canvas := view if view.x > 0.0 and view.y > 0.0 else VIEW
	var cols := columns_for(recipes.size())
	var rows := maxi(1, ceili(float(recipes.size()) / cols))
	var card := Vector2((canvas.x - MARGIN * 2.0 - GAP * (cols - 1)) / cols,
		(canvas.y - TOP - BOTTOM - GAP * (rows - 1)) / rows)
	for i in recipes.size():
		var col := i % cols
		var row := floori(float(i) / cols)
		out.append(Rect2(Vector2(MARGIN + col * (card.x + GAP), TOP + row * (card.y + GAP)), card))
	return out


func _known(r: FusionRecipeDef) -> bool:
	return profile != null and profile.is_discovered(r.id)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		if event.is_pressed() and not event.is_echo():
			var k := event as InputEventKey
			var key_close := k != null and (k.keycode in [KEY_ESCAPE, KEY_C, KEY_ENTER, KEY_KP_ENTER]
				or k.physical_keycode in [KEY_ESCAPE, KEY_C])
			var j := event as InputEventJoypadButton
			var pad_close := j != null and j.button_index in [JOY_BUTTON_B, JOY_BUTTON_Y, JOY_BUTTON_BACK, JOY_BUTTON_START]
			if key_close or pad_close:
				close()
		# Swallow every key while open so nothing behind the codex reacts.
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		close()
		accept_event()


func _draw() -> void:
	var view := size if size.x > 0.0 else VIEW
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.01, 0.0, 0.04, 0.93))
	var w := view.x
	draw_string(DISPLAY_FONT, Vector2(0, 50), header_text(), HORIZONTAL_ALIGNMENT_CENTER, w, 28, Color(0.8, 0.7, 1.0))
	draw_string(ThemeDB.fallback_font, Vector2(0, 74), "Fuse guns in a run to ignite recipes.   Esc / C / click to close",
		HORIZONTAL_ALIGNMENT_CENTER, w, 13, Palette.TEXT_DIM)
	var recipes := FusionLibrary.recipes()
	var rects := card_rects(recipes, view)
	var hints := discovered_count() >= HINT_AFTER
	for i in recipes.size():
		_draw_card(rects[i], recipes[i], hints)


func _draw_card(r: Rect2, recipe: FusionRecipeDef, hints: bool) -> void:
	var known := _known(recipe)
	var accent := recipe.color if known else Color(0.45, 0.45, 0.55)
	draw_rect(r, Color(0.03, 0.04, 0.1, 0.92))
	var glow := 0.55 + 0.3 * sin(_time * 3.0 + r.position.x * 0.01) if known else 0.3
	draw_rect(r, Color(accent, glow), false, 2.0 if known else 1.0)
	var inner := r.size.x - 16.0
	var title := recipe.display_name if known else "???"
	var fs := _fit(title, inner, 15)
	draw_string(DISPLAY_FONT, r.position + Vector2(8, 22), title, HORIZONTAL_ALIGNMENT_LEFT, inner, fs,
		accent.lightened(0.2) if known else Color(Palette.TEXT_DIM, 0.8))
	var tagline := recipe.tagline if known else "Undiscovered fusion."
	draw_multiline_string(ThemeDB.fallback_font, r.position + Vector2(8, 42), tagline, HORIZONTAL_ALIGNMENT_LEFT,
		inner, 11, 3, Color(Palette.TEXT, 0.85) if known else Color(Palette.TEXT_DIM, 0.6))
	var chip_y := r.end.y - CHIP - 8.0
	var x := r.position.x + 10.0
	for k in recipe.requires.size():
		var e := FusionLibrary.essence(StringName(recipe.requires[k]))
		var show := known or (hints and k == 0)
		_draw_chip(Rect2(x, chip_y, CHIP, CHIP), e if show else null)
		x += CHIP + 5.0
	if recipe.overload and known:
		var tag := Rect2(r.end.x - 74.0, chip_y + 3.0, 66.0, 16.0)
		var blink := 0.75 + 0.25 * sin(_time * 8.0)
		draw_rect(tag, Color(Palette.DANGER.lightened(0.15), 0.9 * blink))
		draw_string(DISPLAY_FONT, tag.position + Vector2(0, 12), "OVERLOAD", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 9,
			Color.WHITE)


## Largest font size up to `max_size` that fits `text` in `width`.
func _fit(text: String, width: float, max_size: int) -> int:
	var fs := max_size
	while fs > 8 and DISPLAY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## Hexagon chip like FusionHud's; null draws a grey mystery chip.
func _draw_chip(r: Rect2, e: EssenceDef) -> void:
	var c := r.get_center()
	var pts := PackedVector2Array()
	for k in 6:
		pts.append(c + Vector2.from_angle(PI / 6.0 + k * TAU / 6.0) * r.size.x * 0.56)
	var col := e.color if e != null else Color(0.4, 0.4, 0.48)
	draw_colored_polygon(pts, Color(col * 0.35, 0.9))
	pts.append(pts[0])
	draw_polyline(pts, Color(col, 1.0), 1.5, true)
	draw_string(ThemeDB.fallback_font, Vector2(r.position.x, c.y + 4.5), e.glyph if e != null else "??",
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color(col * 1.2, 1.0))
