class_name TypingBossPhase
extends RefCounted
## Pure state of one boss typing phase: the phrase timer, the damage words
## completed and the phrase currently shown. The later boss runtime owns nodes,
## input and visuals; this class only advances numbers. Deterministic: no RNG,
## no Time/OS calls.

var _phase: TypingPhaseDef
var _rules: Dictionary = {}
var _elapsed := 0.0
var _timer_bonus := 0.0
var _damage_words := 0
var _bonus_words := 0
var _timed_out := false


## Stores the phase, resolves its mechanic rules and starts it.
func setup(phase: TypingPhaseDef) -> void:
	_phase = phase
	_rules = TypingMechanicRules.rules_for(_mechanic())
	start()


## Starts (or restarts) the phase from zero progress.
func start() -> void:
	_elapsed = 0.0
	_timer_bonus = 0.0
	_damage_words = 0
	_bonus_words = 0
	_timed_out = false


## Advances the phrase clock. Once the timer reaches zero the phase stays
## timed out until start() or restart_phrase() clears it.
func step(dt: float) -> void:
	if _phase == null:
		return
	_elapsed += maxf(dt, 0.0)
	if remaining_time() <= 0.0:
		_timed_out = true


## Records one typed damage word and grants the mechanic's per-word time.
func word_done() -> void:
	if _phase == null:
		return
	_damage_words += 1
	_timer_bonus += float(_rules.get("timer_bonus", 0.0))


## Records one bonus word. Bonus words feed the combo, not damage or progress.
func bonus_done() -> void:
	if _phase == null:
		return
	_bonus_words += 1


## Seconds left before the current phrase fails.
func remaining_time() -> float:
	if _phase == null:
		return 0.0
	return maxf(_allowed_time() - _elapsed, 0.0)


## True once the phrase clock has reached zero.
func timed_out() -> bool:
	return _timed_out


## Resets the phrase clock after a fail pattern but keeps typed-word progress.
func restart_phrase() -> void:
	_elapsed = 0.0
	_timed_out = false


## True when enough damage words have been typed across every pass.
func done() -> bool:
	if _phase == null:
		return false
	var needed := TypingMechanicRules.words_needed(_rules, _phase.words_per_phase)
	return _damage_words >= needed


## Fraction of the boss's max hp dealt so far, capped at 1.0.
func damage_dealt() -> float:
	if _phase == null:
		return 0.0
	return minf(float(_damage_words) * _phase.damage_per_word, 1.0)


## Index into phase.phrases for the current word, cycling across passes.
func phrase_index() -> int:
	if _phase == null or _phase.phrases.is_empty():
		return 0
	return posmod(_damage_words, _phase.phrases.size())


## The phrase the player is typing now, or "" when the phase lists none.
func current_phrase() -> String:
	if _phase == null or _phase.phrases.is_empty():
		return ""
	return _phase.phrases[phrase_index()]


## Bonus words recorded this phase; they count for combo only.
func bonus_words_done() -> int:
	return _bonus_words


func _mechanic() -> int:
	if _phase == null:
		return TypingPhaseDef.Mechanic.NONE
	return int(_phase.mechanic)


func _allowed_time() -> float:
	var base_time: float = _phase.phrase_time + _timer_bonus
	return TypingMechanicRules.phrase_time_at(_rules, base_time, _elapsed)
