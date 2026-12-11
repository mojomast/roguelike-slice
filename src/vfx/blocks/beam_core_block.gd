class_name BeamCoreBlock
extends VfxBlock
## Procedural beam from the instance origin along +X (beam_core shader).
## Continuous beams (laser) run until stop() and take their length from
## set_param(&"length"). Instant beams (rail gun) hold at full width, then
## collapse to a thin afterimage line and fade.

const KNOWN_PARAMS: Array[String] = ["width", "length", "instant", "hold", "fade", "afterimage_width",
	"grow"]

var _length := 1400.0
var _width := 18.0
var _stopped := false
var _stop_time := 0.0
var _mat: ShaderMaterial


func _build() -> void:
	var src: Material = def.material if def.material else preload("res://assets/vfx/materials/beam_laser.tres")
	_mat = src.duplicate()
	material = _mat


func _start() -> void:
	_stopped = false
	_length = float(opts.get("length", p("length", 1400.0)))
	_width = float(p("width", 18.0)) * profile.beam_width_mult * intensity()
	modulate = tint()
	_apply()


func set_param(key: StringName, value: Variant) -> void:
	if key == &"length":
		_length = maxf(1.0, float(value))
	elif key == &"width":
		_width = float(value) * profile.beam_width_mult


func _tick(_dt: float) -> void:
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
	_mat.set_shader_parameter("length_px", _length)
	scale = Vector2(_length, maxf(w, 0.01))
	modulate.a = a


func _stop() -> void:
	if not _stopped:
		_stopped = true
		_stop_time = elapsed


func _finished() -> bool:
	if bool(p("instant", false)):
		return elapsed >= float(p("hold", 0.06)) + float(p("fade", 0.3))
	return _stopped and elapsed - _stop_time >= 0.12


func _draw() -> void:
	draw_texture_rect(VfxTextures.get_texture("white"), Rect2(0, -0.5, 1, 1), false)
