class_name RumblePlanner
extends RefCounted
## Pure controller-rumble mixer. Never touches the Input singleton: callers ask
## it for the current motor strengths via `sample()` and feed those to their own
## vibration API. This keeps gameplay deterministic and headless-safe.
##
## Requests are independent per-motor strengths with a start time, a duration
## and a priority. While a request is active, only the highest-priority requests
## contribute; at equal priority the strongest value per motor wins. Expired
## requests are dropped by `prune()` (and never sampled). A global intensity
## scaling from `set_intensity()` applies on top; 0 disables rumble entirely.

## Named effects: weak/strong motor strengths (0..1), duration in seconds and
## the priority that lets a dramatic effect override a minor one.
const PRESETS := {
	&"hit": {"weak": 0.35, "strong": 0.5, "duration_s": 0.12, "priority": 1},
	&"pickup": {"weak": 0.2, "strong": 0.0, "duration_s": 0.08, "priority": 1},
	&"bomb": {"weak": 0.8, "strong": 1.0, "duration_s": 0.5, "priority": 3},
	&"boss_death": {"weak": 1.0, "strong": 1.0, "duration_s": 1.2, "priority": 4},
}

## Sentinel returned by the internal priority scan when nothing is active.
const _NO_PRIORITY := -2147483648

var _requests: Array[Dictionary] = []
var _intensity: float = 1.0


## Queue a rumble request starting at `now_s`. A non-positive duration is
## ignored, because it could never be sampled.
func request(now_s: float, weak: float, strong: float, duration_s: float, priority: int = 0) -> void:
	if duration_s <= 0.0:
		return
	prune(now_s)
	_requests.append({
		"weak": clampf(weak, 0.0, 1.0),
		"strong": clampf(strong, 0.0, 1.0),
		"start": now_s,
		"end": now_s + duration_s,
		"priority": priority,
	})


## Current motor strengths at `now_s`, already clamped to 0..1 and scaled by the
## intensity setting. Returns {weak, strong}; both zero when nothing is active
## or rumble is disabled.
func sample(now_s: float) -> Dictionary:
	var weak := 0.0
	var strong := 0.0
	var top := _top_priority(now_s)
	if top != _NO_PRIORITY and _intensity > 0.0:
		for r in _requests:
			if not _is_active(r, now_s) or int(r["priority"]) != top:
				continue
			weak = maxf(weak, float(r["weak"]))
			strong = maxf(strong, float(r["strong"]))
	return {
		"weak": clampf(weak * _intensity, 0.0, 1.0),
		"strong": clampf(strong * _intensity, 0.0, 1.0),
	}


## Drop every request that has already ended at `now_s`.
func prune(now_s: float) -> void:
	var kept: Array[Dictionary] = []
	for r in _requests:
		if now_s < float(r["end"]):
			kept.append(r)
	_requests = kept


## Global rumble strength in 0..1. Zero silences it; one leaves requests intact.
func set_intensity(frac: float) -> void:
	_intensity = clampf(frac, 0.0, 1.0)


## Current global intensity multiplier, for UI read-back.
func intensity() -> float:
	return _intensity


## Number of queued (not yet pruned) requests, for diagnostics and tests.
func request_count() -> int:
	return _requests.size()


## Play a named preset. Returns false for an unknown name and does nothing.
func play_preset(now_s: float, name: StringName) -> bool:
	var key := StringName(name)
	if not PRESETS.has(key):
		return false
	var preset: Dictionary = PRESETS[key]
	request(
		now_s,
		float(preset["weak"]),
		float(preset["strong"]),
		float(preset["duration_s"]),
		int(preset["priority"]),
	)
	return true


func _is_active(r: Dictionary, now_s: float) -> bool:
	return now_s >= float(r["start"]) and now_s < float(r["end"])


func _top_priority(now_s: float) -> int:
	var top := _NO_PRIORITY
	for r in _requests:
		if not _is_active(r, now_s):
			continue
		var p := int(r["priority"])
		if p > top:
			top = p
	return top
