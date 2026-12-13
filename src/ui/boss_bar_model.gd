class_name BossBarModel
extends RefCounted
## Data model for the segmented boss health bar: no drawing, no node tree.
## Tracks the live fraction, a lagging "trail" fraction that holds briefly
## after a hit and then eases down, the phase-break markers and the fill of
## each bar segment. Time is passed in by the caller so tests are
## deterministic and the model never reads the clock itself.

## Bar segments used when configure() is not given a count.
const SEGMENTS := 4
## Seconds the trail holds at its pre-hit value after damage.
const TRAIL_HOLD_S := 0.35
## Trail easing speed, in fraction-per-second, once the hold expires.
const TRAIL_RATE := 0.9
## Guards against a divide by zero for a degenerate max HP.
const MIN_MAX_HP := 0.0001

var _max_hp := 1.0
var _hp := 1.0
var _segments := SEGMENTS
var _thresholds: Array[float] = []
var _trail := 1.0
var _trail_hold_until := 0.0
var _trail_last_s := 0.0


## Resets the bar to full HP with this boss's phase thresholds and segment
## count. Thresholds are treated as fractions of max HP, clamped and sorted
## ascending so callers may list them in any order.
func configure(max_hp: float, phase_thresholds: Array[float], segments: int = SEGMENTS) -> void:
	_max_hp = maxf(max_hp, MIN_MAX_HP)
	_hp = _max_hp
	_segments = maxi(segments, 1)
	_thresholds.clear()
	for t in phase_thresholds:
		_thresholds.append(clampf(t, 0.0, 1.0))
	_thresholds.sort()
	_trail = 1.0
	_trail_hold_until = 0.0
	_trail_last_s = 0.0


## Records the current HP at game time `now_s`. A drop starts the trail's hold;
## healing snaps the trail up so it never sits below the real bar.
func set_hp(hp: float, now_s: float) -> void:
	_advance_trail(now_s)
	var before := fraction()
	_hp = clampf(hp, 0.0, _max_hp)
	_trail_last_s = now_s
	if fraction() < before:
		_trail_hold_until = now_s + TRAIL_HOLD_S
	elif fraction() >= _trail:
		_trail = fraction()
		_trail_hold_until = now_s


## Live health as a 0..1 fraction of max HP.
func fraction() -> float:
	return clampf(_hp / _max_hp, 0.0, 1.0)


## Lagging bar fraction at game time `now_s`: holds its pre-hit value for
## TRAIL_HOLD_S, then eases toward fraction() at TRAIL_RATE per second.
func trail_fraction(now_s: float) -> float:
	_advance_trail(now_s)
	return _trail


## Phase-break thresholds as bar fractions, ascending.
func markers() -> Array[float]:
	return _thresholds.duplicate()


## Fill of segment `i` (0 = leftmost), 0..1. Out-of-range indices are empty.
func segment_fill(i: int) -> float:
	if i < 0 or i >= _segments:
		return 0.0
	return clampf(fraction() * float(_segments) - float(i), 0.0, 1.0)


func is_dead() -> bool:
	return fraction() <= 0.0


func _advance_trail(now_s: float) -> void:
	var prev := _trail_last_s
	_trail_last_s = now_s
	if now_s <= _trail_hold_until:
		return
	var from := maxf(prev, _trail_hold_until)
	var active := now_s - from
	if active <= 0.0:
		return
	_trail = maxf(fraction(), _trail - TRAIL_RATE * active)
