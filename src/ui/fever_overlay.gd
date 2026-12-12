class_name FeverOverlay
extends Control
## Chain "fever": a subtle additive glow around the screen edges that warms
## up as the score chain grows (from START_CHAIN, full at PEAK_CHAIN),
## shifting gold -> white-hot -> cyan, with a pulse on chain milestones and a
## quick fade when the chain breaks. Edges only and low alpha: the play-area
## centre is never covered. Reduced motion keeps the glow but drops every
## pulse and breathing motion. Fed only by EventBus; Hud adds it in code.

const START_CHAIN := 25
const PEAK_CHAIN := 150
const MILESTONES: Array[int] = [50, 100, 200]
## Edge alpha at START_CHAIN and at PEAK_CHAIN.
const MIN_ALPHA := 0.05
const MAX_ALPHA := 0.2
const MIN_THICKNESS := 34.0
const MAX_THICKNESS := 88.0
## Intensity per second while the chain climbs / after it drops.
const RISE_RATE := 1.5
const FALL_RATE := 5.0
const PULSE_TIME := 0.7
const PULSE_ALPHA := 0.16
const PULSE_THICKNESS := 48.0
## Gentle breathing at fever peak (off under reduced motion).
const BREATH_HZ := 1.1
const BREATH_DEPTH := 0.18

var chain := 0
## Displayed 0..1 strength; eases toward target_intensity().
var intensity := 0.0
## Milestone pulse, 1 at the milestone decaying to 0.
var pulse := 0.0

var _target := 0.0
var _time := 0.0
var _edges := EdgeGlow.new()
var _drawn := false


## 0 below START_CHAIN, ramping smoothly to 1 at PEAK_CHAIN and beyond.
static func intensity_for(p_chain: int) -> float:
	if p_chain < START_CHAIN:
		return 0.0
	var t := clampf(float(p_chain - START_CHAIN) / float(PEAK_CHAIN - START_CHAIN), 0.0, 1.0)
	return lerpf(0.12, 1.0, smoothstep(0.0, 1.0, t))


## Fever hue for a 0..1 intensity: gold, through white-hot, to cyan.
static func color_for(k: float) -> Color:
	var hot := Palette.GOLD.lerp(Color.WHITE, 0.55)
	if k < 0.6:
		return Palette.GOLD.lerp(hot, k / 0.6)
	return hot.lerp(Palette.PLAYER, (k - 0.6) / 0.4)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = EdgeGlow.additive_material()
	EventBus.score_changed.connect(_on_score_changed)
	EventBus.run_started.connect(func(_s: int) -> void: reset())


func reset() -> void:
	chain = 0
	_target = 0.0
	intensity = 0.0
	pulse = 0.0


func target_intensity() -> float:
	return _target


func _on_score_changed(_score: int, _base: int, _mult: float, p_chain: int) -> void:
	var before := chain
	chain = p_chain
	_target = intensity_for(chain)
	if chain > before and not Settings.reduced_motion():
		for m in MILESTONES:
			if before < m and chain >= m:
				pulse = 1.0


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	var rate := RISE_RATE if _target > intensity else FALL_RATE
	intensity = move_toward(intensity, _target, delta * rate)
	if Settings.reduced_motion():
		pulse = 0.0
	else:
		pulse = maxf(0.0, pulse - delta / PULSE_TIME)
	var showing := intensity > 0.001 or pulse > 0.001
	if showing or _drawn:
		queue_redraw()


## Edge alpha this frame, including milestone pulse and peak breathing.
func edge_alpha() -> float:
	if intensity <= 0.001 and pulse <= 0.001:
		return 0.0
	var a := lerpf(MIN_ALPHA, MAX_ALPHA, intensity)
	if not Settings.reduced_motion():
		var peak := clampf((intensity - 0.8) / 0.2, 0.0, 1.0)
		a *= 1.0 - BREATH_DEPTH * peak * (0.5 + 0.5 * sin(_time * TAU * BREATH_HZ))
	a += PULSE_ALPHA * pulse * pulse
	return minf(a * minf(1.0, intensity * 4.0 + pulse), 0.4)


func _draw() -> void:
	var a := edge_alpha()
	_drawn = a > 0.001
	if not _drawn:
		return
	var rect := Rect2(Vector2.ZERO, size if size.x > 1.0 else get_viewport_rect().size)
	var c := color_for(intensity).lerp(Color.WHITE, pulse * 0.4)
	var th := lerpf(MIN_THICKNESS, MAX_THICKNESS, intensity) + PULSE_THICKNESS * pulse
	_edges.draw(self, rect, th, Color(c, a))
	# A thin crisp rim on top of the soft band reads as a neon frame.
	_edges.draw(self, rect, 5.0, Color(c, minf(a * 1.6, 0.45)))
