class_name FusionHud
extends Control
## Fusion Core readout, fed only by EventBus: a panel of essence chips
## (primary gun first, then everything fused in), the active recipe's name,
## a toast when a gun is absorbed, and a full-width ignition banner when a
## named fusion lights up (with an extra OVERLOAD stripe for broken ones).
## Built in code by Hud so main.tscn stays untouched.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const PANEL := Rect2(1018, 604, 240, 52)
const CHIP := 24.0
const IGNITE_TIME := 2.4
const TOAST_TIME := 1.4

var essences := PackedStringArray()
var absorbed := PackedStringArray()
var recipe: FusionRecipeDef

var _time := 0.0
var _ignite_t := 0.0
var _ignite: FusionRecipeDef
var _toast := ""
var _toast_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.fusion_changed.connect(_on_changed)
	EventBus.fusion_ignited.connect(func(id: StringName, _p: Vector2) -> void:
		_ignite = FusionLibrary.recipe(id)
		_ignite_t = IGNITE_TIME if _ignite != null else 0.0)
	EventBus.run_started.connect(func(_s: int) -> void:
		essences = PackedStringArray()
		absorbed = PackedStringArray()
		recipe = null
		_ignite_t = 0.0)


func _on_changed(p_essences: PackedStringArray, p_absorbed: PackedStringArray, recipe_id: StringName) -> void:
	if p_absorbed.size() > 0 and (absorbed.is_empty() or p_absorbed[-1] != absorbed[-1] or p_absorbed.size() > absorbed.size()):
		_toast = "+ %s FUSED" % p_absorbed[-1].to_upper()
		_toast_t = TOAST_TIME
	essences = p_essences
	absorbed = p_absorbed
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
			Color(Palette.GOLD, a))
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
	for i in essences.size():
		var e := FusionLibrary.essence(StringName(essences[i]))
		if e == null:
			continue
		var r := Rect2(x, y, CHIP, CHIP)
		_draw_chip(r, e, i == 0)
		x += CHIP + 4.0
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
