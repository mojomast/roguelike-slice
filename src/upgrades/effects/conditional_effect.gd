class_name ConditionalEffect
extends Resource

enum Trigger { ON_KILL, ON_GRAZE, ON_HIT_TAKEN, ON_CAPSULE, EVERY_N_SECONDS }
enum StackMode { REFRESH, ADD, INDEPENDENT }

const CONDITION_MIN_CHAIN := &"min_chain"
const CONDITION_MAX_SHIELD_HITS := &"max_shield_hits"
const CONDITION_MIN_LIVES := &"min_lives"
const CONDITION_BELOW_HP_RATIO := &"below_hp_ratio"
const CONDITION_EVERY_N_SECONDS := &"every_n_seconds"
const CONTEXT_CHAIN := &"chain"
const CONTEXT_SHIELD_HITS := &"shield_hits"
const CONTEXT_LIVES := &"lives"
const CONTEXT_HP_RATIO := &"hp_ratio"
const CONTEXT_HP := &"hp"
const CONTEXT_MAX_HP := &"max_hp"

@export var id: StringName
@export var trigger: Trigger = Trigger.ON_KILL
@export var condition: Dictionary = {}
@export var rule_deltas: Dictionary = {}
@export var duration_s: float = 1.0
@export var max_stacks: int = 1
@export var stack_mode: StackMode = StackMode.REFRESH


func unknown_rule_keys() -> PackedStringArray:
	var unknown := PackedStringArray()
	for key: Variant in rule_deltas:
		if not RuleSet.DEFAULTS.has(key):
			unknown.append(String(key))
	return unknown


func conditions_met(ctx: Dictionary) -> bool:
	if condition.has(CONDITION_MIN_CHAIN):
		var chain: float = float(ctx.get(CONTEXT_CHAIN, -INF))
		if chain < float(condition[CONDITION_MIN_CHAIN]):
			return false
	if condition.has(CONDITION_MAX_SHIELD_HITS):
		var shield_hits: float = float(ctx.get(CONTEXT_SHIELD_HITS, INF))
		if shield_hits > float(condition[CONDITION_MAX_SHIELD_HITS]):
			return false
	if condition.has(CONDITION_MIN_LIVES):
		var lives: float = float(ctx.get(CONTEXT_LIVES, -INF))
		if lives < float(condition[CONDITION_MIN_LIVES]):
			return false
	if condition.has(CONDITION_BELOW_HP_RATIO):
		var hp_ratio: float = float(ctx.get(CONTEXT_HP_RATIO, INF))
		if not ctx.has(CONTEXT_HP_RATIO) and ctx.has(CONTEXT_HP) and ctx.has(CONTEXT_MAX_HP):
			var max_hp: float = float(ctx[CONTEXT_MAX_HP])
			hp_ratio = float(ctx[CONTEXT_HP]) / max_hp if max_hp > 0.0 else INF
		if hp_ratio >= float(condition[CONDITION_BELOW_HP_RATIO]):
			return false
	return true


func timer_interval() -> float:
	return maxf(0.0, float(condition.get(CONDITION_EVERY_N_SECONDS, 0.0)))
