class_name PatternGenerators
extends RefCounted
## Pure volley-shape generators for later conversion into PatternDef shots.
##
## Each generator returns an Array[Dictionary] of
## `{angle: float, speed: float, delay: float}` where angle is in radians
## (0 = right, PI = left, TAU/4 = down), speed is px per second and delay is
## seconds to wait before the shot is spawned. All functions are static and
## deterministic: no RNG, no time, no node tree.
##
## PatternDef.generator names one of these shapes. PatternRunner converts the
## dictionaries into BulletField shots, including per-shot delay.

## Hard ceiling on emitted shots so a bad caller cannot flood the pool.
const MAX_SHOTS := 4096
## Slowest a rose petal travels relative to the base speed, as a fraction.
const ROSE_MIN_SPEED_SCALE := 0.5


## Tightens an arc of `turns` full revolutions over `count` evenly spaced shots.
static func spiral(count: int, turns: float, speed: float, delay_step: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	var total := TAU * maxf(turns, 0.0)
	for i in n:
		out.append(_shot(total * float(i) / float(n), speed, _delay(i, delay_step)))
	return out


## Petals evenly spaced around the circle, with speed following a rose radial
## profile so the volley traces a flower rather than a flat ring.
static func rose(petals: int, count: int, speed: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	var k := maxi(petals, 1)
	for i in n:
		var theta := TAU * float(i) / float(n)
		var profile := absf(cos(float(k) * theta))
		var scale := ROSE_MIN_SPEED_SCALE + (1.0 - ROSE_MIN_SPEED_SCALE) * profile
		out.append(_shot(theta, speed * scale, 0.0))
	return out


## Headings on a Lissajous curve x = sin(a*t), y = sin(b*t), one per parameter
## step, so the shots trace the curve's normal directions.
static func lissajous(a: int, b: int, count: int, speed: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	var fa := maxi(a, 1)
	var fb := maxi(b, 1)
	for i in n:
		var t := TAU * float(i) / float(n)
		var angle := atan2(sin(float(fb) * t), sin(float(fa) * t))
		out.append(_shot(angle, speed, 0.0))
	return out


## `count` candidates across `spread` radians centred on 0, omitting any whose
## angle falls inside a gap of `gap_width` radians centred on `gap_center`.
static func fan_with_gap(count: int, spread: float, gap_center: float, gap_width: float,
		speed: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	var half_gap := maxf(gap_width, 0.0) * 0.5
	for i in n:
		var angle := 0.0
		if n > 1:
			angle = -spread * 0.5 + spread * float(i) / float(n - 1)
		if absf(angle - gap_center) < half_gap:
			continue
		out.append(_shot(angle, speed, 0.0))
	return out


## A full ring with `gap_size` consecutive shots removed starting at
## `gap_index`. `rotate_per_call` spins the whole ring, e.g. radians per volley.
static func ring_with_gap(count: int, gap_index: int, gap_size: int, speed: float,
		rotate_per_call: float = 0.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	var gap_start := posmod(gap_index, n)
	var gap_len := clampi(gap_size, 0, n)
	var step := TAU / float(n)
	for i in n:
		var rel := posmod(i - gap_start, n)
		if rel < gap_len:
			continue
		out.append(_shot(fposmod(step * float(i) + rotate_per_call, TAU), speed, 0.0))
	return out


## A leftward stream whose heading wobbles sinusoidally, one shot per column
## step, each delayed by `delay_step` seconds to build the wave in time.
static func sine_column(count: int, amplitude: float, speed: float,
		delay_step: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := _valid_count(count)
	if n == 0:
		return out
	for i in n:
		var phase := TAU * float(i) / float(n)
		out.append(_shot(PI + amplitude * sin(phase), speed, _delay(i, delay_step)))
	return out


static func _valid_count(count: int) -> int:
	if count <= 0:
		return 0
	return mini(count, MAX_SHOTS)


static func _delay(index: int, delay_step: float) -> float:
	return maxf(delay_step, 0.0) * float(index)


static func _shot(angle: float, speed: float, delay: float) -> Dictionary:
	return {"angle": angle, "speed": speed, "delay": delay}
