class_name PhaseTracker
extends RefCounted
## Boss phase bookkeeping, standalone from the boss scenes.
##
## Phases are driven by descending HP fractions (see `configure`). Each
## threshold crossed advances exactly one phase, so a single hit that skips
## several thresholds still plays every phase in order. Healing never moves
## the tracker backwards. Time is always supplied by the caller (`now_s`) so
## tests stay deterministic and the tracker needs no Node tree.

const ENRAGE_DISABLED := -1.0


var _thresholds: Array[float] = []
var _phase := 0
var _phase_started := 0.0
var _enrage_at := ENRAGE_DISABLED


## Descending HP fractions, e.g. [0.66, 0.33]. The list is sorted descending
## defensively so a misordered table still behaves predictably. Resets the
## tracker to phase 0 and clears any enrage time.
func configure(thresholds: Array[float]) -> void:
	_thresholds = thresholds.duplicate()
	_thresholds.sort()
	_thresholds.reverse()
	_phase = 0
	_phase_started = 0.0
	_enrage_at = ENRAGE_DISABLED


## Returns the new phase index when it changes, or -1 otherwise. Advances at
## most one phase per call; further calls with the same HP finish the skipped
## thresholds. HP increases never lower the phase.
func update(hp_fraction: float, now_s: float) -> int:
	if _phase >= _thresholds.size():
		return -1
	if hp_fraction > _thresholds[_phase]:
		return -1
	_phase += 1
	_phase_started = now_s
	return _phase


## Enrage after `seconds` of tracking time. Negative values disable it.
func enrage_at(seconds: float) -> void:
	_enrage_at = seconds


func is_enraged(now_s: float) -> bool:
	return _enrage_at != ENRAGE_DISABLED and now_s >= _enrage_at


func current_phase() -> int:
	return _phase


func time_in_phase(now_s: float) -> float:
	return now_s - _phase_started


func to_dict() -> Dictionary:
	return {
		"thresholds": _thresholds.duplicate(),
		"phase": _phase,
		"phase_started": _phase_started,
		"enrage_at": _enrage_at,
	}


func from_dict(data: Dictionary) -> void:
	var raw: Array = data.get("thresholds", [])
	var thresholds: Array[float] = []
	for value: Variant in raw:
		thresholds.append(float(value))
	_thresholds = thresholds
	_phase = int(data.get("phase", 0))
	_phase_started = float(data.get("phase_started", 0.0))
	_enrage_at = float(data.get("enrage_at", ENRAGE_DISABLED))
