class_name HoldAction
extends RefCounted
## Hold-to-confirm model for destructive actions (quick retry, quit to title).
## Callers feed the raw pressed state and a monotonic time in seconds; this
## class never reads Input or the clock itself, so it stays deterministic in tests.

const HOLD_S := 0.7
const COOLDOWN_S := 0.6
const DECAY_S := 0.25
const NEVER := -1.0e30

var hold_duration: float
var cooldown_duration: float
var decay_duration: float

var _prev_pressed := false
var _pressed_at := NEVER
var _released_at := NEVER
var _completed_at := NEVER
var _progress_at_release := 0.0
var _awaiting_release := false


func _init(hold_s: float = HOLD_S, cooldown_s: float = COOLDOWN_S) -> void:
	hold_duration = maxf(hold_s, 0.0)
	cooldown_duration = maxf(cooldown_s, 0.0)
	decay_duration = DECAY_S


## Returns true exactly once, on the update where the hold reaches its duration.
func update(pressed: bool, now_s: float) -> bool:
	if pressed and not _prev_pressed:
		_prev_pressed = true
		if _can_start(now_s):
			_pressed_at = now_s
			_released_at = NEVER
			_progress_at_release = 0.0
	elif not pressed:
		if _prev_pressed:
			_prev_pressed = false
			_release(now_s)
		elif _pressed_at >= 0.0:
			_release(now_s)

	if not pressed or _pressed_at < 0.0:
		return false
	if now_s - _pressed_at < hold_duration:
		return false
	_pressed_at = NEVER
	_completed_at = now_s
	_released_at = now_s
	_progress_at_release = 1.0
	_awaiting_release = true
	return true


## Radial fill for UI: 0 while idle, ramps to 1 while holding, then falls off.
func progress(now_s: float) -> float:
	if _pressed_at >= 0.0:
		if hold_duration <= 0.0:
			return 1.0
		return clampf((now_s - _pressed_at) / hold_duration, 0.0, 1.0)
	if _prev_pressed and _awaiting_release:
		return 1.0
	if _progress_at_release <= 0.0 or decay_duration <= 0.0:
		return 0.0
	var age := maxf(now_s - _released_at, 0.0)
	return clampf(_progress_at_release * (1.0 - age / decay_duration), 0.0, 1.0)


func _can_start(now_s: float) -> bool:
	return not _awaiting_release and now_s >= _completed_at + cooldown_duration


func _release(now_s: float) -> void:
	if _pressed_at >= 0.0:
		_progress_at_release = progress(now_s)
		_pressed_at = NEVER
	_released_at = now_s
	_awaiting_release = false
