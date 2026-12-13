class_name BonusStageRules
extends RefCounted
## BONUS-1: rules for a short optional bonus stage — a timed medal rush between
## sectors. Pure logic with no Node tree, no gameplay RNG and no clock of its
## own: the caller passes `now_s`, so tests stay deterministic.
##
## One instance tracks one run. `eligible()` decides whether the offer shows at
## a sector boundary, `start()` spends the once-per-run trigger, `collect()`
## tallies medals while the timer runs, and `payout()` prices the result.

## How long the medal rush lasts, in seconds.
const DURATION_S := 15.0
## Medals needed in a sector where the player took hits; a clean sector always
## qualifies regardless of medal count.
const MEDAL_GOAL := 10
## Points per collected medal point.
const PAYOUT_MULT := 50
## Extra points when every spawned medal was picked up.
const PERFECT_BONUS := 1000

var _used_this_run := false
var _started := false
var _active := false
var _start_s := 0.0
var _spawned := 0
var _collected := 0
var _collected_count := 0


## True when the sector's stats earn the bonus. A no-hit sector always
## qualifies; a sector with hits qualifies only at MEDAL_GOAL medals. Once the
## run has spent its bonus, no sector is eligible again.
func eligible(sector_stats: Dictionary) -> bool:
	if _used_this_run:
		return false
	var hits: int = int(sector_stats.get("hits_taken", 0))
	if hits <= 0:
		return true
	var medals: int = int(sector_stats.get("medals", 0))
	return medals >= MEDAL_GOAL


## Opens the medal rush at `now_s` with `spawned` medals on the field. Returns
## false (and changes nothing) when the run already used its bonus.
func start(now_s: float, spawned: int) -> bool:
	if _used_this_run:
		return false
	_used_this_run = true
	_started = true
	_active = true
	_start_s = now_s
	_spawned = maxi(0, spawned)
	_collected = 0
	_collected_count = 0
	return true


## Adds one medal's value to the tally. Only counts while the rush is open;
## returns whether the value was accepted.
func collect(value: int) -> bool:
	if not _active or value <= 0:
		return false
	_collected += value
	_collected_count += 1
	return true


## True once DURATION_S has elapsed since start(). Also closes the rush so
## later collect() calls are ignored.
func finished(now_s: float) -> bool:
	if not _started:
		return false
	if now_s - _start_s < DURATION_S:
		return false
	_active = false
	return true


## Points earned by the rush: collected medal value times PAYOUT_MULT, plus
## PERFECT_BONUS when every spawned medal was collected.
func payout() -> int:
	var total := _collected * PAYOUT_MULT
	if _spawned > 0 and _collected_count >= _spawned:
		total += PERFECT_BONUS
	return total


## Whether this run has already spent its one bonus stage.
func used_this_run() -> bool:
	return _used_this_run


## Clears the once-per-run trigger and every tally. Call for a fresh run.
func reset_run() -> void:
	_used_this_run = false
	_started = false
	_active = false
	_start_s = 0.0
	_spawned = 0
	_collected = 0
	_collected_count = 0
