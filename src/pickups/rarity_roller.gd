class_name RarityRoller
extends RefCounted
## Standalone loot rarity selection for capsule drops.
## Weights live in BASE_WEIGHTS. `luck` moves weight off COMMON into the higher
## tiers, `depth` raises a floor under RARE+ so late sectors cannot dry up, and
## the pity counter forces RARE+ after `pity_after` low rolls in a row. All
## randomness is injected as a seeded RandomNumberGenerator, so a run replays.

enum Tier { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

const BASE_WEIGHTS: Dictionary = {
	Tier.COMMON: 60.0,
	Tier.UNCOMMON: 25.0,
	Tier.RARE: 10.0,
	Tier.EPIC: 4.0,
	Tier.LEGENDARY: 1.0,
}

const ALL_TIERS: Array[int] = [
	Tier.COMMON, Tier.UNCOMMON, Tier.RARE, Tier.EPIC, Tier.LEGENDARY,
]
const HIGH_TIERS: Array[int] = [Tier.UNCOMMON, Tier.RARE, Tier.EPIC, Tier.LEGENDARY]
const FLOOR_TIERS: Array[int] = [Tier.RARE, Tier.EPIC, Tier.LEGENDARY]

## Share of COMMON weight moved per point of luck (capped by LUCK_MAX).
const LUCK_TRANSFER := 0.30
const LUCK_MAX := 2.0
## Floor under RARE+ grows by this much per depth, up to DEPTH_FLOOR_CAP.
const DEPTH_FLOOR_GAIN := 0.6
const DEPTH_FLOOR_CAP := 20.0
## Lowest tier a pity roll may land on, and the default streak that triggers it.
const PITY_MIN_TIER := Tier.RARE
const DEFAULT_PITY_AFTER := 12

## Consecutive COMMON/UNCOMMON rolls that trigger a forced RARE+. 0 disables.
var pity_after: int = DEFAULT_PITY_AFTER
## Current consecutive COMMON/UNCOMMON count; resets on any RARE+ roll.
var pity_streak: int = 0


## Normalised tier probabilities for the given luck and depth, keyed by Tier.
## Values sum to 1.0 and every tier stays above zero. For HUD display.
func weights_for(luck: float, depth: int) -> Dictionary:
	var weights: Dictionary = BASE_WEIGHTS.duplicate()
	var high_total := 0.0
	for tier: int in HIGH_TIERS:
		high_total += float(BASE_WEIGHTS[tier])
	var base_common: float = float(BASE_WEIGHTS[Tier.COMMON])
	var transfer := base_common * clampf(luck, 0.0, LUCK_MAX) * LUCK_TRANSFER
	weights[Tier.COMMON] = base_common - transfer
	for tier: int in HIGH_TIERS:
		var base: float = float(BASE_WEIGHTS[tier])
		weights[tier] = base + transfer * base / high_total

	var floor: float = minf(float(maxi(depth, 0)) * DEPTH_FLOOR_GAIN, DEPTH_FLOOR_CAP)
	var total := 0.0
	for tier: int in ALL_TIERS:
		var weight: float = float(weights[tier])
		if FLOOR_TIERS.has(tier):
			weight = maxf(weight, floor)
		weights[tier] = weight
		total += weight
	if total <= 0.0:
		return BASE_WEIGHTS.duplicate()
	for tier: int in ALL_TIERS:
		weights[tier] = float(weights[tier]) / total
	return weights


## Rolls one Tier. Consumes exactly one number from `rng`.
func roll(rng: RandomNumberGenerator, luck: float = 0.0, depth: int = 0) -> int:
	var weights := weights_for(luck, depth)
	var tier := _pick(rng, weights)
	if pity_after > 0 and pity_streak >= pity_after and tier < PITY_MIN_TIER:
		tier = PITY_MIN_TIER
	if tier >= PITY_MIN_TIER:
		pity_streak = 0
	else:
		pity_streak += 1
	return tier


## Pity state for a run save. Roll-independent.
func to_dict() -> Dictionary:
	return {
		"pity_after": pity_after,
		"pity_streak": pity_streak,
	}


## Restores the state written by to_dict(). Missing keys keep current values.
func from_dict(data: Dictionary) -> void:
	pity_after = int(data.get("pity_after", pity_after))
	pity_streak = maxi(int(data.get("pity_streak", pity_streak)), 0)


static func tier_name(tier: int) -> String:
	if tier < 0 or tier >= ALL_TIERS.size():
		return "?"
	return str(Tier.keys()[tier]).capitalize()


func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> int:
	var target := rng.randf()
	var accumulated := 0.0
	for tier: int in ALL_TIERS:
		accumulated += float(weights[tier])
		if target < accumulated:
			return tier
	return Tier.LEGENDARY
