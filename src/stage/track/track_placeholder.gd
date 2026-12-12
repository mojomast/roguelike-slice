class_name TrackPlaceholder
extends RefCounted
## Generated stand-ins for track art that hasn't been rendered yet: a
## gradient or silhouette band in the segment's palette, captioned
## "PLACEHOLDER <segment> / <layer>" so a fly-through shows exactly which
## files are missing. Deterministic per segment and layer.

const CAPTION_EVERY := 900.0
## Caption height (screen y) per layer, clear of the HUD bands.
const CAPTION_Y := {&"sky": 92.0, &"far": 168.0, &"mid": 268.0, &"near": 610.0, &"front": 640.0}


static func font() -> Font:
	return ThemeDB.fallback_font


static func caption(seg: SegmentDef, layer: StringName, extra: String = "") -> String:
	var s := "PLACEHOLDER  %s / %s" % [seg.id, layer]
	return s + ("  " + extra if extra != "" else "")


## Draws a placeholder band for one STRIP chunk of `width` x 720 in local
## coordinates.
static func draw_strip(ci: CanvasItem, seg: SegmentDef, layer: SegmentLayerDef, width: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(seg.id) + String(layer.name))
	match layer.name:
		&"sky":
			draw_sky(ci, seg, Rect2(0, -48, width, 816), rng)
		&"far":
			_draw_ridge(ci, width, 470.0, 90.0, seg.sky_bottom.lerp(seg.silhouette, 0.35), seg.accent, rng)
		&"mid":
			_draw_blocks(ci, width, Vector2(340, 500), Vector2(60, 150), seg.silhouette.lerp(seg.sky_bottom, 0.3),
				seg.accent, rng, true)
		&"near":
			_draw_blocks(ci, width, Vector2(570, 630), Vector2(90, 220), seg.silhouette.darkened(0.25), seg.accent, rng,
				false)
		_:
			ci.draw_rect(Rect2(0, 0, width, 26), Color(seg.silhouette.darkened(0.5), 0.9))
			ci.draw_rect(Rect2(0, 694, width, 26), Color(seg.silhouette.darkened(0.5), 0.9))
	var y: float = CAPTION_Y.get(layer.name, 330.0)
	var text := caption(seg, layer.name, "x%.2f" % layer.factor)
	var x := 24.0
	while x < width - 120.0:
		ci.draw_string(font(), Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(seg.accent, 0.75))
		x += CAPTION_EVERY


static func draw_sky(ci: CanvasItem, seg: SegmentDef, rect: Rect2, rng: RandomNumberGenerator) -> void:
	draw_gradient(ci, rect, seg.sky_top, seg.sky_bottom, 1.0)
	for i in int(rect.size.x / 24.0):
		var p := Vector2(rect.position.x + rng.randf() * rect.size.x, rng.randf_range(60, 420))
		ci.draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.15, 0.5)))


## Vertical gradient that reaches `bottom` at the horizon (y 520) and holds it.
static func draw_gradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, alpha: float) -> void:
	var t := Color(top, top.a * alpha)
	var b := Color(bottom, bottom.a * alpha)
	var mid := minf(520.0, rect.end.y)
	ci.draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, mid),
		Vector2(rect.position.x, mid)]), PackedColorArray([t, t, b, b]))
	ci.draw_rect(Rect2(rect.position.x, mid, rect.size.x, rect.end.y - mid), b)


static func _draw_ridge(ci: CanvasItem, width: float, base: float, amp: float, color: Color, accent: Color,
		rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	var phase := rng.randf() * TAU
	var x := 0.0
	while x <= width + 40.0:
		var y := base - absf(sin(x * 0.006 + phase)) * amp - sin(x * 0.017 + phase * 2.0) * amp * 0.3
		pts.append(Vector2(minf(x, width), y))
		x += 40.0
	var edge := pts.duplicate()
	pts.append(Vector2(width, 768))
	pts.append(Vector2(0, 768))
	ci.draw_colored_polygon(pts, color)
	ci.draw_polyline(edge, Color(accent, 0.35), 2.0)


static func _draw_blocks(ci: CanvasItem, width: float, top: Vector2, wide: Vector2, color: Color, accent: Color,
		rng: RandomNumberGenerator, windows: bool) -> void:
	var x := -rng.randf() * wide.x
	while x < width:
		var w := rng.randf_range(wide.x, wide.y)
		var y := rng.randf_range(top.x, top.y)
		var r := Rect2(x, y, w - 8.0, 768.0 - y)
		ci.draw_rect(r, color)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(accent, 0.45))
		if windows:
			var wy := y + 16.0
			while wy < 640.0:
				ci.draw_rect(Rect2(x + 10.0, wy, w - 28.0, 3), Color(accent, 0.12))
				wy += 22.0
		x += w
