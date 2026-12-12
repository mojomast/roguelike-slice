class_name SpriteBeamBlock
extends VfxBlock
## Beam drawn by tiling an art set's beam segment (laser_beam_segment,
## railgun_beam_segment) from the instance origin along +X, on top of the
## procedural beam_core. Same timing params as beam_core: continuous beams
## take their length from set_param(&"length") and run until stop(); instant
## beams hold, thin out and fade. Draws nothing without the art.

const KNOWN_PARAMS: Array[String] = ["key", "width", "length", "instant", "hold", "fade", "afterimage_width",
	"grow", "color", "scroll"]

var _entry: Dictionary = {}
var _length := 1400.0
var _width := 18.0
var _w := 18.0
var _stopped := false
var _stop_time := 0.0


func _build() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = def.material if def.material else mat


func _start() -> void:
	_entry = SkinLibrary.lookup(String(p("key", "")))
	if _entry.is_empty():
		running = false
		visible = false
		return
	_stopped = false
	_length = float(opts.get("length", p("length", 1400.0)))
	_width = float(p("width", 18.0)) * profile.beam_width_mult * intensity()
	_apply()


func set_param(key: StringName, value: Variant) -> void:
	if key == &"length":
		_length = maxf(1.0, float(value))
	elif key == &"width":
		_width = float(value) * profile.beam_width_mult


func _tick(_dt: float) -> void:
	if not _entry.is_empty():
		_apply()


func _apply() -> void:
	var w := _width
	var a := 1.0
	var grow := float(p("grow", 0.06))
	if grow > 0.0 and elapsed < grow:
		w *= elapsed / grow
	if bool(p("instant", false)):
		var hold := float(p("hold", 0.06))
		var fade := float(p("fade", 0.3))
		if elapsed > hold:
			var t := clampf((elapsed - hold) / fade, 0.0, 1.0)
			w = lerpf(_width, float(p("afterimage_width", 3.0)), minf(1.0, t * 3.0))
			a = 1.0 - t
	elif _stopped:
		var t2 := clampf((elapsed - _stop_time) / 0.12, 0.0, 1.0)
		w *= 1.0 - t2
		a = 1.0 - t2
	_w = maxf(w, 0.01)
	var c := VfxBlock.color_param(p("color", Color.WHITE), Color.WHITE) * tint()
	modulate = Color(c.r, c.g, c.b, c.a * a)
	queue_redraw()


func _stop() -> void:
	if not _stopped:
		_stopped = true
		_stop_time = elapsed


func _finished() -> bool:
	if _entry.is_empty():
		return true
	if bool(p("instant", false)):
		return elapsed >= float(p("hold", 0.06)) + float(p("fade", 0.3))
	return _stopped and elapsed - _stop_time >= 0.12


func _draw() -> void:
	if _entry.is_empty():
		return
	var fs: Vector2 = _entry.frame_size
	var seg := fs.x * _w / fs.y
	var x := -fposmod(elapsed * float(p("scroll", 0.0)), seg)
	while x < _length:
		var x0 := maxf(x, 0.0)
		var x1 := minf(x + seg, _length)
		if x1 > x0:
			var u0 := (x0 - x) / seg * fs.x
			var u1 := (x1 - x) / seg * fs.x
			draw_texture_rect_region(_entry.texture, Rect2(x0, -_w * 0.5, x1 - x0, _w), Rect2(u0, 0, u1 - u0, fs.y))
		x += seg
