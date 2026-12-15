class_name HeartbeatPulse
extends CanvasLayer
## VFX-L3: a cosmetic heartbeat screen pulse for the blood level. A full-screen
## ColorRect runs `heartbeat_pulse.gdshader` to add a soft dark-red edge throb
## in a lub-dub rhythm.
##
## Gating matches every other gore layer: invisible while
## `GoreSystem.active()` is false, and peak strength scales with
## `GoreSystem.scale()`. `Settings.reduced_motion()` flattens the rhythm to a
## static faint tint. It listens only to EventBus signals and never changes
## gameplay state.
##
## BPM is ~70 at rest and rises toward ~140 as `boss_health_changed` falls
## during a boss fight; `boss_defeated` and `level_changed` return it to rest.
## Not wired into any scene: the Gore node adds it.

const BLOOD_ROLE := &"blood"
const BLOOD_BASE := Color(0.3, 0.02, 0.025, 1.0)

## Lub-dub tempo. Resting rate and the boss-fight ceiling, in beats per minute.
const BASE_BPM := 70.0
const MAX_BPM := 140.0

## Peak envelope alpha at full gore intensity (scale() == 1.0).
const BASE_STRENGTH := 0.4
## Fraction of BASE_STRENGTH kept as a flat tint under reduced motion.
const REDUCED_TINT_FRACTION := 0.3
## Shader-side shimmer amount; zero under reduced motion.
const PULSE_AMPLITUDE := 0.25

## Two thumps per cycle: a softer "lub" then a stronger "dub".
const LUB_CENTER := 0.12
const DUB_CENTER := 0.30
const LUB_GAIN := 0.75
const DUB_GAIN := 1.0
const BEAT_WIDTH := 0.07

## Just under the gore vignette (layer 9) and HUD (layer 10).
const LAYER := 8

var _phase := 0.0
var _beats := 0.0
var _boss_active := false
var _boss_health := 1.0

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = LAYER
	_rect = ColorRect.new()
	_rect.name = "HeartbeatPulseRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://src/vfx/gore/shaders/heartbeat_pulse.gdshader")
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.level_changed.connect(_on_level_changed)
	_apply()


func _process(delta: float) -> void:
	advance(delta)


## Current tempo in beats per minute.
func bpm() -> float:
	if not _boss_active:
		return BASE_BPM
	return lerpf(BASE_BPM, MAX_BPM, clampf(1.0 - _boss_health, 0.0, 1.0))


## Seconds per beat.
func beat_period() -> float:
	return 60.0 / bpm()


## Monotonic beat count, used by tests to compare tempo over the same span.
func beats() -> float:
	return _beats


## Current screen tint alpha, 0..1. Always 0 while the gore gate is closed.
func intensity() -> float:
	if not GoreSystem.active():
		return 0.0
	var peak := BASE_STRENGTH * GoreSystem.scale()
	if GoreSystem.steady_presentation():
		return peak * REDUCED_TINT_FRACTION
	return clampf(peak * _envelope(), 0.0, 1.0)


## Normal runs pulse; reduced motion keeps a flat tint.
func pulse_amplitude() -> float:
	return 0.0 if GoreSystem.steady_presentation() else PULSE_AMPLITUDE


## True while the full-screen rect is drawn.
func is_showing() -> bool:
	return _rect != null and _rect.visible


func advance(dt: float) -> void:
	if not GoreSystem.active():
		_phase = 0.0
		_apply()
		return
	var step := maxf(dt, 0.0)
	_beats += step * bpm() / 60.0
	_phase = fposmod(_phase + step * bpm() / 60.0, 1.0)
	_apply()


func reset() -> void:
	_phase = 0.0
	_beats = 0.0
	_boss_active = false
	_boss_health = 1.0
	_apply()


## Envelope in 0..1: a lub-dub pair with a quiet rest of the cycle.
func _envelope() -> float:
	return maxf(LUB_GAIN * _bump(LUB_CENTER), DUB_GAIN * _bump(DUB_CENTER))


func _bump(center: float) -> float:
	var d := absf(_phase - center)
	d = minf(d, 1.0 - d)
	var k := d / BEAT_WIDTH
	return exp(-k * k)


func _blood_color() -> Color:
	return VfxTintProfile.resolve_color_for(GoreSystem.active_tint(), BLOOD_ROLE, BLOOD_BASE)


func _apply() -> void:
	if _rect == null or _mat == null:
		return
	var level := intensity()
	_rect.visible = level > 0.001
	_mat.set_shader_parameter("strength", level)
	_mat.set_shader_parameter("pulse", pulse_amplitude())
	_mat.set_shader_parameter("blood_color", _blood_color())


func _on_boss_spawned(_boss_name: String) -> void:
	_boss_active = true
	_boss_health = 1.0
	_phase = 0.0


func _on_boss_health_changed(fraction: float) -> void:
	if not _boss_active:
		return
	_boss_health = clampf(fraction, 0.0, 1.0)


func _on_boss_defeated(_boss_name: String, _position: Vector2) -> void:
	_boss_active = false
	_boss_health = 1.0


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	reset()
