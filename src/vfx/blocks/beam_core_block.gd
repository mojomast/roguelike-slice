class_name BeamCoreBlock
extends VfxBlock
## Procedural beam from the instance origin along +X (beam_core shader).
## Continuous beams (laser) run until stop() and take their length from
## set_param(&"length"). Instant beams (rail gun) hold at full width, then
## collapse to a thin afterimage line and fade.
## Supports continuous (default), pulse, wavy and charge modes via `mode`.

const MODE_CONTINUOUS := "continuous"
const MODE_PULSE := "pulse"
const MODE_WAVY := "wavy"
const MODE_CHARGE := "charge"

const DEFAULT_LENGTH := 1400.0
const DEFAULT_WIDTH := 18.0
const DEFAULT_GROW := 0.06
const DEFAULT_HOLD := 0.06
const DEFAULT_FADE := 0.3
const DEFAULT_AFTERIMAGE_WIDTH := 3.0
const STOP_FADE_DURATION := 0.12

const PULSE_DEFAULT_SPEED := 18.0
const PULSE_DEFAULT_FREQ := 0.035
const PULSE_DEFAULT_DEPTH := 0.65

const WAVY_DEFAULT_AMP := 0.18
const WAVY_DEFAULT_FREQ := 0.02
const WAVY_DEFAULT_SPEED := 18.0

const CHARGE_DEFAULT_TIME := 0.6
const CHARGE_DEFAULT_GLOW := 1.2
const CHARGE_MIN_WIDTH_RATIO := 0.25

const KNOWN_PARAMS: Array[String] = [
	"width", "length", "instant", "hold", "fade", "afterimage_width", "grow",
	"mode",
	"pulse_speed", "pulse_freq", "pulse_depth",
	"wave_amp", "wave_freq", "wave_speed",
	"charge_time", "charge_glow",
]

@export var mode: String = MODE_CONTINUOUS

var _length := DEFAULT_LENGTH
var _width := DEFAULT_WIDTH
var _mode := MODE_CONTINUOUS
var _charge_override := -1.0
var _stopped := false
var _stop_time := 0.0
var _mat: ShaderMaterial
var _base_wave_amp: Variant = null
var _base_wave_freq: Variant = null
var _base_wave_speed: Variant = null


func _build() -> void:
	var src: Material = def.material if def.material else preload("res://assets/vfx/materials/beam_laser.tres")
	_mat = src.duplicate()
	material = _mat
	_base_wave_amp = _mat.get_shader_parameter("wave_amp")
	_base_wave_freq = _mat.get_shader_parameter("wave_freq")
	_base_wave_speed = _mat.get_shader_parameter("wave_speed")


func _start() -> void:
	_stopped = false
	_charge_override = -1.0
	_mode = String(opts.get("mode", p("mode", mode)))
	_length = maxf(1.0, float(opts.get("length", p("length", DEFAULT_LENGTH))))
	_width = float(p("width", DEFAULT_WIDTH)) * profile.beam_width_mult * intensity()
	modulate = tint()
	_apply_mode_uniforms()
	_apply()


func set_param(key: StringName, value: Variant) -> void:
	if key == &"length":
		_length = maxf(1.0, float(value))
		if _mat != null:
			_apply()
	elif key == &"width":
		_width = float(value) * profile.beam_width_mult
		if _mat != null:
			_apply()
	elif key == &"mode":
		_mode = String(value)
		_charge_override = -1.0
		if _mat != null:
			_apply_mode_uniforms()
			_apply()
	elif key == &"charge_progress":
		_charge_override = clampf(float(value), 0.0, 1.0)
		if _mat != null:
			_apply()


func _tick(_dt: float) -> void:
	_apply()


func _apply_mode_uniforms() -> void:
	# Reset mode-specific uniforms to defaults before applying the active mode.
	_mat.set_shader_parameter("pulse_speed", 0.0)
	_mat.set_shader_parameter("pulse_freq", 0.0)
	_mat.set_shader_parameter("pulse_depth", 0.0)
	_mat.set_shader_parameter("charge_glow", 0.0)
	_mat.set_shader_parameter("charge_progress", 0.0)
	_mat.set_shader_parameter("wave_amp", _base_wave_amp)
	_mat.set_shader_parameter("wave_freq", _base_wave_freq)
	_mat.set_shader_parameter("wave_speed", _base_wave_speed)

	match _mode:
		MODE_PULSE:
			_mat.set_shader_parameter("pulse_speed", float(p("pulse_speed", PULSE_DEFAULT_SPEED)))
			_mat.set_shader_parameter("pulse_freq", float(p("pulse_freq", PULSE_DEFAULT_FREQ)))
			_mat.set_shader_parameter("pulse_depth", float(p("pulse_depth", PULSE_DEFAULT_DEPTH)))
		MODE_WAVY:
			_mat.set_shader_parameter("wave_amp", float(p("wave_amp", WAVY_DEFAULT_AMP)))
			_mat.set_shader_parameter("wave_freq", float(p("wave_freq", WAVY_DEFAULT_FREQ)))
			_mat.set_shader_parameter("wave_speed", float(p("wave_speed", WAVY_DEFAULT_SPEED)))
		MODE_CHARGE:
			_mat.set_shader_parameter("charge_glow", float(p("charge_glow", CHARGE_DEFAULT_GLOW)))
			_mat.set_shader_parameter("charge_progress", _current_charge_progress())
		_:
			pass


func _current_charge_progress() -> float:
	if _charge_override >= 0.0:
		return _charge_override
	var charge_time := maxf(float(p("charge_time", CHARGE_DEFAULT_TIME)), 0.001)
	return clampf(elapsed / charge_time, 0.0, 1.0)


func _apply() -> void:
	var w := _width
	var a := 1.0
	if _mode == MODE_CHARGE:
		var cp := _current_charge_progress()
		_mat.set_shader_parameter("charge_progress", cp)
		w *= lerpf(CHARGE_MIN_WIDTH_RATIO, 1.0, cp)
	var grow := float(p("grow", DEFAULT_GROW))
	if grow > 0.0 and elapsed < grow:
		w *= elapsed / grow
	if bool(p("instant", false)):
		var hold := float(p("hold", DEFAULT_HOLD))
		var fade := float(p("fade", DEFAULT_FADE))
		if elapsed > hold:
			var t := clampf((elapsed - hold) / fade, 0.0, 1.0)
			w = lerpf(_width, float(p("afterimage_width", DEFAULT_AFTERIMAGE_WIDTH)), minf(1.0, t * 3.0))
			a = 1.0 - t
	elif _stopped:
		var t2 := clampf((elapsed - _stop_time) / STOP_FADE_DURATION, 0.0, 1.0)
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
		return elapsed >= float(p("hold", DEFAULT_HOLD)) + float(p("fade", DEFAULT_FADE))
	return _stopped and elapsed - _stop_time >= STOP_FADE_DURATION


func _draw() -> void:
	draw_texture_rect(VfxTextures.get_texture("white"), Rect2(0, -0.5, 1, 1), false)
