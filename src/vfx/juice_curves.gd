class_name JuiceCurves
extends RefCounted
## Pure game-feel curves shared by hit-stop, screen shake and camera systems.
## No nodes and no global RNG: every value is a function of its arguments, so
## tests and replays stay deterministic.

## Longest freeze a single hit-stop request may ask for.
const MAX_HITSTOP_S := 0.12
## Seconds of freeze per point of damage, before the crit multiplier.
const HITSTOP_PER_DAMAGE := 0.004
## Critical hits freeze for this much longer than a normal hit.
const CRIT_HITSTOP_MULT := 1.5
## Peak shake amplitude in pixels at full trauma (trauma is squared).
const MAX_SHAKE_AMPLITUDE := 18.0
## Trauma points lost per second.
const TRAUMA_DECAY_PER_SECOND := 1.6
## Hash-noise samples per second used by the deterministic shake offset.
const NOISE_SAMPLE_RATE := 30.0
## Reduced motion suppresses motion output to (near) zero.
const REDUCED_MOTION_SCALE := 0.0


static func hitstop_seconds(damage: float, is_crit: bool, reduced_motion: bool) -> float:
	var seconds := maxf(damage, 0.0) * HITSTOP_PER_DAMAGE
	if is_crit:
		seconds *= CRIT_HITSTOP_MULT
	return minf(seconds, MAX_HITSTOP_S) * _motion_scale(reduced_motion)


static func shake_amplitude(trauma: float, reduced_motion: bool) -> float:
	var clamped := clampf(trauma, 0.0, 1.0)
	return clamped * clamped * MAX_SHAKE_AMPLITUDE * _motion_scale(reduced_motion)


static func shake_offset(trauma: float, t: float, seed: int, reduced_motion: bool) -> Vector2:
	var amplitude := shake_amplitude(trauma, reduced_motion)
	if amplitude <= 0.0:
		return Vector2.ZERO
	var frame := maxf(t, 0.0) * NOISE_SAMPLE_RATE
	var base := int(floor(frame))
	var blend := frame - float(base)
	var x := lerpf(_hash01(base, seed), _hash01(base + 1, seed), blend) * 2.0 - 1.0
	var y := lerpf(_hash01(base, seed + 9973), _hash01(base + 1, seed + 9973), blend) * 2.0 - 1.0
	return Vector2(x, y) * amplitude


static func decay_trauma(trauma: float, dt: float, reduced_motion: bool) -> float:
	var remaining := maxf(0.0, clampf(trauma, 0.0, 1.0) - TRAUMA_DECAY_PER_SECOND * maxf(dt, 0.0))
	return remaining * _motion_scale(reduced_motion)


static func _motion_scale(reduced_motion: bool) -> float:
	return REDUCED_MOTION_SCALE if reduced_motion else 1.0


## Deterministic 0..1 hash noise; never touches the global RNG.
static func _hash01(sample: int, seed_value: int) -> float:
	var h: int = (sample * 73856093) ^ (seed_value * 19349663)
	h = (h ^ (h >> 13)) & 0x7FFFFFFF
	h = (h * 1274126177) & 0x7FFFFFFF
	h = (h ^ (h >> 16)) & 0x7FFFFFFF
	return float(h % 65536) / 65535.0
