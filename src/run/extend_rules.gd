class_name ExtendRules
extends RefCounted
## EXTEND-1: classic score-based extra lives ("extends"), standalone.
##
## Pure RefCounted state: no signals, no scene tree, no RNG, no autoload access.
## The run owner calls configure() once, then on_score(total, lives) whenever the
## cumulative score changes and adds the returned lives itself. Thresholds are
## fixed: FIRST_AT, then one every EVERY_AT points.
##
## Thresholds are consumed even when no life can be handed out (already at
## max_lives), so a player sitting on a full stock does not bank extends for
## later. The run-wide MAX_EXTENDS cap is a hard stop: next_threshold() reports
## -1 and on_score() awards nothing once it is reached, whatever the score.

## Classic Gradius-style defaults, overridable through configure().
const FIRST_AT := 10000
const EVERY_AT := 30000
const MAX_EXTENDS := 4
const MAX_LIVES := 9

const SNAPSHOT_VERSION := 1

var _first := FIRST_AT
var _every := EVERY_AT
var _max_extends := MAX_EXTENDS
var _max_lives := MAX_LIVES
## Lives actually granted this run (never above _max_extends).
var _awarded := 0
## Index of the next threshold not yet crossed: _first + _next_index * _every.
var _next_index := 0


## Sets the ladder for a run and clears progress. Non-positive gaps fall back to
## safe values so threshold arithmetic can never divide by zero.
func configure(first: int = FIRST_AT, every: int = EVERY_AT,
		max_extends: int = MAX_EXTENDS, max_lives: int = MAX_LIVES) -> void:
	_first = maxi(0, first)
	_every = maxi(1, every)
	_max_extends = maxi(0, max_extends)
	_max_lives = maxi(0, max_lives)
	reset_run()


## Accounts a cumulative score total against the ladder and returns how many
## lives to award now. A single jump may cross several thresholds; each awards
## one life, limited by the remaining extends and by the room up to max_lives.
## Lives already granted are never reported twice.
func on_score(total: int, lives: int) -> int:
	if _awarded >= _max_extends:
		return 0
	var crossed := _crossed_thresholds(total)
	if crossed <= 0:
		return 0
	_next_index += crossed
	var room := maxi(0, _max_lives - lives)
	var grant := mini(crossed, mini(_max_extends - _awarded, room))
	_awarded += grant
	return grant


## Score total that would grant the next extend, or -1 when the run has already
## awarded its full MAX_EXTENDS allowance.
func next_threshold() -> int:
	if _awarded >= _max_extends:
		return -1
	return _first + _next_index * _every


## Lives granted so far this run, capped at MAX_EXTENDS.
func awarded() -> int:
	return _awarded


## Clears run progress while keeping the configured ladder.
func reset_run() -> void:
	_awarded = 0
	_next_index = 0


## Snapshot for run persistence. Keys are stable within SNAPSHOT_VERSION.
func to_dict() -> Dictionary:
	return {
		"version": SNAPSHOT_VERSION,
		"first": _first,
		"every": _every,
		"max_extends": _max_extends,
		"max_lives": _max_lives,
		"awarded": _awarded,
		"next_index": _next_index,
	}


## Restores a snapshot produced by to_dict(). Tolerant of junk: non-dictionary
## input and missing keys fall back to defaults rather than raising.
func from_dict(data: Variant) -> void:
	_first = FIRST_AT
	_every = EVERY_AT
	_max_extends = MAX_EXTENDS
	_max_lives = MAX_LIVES
	_awarded = 0
	_next_index = 0
	if not data is Dictionary:
		return
	var dict := data as Dictionary
	_first = maxi(0, int(dict.get("first", FIRST_AT)))
	_every = maxi(1, int(dict.get("every", EVERY_AT)))
	_max_extends = maxi(0, int(dict.get("max_extends", MAX_EXTENDS)))
	_max_lives = maxi(0, int(dict.get("max_lives", MAX_LIVES)))
	_awarded = clampi(int(dict.get("awarded", 0)), 0, _max_extends)
	_next_index = maxi(0, int(dict.get("next_index", 0)))


## Number of not-yet-crossed thresholds at or below the cumulative total.
func _crossed_thresholds(total: int) -> int:
	if total < _first:
		return 0
	@warning_ignore("integer_division")
	var reached := (total - _first) / _every + 1
	return maxi(0, reached - _next_index)
