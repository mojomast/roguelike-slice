class_name TypingRewards
extends RefCounted
## Tracks which typing-mode combo tier rewards were already granted in the
## current segment. Pure bookkeeping: the table is data (TypingRewardDef
## resources) and applying the rewards to the world is a later ticket.
## Deterministic: no RNG, no Time/OS calls.

const DIR := "res://data/typing/rewards"

## Tiers already granted in this segment, tier -> true.
var _granted := {}


## The five shipped tiers, ordered by tier. Resources are loaded fresh so a
## caller never observes another instance's state; the array is never empty in
## a valid checkout.
static func load_table() -> Array[TypingRewardDef]:
	var out: Array[TypingRewardDef] = []
	for res in ResourceDirectory.load_all(DIR):
		if res is TypingRewardDef:
			out.append(res as TypingRewardDef)
	out.sort_custom(func(a: TypingRewardDef, b: TypingRewardDef) -> bool:
		return a.tier < b.tier)
	return out


## Clears the granted set, for example when a new segment starts.
func reset() -> void:
	_granted.clear()


## Returns the reward defs for every tier in old_tier+1 .. new_tier that has not
## been granted yet, and marks them granted. Dropping or holding a tier returns
## an empty array and grants nothing.
func on_tier_changed(old_tier: int, new_tier: int) -> Array[TypingRewardDef]:
	var out: Array[TypingRewardDef] = []
	if new_tier <= old_tier:
		return out
	for def in load_table():
		if def.tier <= old_tier or def.tier > new_tier:
			continue
		if _granted.has(def.tier):
			continue
		_granted[def.tier] = true
		out.append(def)
	return out


## Tiers granted in this segment, ascending.
func granted_tiers() -> PackedInt32Array:
	var out := PackedInt32Array()
	var tiers: Array = _granted.keys()
	tiers.sort()
	for tier_any in tiers:
		out.append(int(tier_any))
	return out


## Every unique ABILITY word across the table, in table order. Each one must
## exist in the abilities bank (data/typing/words/abilities.tres).
static func ability_words() -> PackedStringArray:
	var out := PackedStringArray()
	for def in load_table():
		for reward in def.rewards:
			if int(reward.get("kind", -1)) != TypingRewardDef.Kind.ABILITY:
				continue
			var word := String(reward.get("ability", ""))
			if word.is_empty() or out.has(word):
				continue
			out.append(word)
	return out
