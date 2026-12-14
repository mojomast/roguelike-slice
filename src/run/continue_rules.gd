class_name ContinueRules
extends RefCounted
## CONTINUE-1: standalone arcade-style continue-screen rules.
##
## A game over opens a short countdown during which the player may continue.
## Each accepted continue restores a fixed number of lives and resets the score
## to zero with the continue count in the last digit, the classic arcade trick.
## A limited number of continues are allowed per run, and using any of them
## taints the run so it no longer qualifies for the leaderboard.
##
## Pure state and arithmetic: callers pass the current time in seconds and own
## all presentation. No scene tree, no Time/global RNG.

## Seconds the offer stays open after a game over.
const COUNTDOWN_S := 10.0
## Lives a successful continue grants.
const CONTINUE_LIVES := 3
## Continues allowed in one run before the offer stops working.
const MAX_CONTINUES := 3
## Largest last digit the reset score records (the continue counter is 1-based).
const MAX_SCORE_DIGIT := 9

## How many continues this run may spend. The default is MAX_CONTINUES;
## Story adds one on top. Callers that never touch this keep the stock limit.
var continue_limit := MAX_CONTINUES

var _continue_open := false
var _game_over_at := 0.0
var _score := 0
var _continues_used := 0


## Records a game over and starts the continue countdown. Never spends a
## continue; the used count only changes on a successful accept().
func on_game_over(now_s: float, score: int) -> void:
	_continue_open = true
	_game_over_at = now_s
	_score = maxi(0, score)


## Whole seconds left on the countdown, from COUNTDOWN_S down to 0. Returns 0
## when no offer is open.
func seconds_left(now_s: float) -> int:
	if not _continue_open:
		return 0
	var remaining := COUNTDOWN_S - (now_s - _game_over_at)
	if remaining <= 0.0:
		return 0
	return clampi(ceili(remaining), 0, int(COUNTDOWN_S))


## True once the open countdown has reached COUNTDOWN_S. A closed or absent
## offer reports false; accept() handles refusal on its own.
func expired(now_s: float) -> bool:
	if not _continue_open:
		return false
	return now_s - _game_over_at >= COUNTDOWN_S


## Spends one continue. Fails when no offer is open, the countdown expired, or
## the run already used MAX_CONTINUES. On success the result carries the granted
## lives, the reset score and the new continue count.
func accept(now_s: float) -> Dictionary:
	if not _continue_open:
		return _refused()
	if expired(now_s):
		_continue_open = false
		return _refused()
	if _continues_used >= continue_limit:
		_continue_open = false
		return _refused()
	_continues_used += 1
	_continue_open = false
	return {
		"ok": true,
		"lives": CONTINUE_LIVES,
		"score": mini(_continues_used, MAX_SCORE_DIGIT),
		"continues_used": _continues_used,
	}


## True once any continue was used, so scores from this run are unranked.
func disqualifies_leaderboard() -> bool:
	return _continues_used > 0


## Continues spent so far in this run.
func continues_used() -> int:
	return _continues_used


## Returns the run to a fresh, ranked state for a new attempt.
func reset_run() -> void:
	_continue_open = false
	_game_over_at = 0.0
	_score = 0
	_continues_used = 0
	continue_limit = MAX_CONTINUES


func _refused() -> Dictionary:
	return {
		"ok": false,
		"lives": 0,
		"score": 0,
		"continues_used": _continues_used,
	}
