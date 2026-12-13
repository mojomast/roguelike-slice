class_name IntensityCurve
extends RefCounted
## PACING-1: standalone sector pacing planner. Turns a sector length and a
## 0..1 difficulty into an ordered list of intensity beats. Pure data: all
## tuning lives in the consts below and all randomness comes from the caller's
## seeded RandomNumberGenerator, so the same seed always yields the same plan.

const KIND_BUILD := "build"
const KIND_PEAK := "peak"
const KIND_BREATHER := "breather"
const KIND_BOSS_LEAD := "boss_lead"

const KINDS: Array[String] = [KIND_BUILD, KIND_PEAK, KIND_BREATHER, KIND_BOSS_LEAD]

## A breather lasts at least BREATHER_S. Higher difficulty shortens it toward
## that floor from BREATHER_LONG_S, and its intensity never exceeds
## BREATHER_MAX.
const BREATHER_S := 5.0
const BREATHER_LONG_S := 8.0
const BREATHER_MAX := 0.3

## The final stretch of the sector is a calm boss lead of this long.
const BOSS_LEAD_S := 8.0

const BUILD_MIN_S := 3.0
const BUILD_MAX_S := 6.0
const PEAK_HOLD_S := 1.0

## Difficulty raises the baseline intensity floor from FLOOR_BASE by up to
## FLOOR_DIFFICULTY_BONUS.
const FLOOR_BASE := 0.1
const FLOOR_DIFFICULTY_BONUS := 0.25

## Peaks climb toward PEAK_TOP across the sector. The first peak starts
## PEAK_FIRST_FRACTION of the way from the floor to the top.
const PEAK_TOP := 0.95
const PEAK_FIRST_FRACTION := 0.35

## Build and breather intensities are fractions of the way from the floor to
## the following peak. Builds rise with progress; breathers stay near the floor.
const BUILD_FRACTION_BASE := 0.2
const BUILD_FRACTION_SPAN := 0.25
const BREATHER_FRACTION := 0.1

const EPSILON := 0.0001


## Plans a sector as an ordered array of {t, intensity, kind} dictionaries.
## Beats are sorted by t; every peak is immediately followed by a breather and
## the last beat is the calm boss lead.
static func plan(sector_len_s: float, difficulty: float,
		rng: RandomNumberGenerator) -> Array:
	var out: Array[Dictionary] = []
	var length := maxf(sector_len_s, 0.0)
	if length <= 0.0:
		return out
	var diff := clampf(difficulty, 0.0, 1.0)
	var boss_lead := minf(BOSS_LEAD_S, length)
	var boss_start := length - boss_lead
	var floor_i := _floor_intensity(diff)

	var cursor := 0.0
	while boss_start > 0.0 and cursor < boss_start:
		var progress := clampf(cursor / boss_start, 0.0, 1.0)
		var build_dur := _roll_build(diff, rng)
		var peak_t := cursor + build_dur
		var hold := PEAK_HOLD_S
		var breather_t := peak_t + hold
		# Every peak needs a full breather before the boss lead begins.
		if breather_t + BREATHER_S > boss_start:
			break
		var peak := _peak_intensity(floor_i, progress, diff)
		var build := _build_intensity(floor_i, peak, progress)
		var breather_dur := _roll_breather(diff, rng)
		breather_dur = minf(breather_dur, boss_start - breather_t)
		if breather_dur < BREATHER_S:
			break
		var breather := _breather_intensity(floor_i, peak)
		out.append({"t": cursor, "intensity": build, "kind": KIND_BUILD})
		out.append({"t": peak_t, "intensity": peak, "kind": KIND_PEAK})
		out.append({"t": breather_t, "intensity": breather, "kind": KIND_BREATHER})
		cursor = breather_t + breather_dur

	out.append({
		"t": boss_start,
		"intensity": _boss_intensity(floor_i),
		"kind": KIND_BOSS_LEAD,
	})
	return out


## Interpolates the planned intensity at time t. Values before the first beat
## or after the last beat hold that beat's intensity, so the calm boss lead
## covers the rest of the sector.
static func sample(plan: Array, t: float) -> float:
	if plan.is_empty():
		return 0.0
	var first: Dictionary = plan[0]
	if t <= float(first["t"]):
		return clampf(float(first["intensity"]), 0.0, 1.0)
	var prev: Dictionary = first
	for i in range(1, plan.size()):
		var cur: Dictionary = plan[i]
		var cur_t := float(cur["t"])
		if t <= cur_t:
			var prev_t := float(prev["t"])
			if cur_t <= prev_t:
				return clampf(float(cur["intensity"]), 0.0, 1.0)
			var f := (t - prev_t) / (cur_t - prev_t)
			return lerpf(float(prev["intensity"]), float(cur["intensity"]), f)
		prev = cur
	return clampf(float(prev["intensity"]), 0.0, 1.0)


static func _floor_intensity(diff: float) -> float:
	return clampf(FLOOR_BASE + FLOOR_DIFFICULTY_BONUS * diff, 0.0, 1.0)


static func _peak_intensity(floor_i: float, progress: float, diff: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	var top := clampf(PEAK_TOP + (1.0 - PEAK_TOP) * diff, floor_i, 1.0)
	var span := maxf(top - floor_i, 0.0)
	var growth := PEAK_FIRST_FRACTION + (1.0 - PEAK_FIRST_FRACTION) * p
	return clampf(floor_i + span * growth, 0.0, 1.0)


static func _build_intensity(floor_i: float, peak: float, progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	var frac := BUILD_FRACTION_BASE + BUILD_FRACTION_SPAN * p
	return clampf(lerpf(floor_i, peak, frac), 0.0, 1.0)


static func _breather_intensity(floor_i: float, peak: float) -> float:
	return clampf(minf(BREATHER_MAX, lerpf(floor_i, peak, BREATHER_FRACTION)), 0.0, 1.0)


static func _boss_intensity(floor_i: float) -> float:
	return clampf(minf(BREATHER_MAX, floor_i), 0.0, 1.0)


static func _roll_build(diff: float, rng: RandomNumberGenerator) -> float:
	var scale := lerpf(1.0, 0.7, clampf(diff, 0.0, 1.0))
	return rng.randf_range(BUILD_MIN_S, BUILD_MAX_S) * scale


static func _roll_breather(diff: float, rng: RandomNumberGenerator) -> float:
	var longest := maxf(BREATHER_S, lerpf(BREATHER_LONG_S, BREATHER_S, clampf(diff, 0.0, 1.0)))
	return maxf(rng.randf_range(BREATHER_S, longest), BREATHER_S)
