class_name KillStreakTracker
extends RefCounted
## Counts kills chained within GAP_S of each other. Pure data: callers pass the
## time of every kill, hit and tick, so a run stays deterministic (no wall
## clock, no RNG). One instance per run. Milestones resolve through MILESTONES
## and fire once per streak; a streak of at least MIN_BREAK_LENGTH that ends
## emits streak_broken with its length.

signal streak_broken(length: int)

## Longest allowed gap between chained kills, in simulated seconds. A kill at
## exactly GAP_S after the previous one still chains.
const GAP_S := 2.0

## Shortest streak whose end is reported. A lone kill is not a streak.
const MIN_BREAK_LENGTH := 2

## Kill counts that award a milestone, mapped to stable ids for HUD/toast use.
const MILESTONES := {
	10: &"streak_10",
	25: &"streak_25",
	50: &"streak_50",
	100: &"streak_100",
}

var _current := 0
var _best := 0
var _last_kill_s := -INF
var _fired: Dictionary = {}


## Registers a kill at now_s and returns the milestone ids newly reached by
## this kill. A gap longer than GAP_S ends the old streak before the new one
## starts, so the kill counts as the first of a fresh streak.
func on_kill(now_s: float) -> Array[StringName]:
	if _current > 0 and now_s - _last_kill_s > GAP_S:
		_break()
	_current += 1
	_last_kill_s = now_s
	_best = maxi(_best, _current)
	var reached: Array[StringName] = []
	for threshold in _sorted_thresholds():
		var id: StringName = MILESTONES[threshold]
		if _current >= threshold and not _fired.has(id):
			_fired[id] = true
			reached.append(id)
	return reached


## Taking a hit ends any live streak immediately.
func on_hit_taken() -> void:
	_break()


## Ends the streak once the gap has expired, without needing another kill.
func tick(now_s: float) -> void:
	if _current > 0 and now_s - _last_kill_s > GAP_S:
		_break()


## Kills in the streak that is currently live (0 when broken).
func current() -> int:
	return _current


## Longest streak seen this run, kept after a streak breaks.
func best() -> int:
	return _best


## Clears everything for a new run, including best().
func reset_run() -> void:
	_current = 0
	_best = 0
	_last_kill_s = -INF
	_fired.clear()


func _break() -> void:
	var length := _current
	_current = 0
	_fired.clear()
	if length >= MIN_BREAK_LENGTH:
		streak_broken.emit(length)


static func _sorted_thresholds() -> Array[int]:
	var out: Array[int] = []
	for threshold in MILESTONES:
		out.append(threshold as int)
	out.sort()
	return out
