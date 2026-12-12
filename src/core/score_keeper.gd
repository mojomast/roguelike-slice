class_name ScoreKeeper
extends RefCounted
## Score = base points x chain multiplier x score_mult. Kills inside the
## chain window extend the chain; grazes and bullet cancels pay a little.

const CHAIN_STEP := 0.2
const CHAIN_CAP := 8.0
const GRAZE_POINTS := 40
const CANCEL_POINTS := 10

var score := 0
var chain := 0
var max_chain := 0
var _chain_timer := 0.0


func multiplier() -> float:
	return minf(CHAIN_CAP, 1.0 + chain * CHAIN_STEP)


## Returns the points awarded.
func add_kill(base_points: int, rules: RuleSet) -> int:
	chain += 1
	max_chain = maxi(max_chain, chain)
	_chain_timer = rules.f("chain_window")
	var pts := int(round(base_points * multiplier() * rules.f("score_mult")))
	score += pts
	_announce(base_points)
	return pts


func add_graze(n: int, rules: RuleSet) -> void:
	score += int(GRAZE_POINTS * n * rules.f("score_mult"))
	_announce(GRAZE_POINTS)


func add_cancel(n: int, rules: RuleSet) -> void:
	score += int(CANCEL_POINTS * n * multiplier() * rules.f("score_mult"))
	_announce(CANCEL_POINTS)


## Overflow capsules pay their rule value times score_mult (no chain, like
## grazes). Returns the points awarded.
func add_overflow(points: int, rules: RuleSet) -> int:
	var pts := int(points * rules.f("score_mult"))
	score += pts
	_announce(points)
	return pts


func tick(dt: float) -> void:
	if chain > 0:
		_chain_timer -= dt
		if _chain_timer <= 0.0:
			chain = 0
			_announce(0)


func _announce(base_points: int) -> void:
	EventBus.score_changed.emit(score, base_points, multiplier(), chain)
