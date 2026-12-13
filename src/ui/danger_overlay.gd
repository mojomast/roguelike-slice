class_name DangerOverlay
extends Control
## Player danger feedback at the screen edges: a brief red edge flash when
## the shield absorbs a hit or the ship dies, and a slow, low-alpha red
## heartbeat while the player is down to the last life. Additive, edges only.
## Reduced motion drops the flashes and turns the heartbeat into a steady,
## dim red edge. The chromatic pulse itself comes from the hit VfxDefs'
## post_pulse blocks (shield_hit, player_death). Fed only by EventBus.

const FLASH_TIME := 0.45
const DEATH_FLASH := 1.0
const SHIELD_FLASH := 0.5
const FLASH_ALPHA := 0.42
const FLASH_THICKNESS := 120.0
const BEAT_PERIOD := 1.15
const BEAT_MIN_ALPHA := 0.04
const BEAT_MAX_ALPHA := 0.13
const BEAT_THICKNESS := 70.0
## Steady edge alpha for the last-life warning under reduced motion.
const BEAT_STEADY_ALPHA := 0.07

## 0..1 edge flash, decays over FLASH_TIME.
var flash := 0.0
var last_life := false

var _time := 0.0
var _edges := EdgeGlow.new()
var _drawn := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = EdgeGlow.additive_material()
	EventBus.shield_hit.connect(func(_p: Vector2) -> void: hit(SHIELD_FLASH))
	EventBus.player_died.connect(func(_p: Vector2, lives_left: int) -> void:
		hit(DEATH_FLASH)
		last_life = lives_left == 1)
	EventBus.lives_changed.connect(func(lives: int) -> void: last_life = lives == 1)
	EventBus.run_started.connect(func(_s: int) -> void: reset())
	EventBus.run_ended.connect(func(_won: bool, _stats: Dictionary) -> void: last_life = false)


func reset() -> void:
	flash = 0.0
	last_life = false


func hit(strength: float) -> void:
	if Settings.reduced_motion() or AccessibilityOptions.flashes_reduced():
		return
	flash = maxf(flash, strength)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	var calm := Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()
	flash = 0.0 if calm else maxf(0.0, flash - delta / FLASH_TIME)
	if flash > 0.0 or last_life or _drawn:
		queue_redraw()


## Heartbeat strength 0..1: a lub-dub double thump each BEAT_PERIOD.
static func heartbeat(t: float) -> float:
	var ph := fposmod(t, BEAT_PERIOD) / BEAT_PERIOD
	var lub := maxf(0.0, 1.0 - absf(ph - 0.06) / 0.08)
	var dub := maxf(0.0, 1.0 - absf(ph - 0.26) / 0.09) * 0.65
	return maxf(lub * lub, dub * dub)


func beat_alpha() -> float:
	if not last_life:
		return 0.0
	if Settings.reduced_motion():
		return BEAT_STEADY_ALPHA
	return lerpf(BEAT_MIN_ALPHA, BEAT_MAX_ALPHA, heartbeat(_time))


func flash_alpha() -> float:
	return FLASH_ALPHA * flash * flash


func _draw() -> void:
	var beat := beat_alpha()
	var fl := flash_alpha()
	_drawn = beat > 0.0 or fl > 0.001
	if not _drawn:
		return
	var rect := Rect2(Vector2.ZERO, size if size.x > 1.0 else get_viewport_rect().size)
	if beat > 0.0:
		_edges.draw(self, rect, BEAT_THICKNESS, Color(Palette.DANGER, beat))
	if fl > 0.001:
		_edges.draw(self, rect, FLASH_THICKNESS * (0.6 + 0.4 * flash), Color(Palette.DANGER.lerp(Color.WHITE, 0.15 * flash), fl))
