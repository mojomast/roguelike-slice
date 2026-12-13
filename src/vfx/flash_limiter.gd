class_name FlashLimiter
extends RefCounted
## Photosensitivity guard for screen flashes. Callers ask before flashing and
## draw at the returned intensity, so no more than MAX_FLASHES_PER_SEC full
## flashes land in any rolling WINDOW_S, and brightness never rises by more than
## MAX_DELTA between accepted flashes. Standalone and headless-safe: hold one per
## player/session and pass a monotonic time in seconds.
##
## Follows the spirit of the three-flashes-per-second guidance. Requests over the
## budget are scaled to SOFT_INTENSITY rather than dropped, so an effect still
## reads. `set_reduced_flashing(true)` (the accessibility option) lowers every
## request to REDUCED_CAP instead.

## Full flashes allowed in a rolling WINDOW_S.
const MAX_FLASHES_PER_SEC := 3
const WINDOW_S := 1.0
## Intensity ceiling for requests over the per-second budget.
const SOFT_INTENSITY := 0.25
## Largest rise in luminance (0..1 scale) allowed between accepted flashes.
const MAX_DELTA := 0.5
## Ceiling applied to every request while reduced flashing is on.
const REDUCED_CAP := 0.2
## Requests below this are treated as "no flash" and change no state.
const MIN_FLASH_INTENSITY := 0.01

var _flash_times: Array[float] = []
var _last_intensity := 0.0
var _has_previous := false
var _reduced := false


## Returns the intensity the caller may use for a flash at `now_s`. Callers pass
## seconds from a monotonic clock; times must not run backwards.
func request(now_s: float, intensity: float) -> float:
	var allowed := clampf(intensity, 0.0, 1.0)
	if allowed < MIN_FLASH_INTENSITY:
		return 0.0
	if _has_previous and allowed > _last_intensity:
		allowed = minf(allowed, _last_intensity + MAX_DELTA)
	_prune(now_s)
	if _flash_times.size() >= MAX_FLASHES_PER_SEC:
		allowed = minf(allowed, SOFT_INTENSITY)
	if _reduced:
		allowed = minf(allowed, REDUCED_CAP)
	if allowed < MIN_FLASH_INTENSITY:
		return 0.0
	_flash_times.append(now_s)
	_last_intensity = allowed
	_has_previous = true
	return allowed


## Toggles the accessibility cap for requests from now on. Turning it off does
## not refund the current window.
func set_reduced_flashing(enabled: bool) -> void:
	_reduced = enabled


func is_reduced_flashing() -> bool:
	return _reduced


## Number of flashes accepted in the rolling window ending at `now_s`.
func recent_count(now_s: float) -> int:
	_prune(now_s)
	return _flash_times.size()


func _prune(now_s: float) -> void:
	var cutoff := now_s - WINDOW_S
	var kept: Array[float] = []
	for t: float in _flash_times:
		if t > cutoff:
			kept.append(t)
	_flash_times = kept
