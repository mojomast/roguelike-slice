class_name GoreVignette
extends CanvasLayer
## GORE-2: a blood vignette that pulses in when the player is hit and drains
## away over about 1.2 s. `Settings.reduced_motion()` makes it softer and
## removes the pulse oscillation. Gated by the shared GoreSystem rule.
##
## The effect lives on its own CanvasLayer under the HUD so it never covers
## the UI, and it draws one full-screen ColorRect with
## `gore_vignette.gdshader`. Purely cosmetic.

const BLOOD_ROLE := &"blood"
const BLOOD_BASE := Color(0.55, 0.03, 0.04, 1.0)

## Seconds for the vignette to drain back to zero.
const DRAIN_TIME := 1.2
## Peak alpha at full intensity (high gore).
const PEAK := 0.85
## Softer peak while reduced motion is on.
const REDUCED_PEAK := 0.4
## How much the normal (non-reduced) peak pulses while it drains.
const PULSE_AMPLITUDE := 0.12
const PULSE_HZ := 7.0

## Under the HUD (layer 10) but above the world.
const LAYER := 9

var _level := 0.0
var _peak := 0.0
var _time := 0.0
var _duration := DRAIN_TIME

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = LAYER
	_rect = ColorRect.new()
	_rect.name = "GoreVignetteRect"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://src/vfx/gore/shaders/gore_vignette.gdshader")
	var edge_res: Resource = load("res://assets/level3/gore/vignette_edge.png")
	var edge_tex := edge_res as Texture2D
	if edge_tex != null:
		_mat.set_shader_parameter(&"edge_tex", edge_tex)
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	EventBus.shield_hit.connect(_on_player_damage)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_changed.connect(_on_level_changed)
	_apply()


func _process(delta: float) -> void:
	advance(delta)


## Current vignette alpha, 0..1.
func intensity() -> float:
	return _level


## Normal runs pulse; reduced motion keeps the vignette steady.
func pulse_amplitude() -> float:
	return 0.0 if Settings.reduced_motion() else PULSE_AMPLITUDE


## Triggers the damage pulse (no-op while the gore gate is closed).
func pulse() -> void:
	if not GoreSystem.active():
		return
	var reduced := Settings.reduced_motion()
	_peak = (REDUCED_PEAK if reduced else PEAK) * GoreSystem.scale()
	_time = 0.0
	_duration = DRAIN_TIME
	_level = _peak
	_apply()


func advance(dt: float) -> void:
	if not GoreSystem.active():
		_peak = 0.0
		_level = 0.0
		_apply()
		return
	if _peak <= 0.0:
		return
	_time += maxf(dt, 0.0)
	var remain := clampf(1.0 - _time / maxf(_duration, 0.01), 0.0, 1.0)
	var pulse_k := 1.0 + pulse_amplitude() * sin(_time * PULSE_HZ * TAU) * remain
	_level = clampf(_peak * remain * pulse_k, 0.0, 1.0)
	if _level < 0.001:
		_level = 0.0
		_peak = 0.0
	_apply()


func reset() -> void:
	_level = 0.0
	_peak = 0.0
	_time = 0.0
	_apply()


func _blood_color() -> Color:
	return VfxTintProfile.resolve_color_for(GoreSystem.active_tint(), BLOOD_ROLE, BLOOD_BASE)


func _apply() -> void:
	if _rect == null or _mat == null:
		return
	_rect.visible = _level > 0.001
	_mat.set_shader_parameter("strength", _level)
	_mat.set_shader_parameter("pulse", pulse_amplitude())
	_mat.set_shader_parameter("blood_color", _blood_color())


func _on_player_damage(_position: Vector2) -> void:
	pulse()


func _on_player_died(_position: Vector2, _lives_left: int) -> void:
	pulse()


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	reset()
