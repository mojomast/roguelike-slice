class_name FlipbookBlock
extends VfxBlock
## Plays an art set strip once (explosions, impacts, smoke, shockwaves): the
## frames of `key` spread over `duration`. Draws nothing when the active art
## set has no such key, so effects keep their procedural blocks as fallback.

const KNOWN_PARAMS: Array[String] = ["key", "size", "duration", "color", "blend", "scale_from", "scale_to",
	"fade", "random_rotation", "tinted"]

var _entry: Dictionary = {}
var _duration := 0.5


func _build() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX if String(p("blend", "add")) == "mix" \
		else CanvasItemMaterial.BLEND_MODE_ADD
	material = def.material if def.material else mat


func _start() -> void:
	_entry = SkinLibrary.lookup(String(p("key", "")))
	_duration = maxf(float(p("duration", 0.5)), 0.01)
	if _entry.is_empty():
		running = false
		visible = false
		return
	rotation = randf() * TAU if bool(p("random_rotation", false)) else 0.0
	_apply(0.0)


func _tick(_dt: float) -> void:
	if not _entry.is_empty():
		_apply(clampf(elapsed / _duration, 0.0, 1.0))


func _apply(t: float) -> void:
	var s := lerpf(float(p("scale_from", 1.0)), float(p("scale_to", 1.0)), t) * intensity()
	scale = Vector2(s, s)
	var c := VfxBlock.color_param(p("color", Color.WHITE), Color.WHITE)
	if bool(p("tinted", false)):
		c *= tint()
	var a := 1.0 - t * t if String(p("fade", "end")) == "end" else 1.0
	modulate = Color(c.r, c.g, c.b, c.a * a)
	queue_redraw()


## Current frame for normalized time t (0..1).
func frame_at(t: float) -> int:
	var frames: int = _entry.get("frames", 1)
	return clampi(int(t * frames), 0, frames - 1)


func _finished() -> bool:
	return _entry.is_empty() or elapsed >= _duration


func _draw() -> void:
	if _entry.is_empty():
		return
	var fs: Vector2 = _entry.frame_size
	var w := float(p("size", 64.0))
	var d := Vector2(w, w * fs.y / fs.x)
	var f := frame_at(clampf(elapsed / _duration, 0.0, 1.0))
	draw_texture_rect_region(_entry.texture, Rect2(-d * 0.5, d), Rect2(Vector2(fs.x * f, 0), fs))
