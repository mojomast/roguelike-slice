class_name EssenceOrb
extends Node2D
## An elite's Essence Orb: collecting it infuses its essence straight into
## the Fusion Core. No art exists for it, so it is drawn procedurally: a
## glowing hexagon in the essence colour with its two-letter glyph, a
## pulsing outer glow and three orbiting sparkles. PickupField owns its
## movement; the animation clock here is cosmetic only.

const RADIUS := 14.0
const GLOW_RINGS := 3
const SPARKLES := 3
const SPARKLE_SPEED := 2.6
const GLYPH_SIZE := 12

var essence_id: StringName = &""
var color := Color.WHITE
var glyph := "??"

var _t := 0.0
var _hex := PackedVector2Array()
var _hex_outline := PackedVector2Array()


func _init() -> void:
	for k in 6:
		_hex.append(Vector2.from_angle(PI / 6.0 + k * TAU / 6.0) * RADIUS)
	_hex_outline = _hex.duplicate()
	_hex_outline.append(_hex[0])


func setup(p_essence: StringName) -> void:
	essence_id = p_essence
	var e := FusionLibrary.essence(p_essence)
	if e != null:
		color = e.color
		glyph = e.glyph


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	for k in GLOW_RINGS:
		var r := RADIUS * (1.35 + 0.4 * k + 0.3 * pulse)
		draw_circle(Vector2.ZERO, r, Color(color, 0.2 - 0.055 * k))
	draw_colored_polygon(_hex, Color(color * 0.4, 0.95))
	draw_polyline(_hex_outline, Color(color * (1.4 + 0.6 * pulse), 1.0), 2.5, true)
	draw_string(ThemeDB.fallback_font, Vector2(-RADIUS, GLYPH_SIZE * 0.38), glyph, HORIZONTAL_ALIGNMENT_CENTER,
		RADIUS * 2.0, GLYPH_SIZE, Color(1.6, 1.6, 1.6, 1.0))
	for k in SPARKLES:
		var a := _t * SPARKLE_SPEED + k * TAU / SPARKLES
		var at := Vector2(cos(a) * RADIUS * 1.9, sin(a) * RADIUS * 1.25)
		draw_circle(at, 2.6, Color(color * 2.2, 0.95))
		draw_circle(at, 1.2, Color(2.0, 2.0, 2.0, 1.0))
