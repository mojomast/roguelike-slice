class_name InputBuffer
extends RefCounted
## Buffers short-lived button presses and offers an optional toggle-to-hold
## mode for accessibility. Standalone and time-parameterised: no Node tree,
## no engine clock and no RNG, so tests stay deterministic.

## A buffered press stays consumable for this long after it was pressed.
const buffer_window_s: float = 0.15

var _toggle_mode: Dictionary = {}
var _physical_down: Dictionary = {}
var _held: Dictionary = {}
var _press_time: Dictionary = {}
var _buffered: Dictionary = {}


## Register a press. In toggle mode each fresh press flips the held state;
## otherwise the action is held until `release`.
func press(action: StringName, now_s: float) -> void:
	if bool(_toggle_mode.get(action, false)):
		if bool(_physical_down.get(action, false)):
			return
		_physical_down[action] = true
		_held[action] = not bool(_held.get(action, false))
	else:
		_physical_down[action] = true
		_held[action] = true
	_press_time[action] = now_s
	_buffered[action] = true


## Register a physical release. In toggle mode the held state is kept.
func release(action: StringName, _now_s: float) -> void:
	_physical_down[action] = false
	if not bool(_toggle_mode.get(action, false)):
		_held[action] = false


## True at most once per press, while that press is younger than
## `buffer_window_s`. An expired press is dropped.
func consume(action: StringName, now_s: float) -> bool:
	if not bool(_buffered.get(action, false)):
		return false
	var pressed_at: float = float(_press_time.get(action, 0.0))
	_buffered[action] = false
	return now_s - pressed_at < buffer_window_s


## Whether the action is logically held (physical hold or toggled on).
func is_held(action: StringName) -> bool:
	return bool(_held.get(action, false))


## Switch an action between physical hold tracking and toggle-to-hold.
func set_toggle_mode(action: StringName, enabled: bool) -> void:
	_toggle_mode[action] = enabled


## Drop all per-action state, including toggle settings and buffered presses.
func clear() -> void:
	_toggle_mode.clear()
	_physical_down.clear()
	_held.clear()
	_press_time.clear()
	_buffered.clear()
