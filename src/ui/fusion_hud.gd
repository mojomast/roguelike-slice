class_name FusionHud
extends Control
## Fusion Core readout, fed only by EventBus: a panel of essence chips
## (primary gun first, then everything fused in), the active recipe's name,
## a toast when a gun is absorbed, and a full-width ignition banner when a
## named fusion lights up (with an extra OVERLOAD stripe for broken ones).
## Essences infused by elite Essence Orbs get diamond-framed chips after the
## absorbed ones and their own toast; a first-ever ignition (Profile's
## fusion_discovered) adds a gold NEW FUSION DISCOVERED line to the banner.
## Built in code by Hud so main.tscn stays untouched.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const PANEL := Rect2(1018, 604, 240, 52)
const CHIP := 24.0
const IGNITE_TIME := 2.4
const TOAST_TIME := 1.4
const CHIP_GAP := 4.0
const DISCOVERED_TEXT := "NEW FUSION DISCOVERED"

var essences := PackedStringArray()
var absorbed := PackedStringArray()
var recipe: FusionRecipeDef
## Essence ids infused into the core, oldest first (they sit right after the
## absorbed guns' essences in `essences`).
var infused := PackedStringArray()
## The banner's recipe was ignited for the first time ever.
var discovered := false

var _time := 0.0
var _ignite_t := 0.0
var _ignite: FusionRecipeDef
var _toast := ""
var _toast_t := 0.0
var _toast_color := Palette.GOLD


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.fusion_changed.connect(_on_changed)
	EventBus.fusion_ignited.connect(func(id: StringName, _p: Vector2) -> void:
		_show_banner(id, false))
	EventBus.fusion_discovered.connect(func(id: StringName) -> void:
		_show_banner(id, true))
	EventBus.essence_infused.connect(_on_infused)
	EventBus.run_started.connect(func(_s: int) -> void:
		essences = PackedStringArray()
		absorbed = PackedStringArray()
		infused = PackedStringArray()
		recipe = null
		discovered = false
		_ignite_t = 0.0)


## Discovery follows the ignition of the same recipe, so it only adds the
## gold line to the banner already on screen (or raises it if it is not).
func _show_banner(id: StringName, is_discovery: bool) -> void:
	if is_discovery and _ignite != null and _ignite.id == id and _ignite_t > 0.0:
		discovered = true
		return
	_ignite = FusionLibrary.recipe(id)
	_ignite_t = IGNITE_TIME if _ignite != null else 0.0
	discovered = is_discovery


func _on_infused(essence_id: StringName, _at: Vector2) -> void:
	infused.append(String(essence_id))
	while infused.size() > FusionCore.MAX_INFUSED:
		infused.remove_at(0)
	var e := FusionLibrary.essence(essence_id)
	_toast = "+ %s ESSENCE INFUSED" % (e.display_name if e != null else String(essence_id)).to_upper()
	_toast_color = e.color if e != null else Palette.GOLD
	_toast_t = TOAST_TIME


func _on_changed(p_essences: PackedStringArray, p_absorbed: PackedStringArray, recipe_id: StringName) -> void:
	if p_absorbed.size() > 0 and (absorbed.is_empty() or p_absorbed[-1] != absorbed[-1] or p_absorbed.size() > absorbed.size()):
		_toast = "+ %s FUSED" % p_absorbed[-1].to_upper()
		_toast_color = Palette.GOLD
		_toast_t = TOAST_TIME
	essences = p_essences
	absorbed = p_absorbed
	# Infused essences follow the absorbed ones; keep only the tracked ones
	# the core still reports (death empties it, newer infusions push out).
	var start := 1 + absorbed.size()
	var keep := 0
	while keep < infused.size() and start + keep < essences.size() and essences[start + keep] == infused[keep]:
		keep += 1
	if keep < infused.size():
		infused = infused.slice(0, keep)
	recipe = FusionLibrary.recipe(recipe_id) if recipe_id != &"" else null


func _process(delta: float) -> void:
	_time += delta
	_ignite_t = maxf(0.0, _ignite_t - delta)
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _draw() -> void:
	if essences.is_empty():
		return
	_draw_panel()
	if _toast_t > 0.0:
		var a := minf(1.0, _toast_t * 3.0)
		var y := PANEL.position.y - 10.0 - (TOAST_TIME - _toast_t) * 14.0
		draw_string(DISPLAY_FONT, Vector2(PANEL.position.x, y), _toast, HORIZONTAL_ALIGNMENT_RIGHT, PANEL.size.x, 14,
			Color(_toast_color.lightened(0.25), a))
	if _ignite_t > 0.0 and _ignite != null:
		_draw_ignite()


func _draw_panel() -> void:
	var accent := recipe.color if recipe != null else Palette.PLAYER
	var pulse := 0.6 + 0.4 * sin(_time * (9.0 if recipe != null and recipe.overload else 4.0))
	draw_rect(PANEL, Color(0.03, 0.04, 0.1, 0.82))
	draw_rect(PANEL, Color(accent, 0.45 + 0.4 * pulse if recipe != null else 0.45), false, 2.0)
	var font := ThemeDB.fallback_font
	var title := recipe.display_name if recipe != null else "FUSION CORE"
	draw_string(DISPLAY_FONT, PANEL.position + Vector2(8, 15), title, HORIZONTAL_ALIGNMENT_LEFT, PANEL.size.x - 16, 12,
		accent if recipe != null else Palette.TEXT_DIM)
	var x := PANEL.position.x + 8.0
	var y := PANEL.position.y + 21.0
	# Squeeze the chips together when a big core would overflow the panel.
	var step := minf(CHIP + CHIP_GAP, (PANEL.size.x - 26.0 - CHIP) / maxf(1.0, essences.size() - 1.0))
	var infused_from := 1 + absorbed.size()
	for i in essences.size():
		var e := FusionLibrary.essence(StringName(essences[i]))
		if e == null:
			continue
		var r := Rect2(x, y, CHIP, CHIP)
		_draw_chip(r, e, i == 0)
		if i >= infused_from and i < infused_from + infused.size():
			_draw_infused_frame(r, e)
		x += step
		if i == 0:
			draw_string(font, Vector2(x - 1.0, y + 17.0), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEXT_DIM)
			x += 10.0
	if essences.size() < 2:
		draw_string(font, Vector2(x + 2.0, y + 16.0), "buy past a gun to fuse it", HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			Color(Palette.TEXT_DIM, 0.8))


## A hexagon chip in the essence colour with its two-letter glyph. The
## primary gun's chip is solid; fused chips glow.
func _draw_chip(r: Rect2, e: EssenceDef, primary: bool) -> void:
	var c := r.get_center()
	var pts := PackedVector2Array()
	for k in 6:
		pts.append(c + Vector2.from_angle(PI / 6.0 + k * TAU / 6.0) * r.size.x * 0.56)
	var glow := 0.75 + 0.25 * sin(_time * 6.0 + r.position.x * 0.05)
	draw_colored_polygon(pts, Color(e.color, 0.95) if primary else Color(e.color * 0.35, 0.9))
	pts.append(pts[0])
	draw_polyline(pts, Color(e.color * (1.0 if primary else glow * 1.4), 1.0), 2.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(r.position.x, c.y + 4.5), e.glyph, HORIZONTAL_ALIGNMENT_CENTER,
		r.size.x, 12, Palette.BG if primary else Color(e.color * 1.2, 1.0))


## A rotating diamond frame and a twinkling sparkle mark an infused essence.
func _draw_infused_frame(r: Rect2, e: EssenceDef) -> void:
	var c := r.get_center()
	var half := r.size.x * 0.66
	var spin := _time * 1.5
	var pts := PackedVector2Array()
	for k in 5:
		pts.append(c + Vector2.from_angle(spin + k * TAU / 4.0) * half)
	var twinkle := 0.5 + 0.5 * sin(_time * 7.0 + r.position.x)
	draw_polyline(pts, Color(e.color.lightened(0.4) * 1.3, 0.55 + 0.45 * twinkle), 1.5, true)
	_draw_star(c + Vector2(half * 0.62, -half * 0.62), 2.5 + 2.5 * twinkle, Color(1.8, 1.7, 1.2, 1.0))


## A four-point sparkle (the HUD fonts have no star glyph).
func _draw_star(at: Vector2, size_px: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 8:
		pts.append(at + Vector2.from_angle(k * TAU / 8.0 - PI / 2.0) * (size_px if k % 2 == 0 else size_px * 0.3))
	draw_colored_polygon(pts, col)


## The ignition banner: the recipe name slams in with a chromatic split,
## a scan stripe, and an OVERLOAD warning bar for broken recipes.
func _draw_ignite() -> void:
	var t := IGNITE_TIME - _ignite_t
	var a := minf(1.0, _ignite_t * 2.5)
	var slam := 1.0 + 1.6 * pow(maxf(0.0, 1.0 - t * 5.0), 2.0)
	var w := size.x
	var cy := 176.0
	var stripe_w := w * clampf(t * 4.0, 0.0, 1.0)
	draw_rect(Rect2((w - stripe_w) * 0.5, cy - 44.0, stripe_w, 86.0), Color(0.02, 0.02, 0.06, 0.55 * a))
	var col := _ignite.color
	if discovered:
		_draw_discovered(w, cy - 54.0, a, t)
	draw_string(DISPLAY_FONT, Vector2(0, cy - 28.0), "FUSION IGNITED", HORIZONTAL_ALIGNMENT_CENTER, w, 14,
		Color(Palette.TEXT_DIM, a))
	draw_set_transform(Vector2(w * 0.5, cy + 14.0), 0.0, Vector2(slam, slam))
	var label := _ignite.display_name
	var shift := 3.0 + 6.0 * maxf(0.0, 1.0 - t * 3.0)
	draw_string(DISPLAY_FONT, Vector2(-w * 0.5 - shift, 0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 46,
		Color(1.0, 0.15, 0.35, 0.55 * a))
	draw_string(DISPLAY_FONT, Vector2(-w * 0.5 + shift, 0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 46,
		Color(0.2, 0.9, 1.0, 0.55 * a))
	draw_string(DISPLAY_FONT, Vector2(-w * 0.5, 0), label, HORIZONTAL_ALIGNMENT_CENTER, w, 46, Color(col.lightened(0.35), a))
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeDB.fallback_font, Vector2(0, cy + 36.0), _ignite.tagline, HORIZONTAL_ALIGNMENT_CENTER, w, 17,
		Color(Palette.TEXT, a * 0.9))
	if _ignite.overload:
		var blink := 1.0 if int(t * 8.0) % 2 == 0 else 0.55
		var bar := Rect2(w * 0.5 - 210.0, cy + 48.0, 420.0, 22.0)
		draw_rect(bar, Color(Palette.DANGER, 0.85 * a * blink))
		draw_string(DISPLAY_FONT, bar.position + Vector2(0, 17), "OVERLOAD  //  BROKEN COMBO", HORIZONTAL_ALIGNMENT_CENTER,
			bar.size.x, 15, Color(Palette.BG, a))


## The gold first-discovery line above the banner, framed by sparkles.
func _draw_discovered(w: float, y: float, a: float, t: float) -> void:
	var blink := 0.75 + 0.25 * sin(t * 14.0)
	var gold := Color(Palette.GOLD.lightened(0.2), a * blink)
	draw_rect(Rect2(w * 0.5 - 200.0, y - 17.0, 400.0, 24.0), Color(0.12, 0.08, 0.0, 0.6 * a))
	draw_string(DISPLAY_FONT, Vector2(0, y), DISCOVERED_TEXT, HORIZONTAL_ALIGNMENT_CENTER, w, 16, gold)
	var half := DISPLAY_FONT.get_string_size(DISCOVERED_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5
	var star := 6.0 + 2.0 * sin(t * 9.0)
	_draw_star(Vector2(w * 0.5 - half - 16.0, y - 6.0), star, gold)
	_draw_star(Vector2(w * 0.5 + half + 16.0, y - 6.0), star, gold)
