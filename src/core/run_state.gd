class_name RunState
extends RefCounted
## Everything that persists across rounds in one run, plus the difficulty
## curve. Pure data: the RunController node drives it.

enum Outcome { CONTINUE, CLEARED, FAILED }

const TOTAL_ROUNDS := 5
const TARGETS: Array[int] = [60, 150, 300, 520, 850]
const BASE_ROUND_TIME := 20.0

var run_seed: int
var round_index := 0
var modifier_ids: Array[StringName] = []
var modifiers: Array[ModifierDef] = []
var total_score := 0
var stats := {"foods": 0, "max_combo": 0, "kills": 0, "rounds_cleared": 0}

var _offer_rng: SeededRng


func _init(p_seed: int) -> void:
	run_seed = p_seed
	_offer_rng = SeededRng.new(SeededRng.derive(p_seed, "offers"))


func is_final_round() -> bool:
	return round_index >= TOTAL_ROUNDS - 1


func target_for(index: int) -> int:
	if index < TARGETS.size():
		return TARGETS[index]
	return TARGETS.back() + (index - TARGETS.size() + 1) * 500


func time_limit_for(index: int, rules: RuleSet) -> float:
	return BASE_ROUND_TIME + 2.0 * index + rules.f("bonus_time")


func ticks_per_second_for(index: int) -> float:
	return 7.0 + 0.6 * index


func enemy_count_for(index: int) -> int:
	return index


func rules() -> RuleSet:
	return RuleSet.from_modifiers(modifiers)


func build_round() -> RoundSim:
	var layout := ArenaGenerator.generate(run_seed, round_index, enemy_count_for(round_index))
	var sim_seed := SeededRng.derive(run_seed, "sim:%d" % round_index)
	return RoundSim.new(layout, rules(), sim_seed, round_index, ticks_per_second_for(round_index))


## A round clears the moment the score reaches the target; it fails on death
## or when the clock runs out first.
static func round_outcome(sim: RoundSim, time_left: float, target: int) -> Outcome:
	if not sim.alive:
		return Outcome.FAILED
	if sim.score >= target:
		return Outcome.CLEARED
	if time_left <= 0.0:
		return Outcome.FAILED
	return Outcome.CONTINUE


func roll_offer(registry: ModifierRegistry, count: int = 3) -> Array[ModifierDef]:
	return registry.roll_offer(_offer_rng, modifier_ids, count)


func add_modifier(def: ModifierDef) -> void:
	modifier_ids.append(def.id)
	modifiers.append(def)


## Folds a finished round's numbers into run stats.
func record_round(sim: RoundSim, cleared: bool) -> void:
	total_score += sim.score
	stats.foods += sim.foods_eaten
	stats.kills += sim.kills
	stats.max_combo = maxi(stats.max_combo, sim.max_combo)
	if cleared:
		stats.rounds_cleared += 1


func advance() -> void:
	round_index += 1
