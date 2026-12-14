class_name EndlessPool
extends RefCounted
## WIRE-ENDLESS-VARIETY: pure selection rules for endless-mode enemies and bosses.
##
## No scene tree, node or gameplay RNG is touched here. Callers pass a 0..1 roll
## drawn from a meta RNG so a wave is reproducible. Waves are 1-based: the first
## endless wave is 1. Waves 1-2 keep the pre-existing grunt-only spawn, then the
## swarm, heavy and elite pools unlock in that order.
##
## pick_enemy_ids() returns the unlocked variant ids, round-robined across the
## unlocked tiers so a small wave still meets one of each tier. An empty array
## means "use the stage grunt".

const SWARM_IDS: Array[StringName] = [
	&"dart_swarm",
	&"swarmling_pack",
	&"rubber_drone_swarm",
]
const HEAVY_IDS: Array[StringName] = [
	&"vein_crawler_heavy",
	&"slag_spitter_heavy",
	&"bomber_heavy",
]
const ELITE_IDS: Array[StringName] = [
	&"hornet_elite",
	&"ink_blot_elite",
	&"lancer_elite",
	&"plasma_cell_elite",
	&"forge_drone_elite",
	&"sniper_elite",
]

## First wave (1-based) at which each tier joins the mix.
const WAVE_SWARM := 3
const WAVE_HEAVY := 6
const WAVE_ELITE := 9

## Boss waves land on every BOSS_EVERY-th wave; every second one is the Twin Lattice.
const BOSS_EVERY := 5
const TWIN_LATTICE_PATH := "res://data/bosses/twin_lattice.tres"


## Every variant id the pool can return, in unlock order.
static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.append_array(SWARM_IDS)
	ids.append_array(HEAVY_IDS)
	ids.append_array(ELITE_IDS)
	return ids


## Variant ids unlocked on this wave, tier-ordered and rotated by the roll.
## An empty result means the caller keeps spawning the stage grunt.
static func pick_enemy_ids(wave_index: int, rng_value: float) -> Array[StringName]:
	var wave := maxi(wave_index, 1)
	var tiers: Array = []
	if wave >= WAVE_SWARM:
		tiers.append(_rotated(SWARM_IDS, rng_value))
	if wave >= WAVE_HEAVY:
		tiers.append(_rotated(HEAVY_IDS, rng_value))
	if wave >= WAVE_ELITE:
		tiers.append(_rotated(ELITE_IDS, rng_value))
	var picked: Array[StringName] = []
	if tiers.is_empty():
		return picked
	var longest := 0
	for tier_any in tiers:
		var tier: Array = tier_any
		longest = maxi(longest, tier.size())
	for i in longest:
		for tier_any in tiers:
			var tier: Array = tier_any
			if i < tier.size():
				picked.append(tier[i])
	return picked


## Boss path for a wave, or "" to keep the stage boss. The second boss wave,
## fourth boss wave and so on use the Twin Lattice.
static func pick_boss_path(wave_index: int) -> String:
	var wave := maxi(wave_index, 1)
	if wave % BOSS_EVERY != 0:
		return ""
	var boss_ordinal := wave / BOSS_EVERY
	return TWIN_LATTICE_PATH if boss_ordinal % 2 == 0 else ""


static func _rotated(ids: Array[StringName], rng_value: float) -> Array[StringName]:
	var rotated: Array[StringName] = []
	if ids.is_empty():
		return rotated
	var roll := clampf(rng_value, 0.0, 0.999999)
	var offset := int(floor(roll * float(ids.size())))
	for i in ids.size():
		rotated.append(ids[(i + offset) % ids.size()])
	return rotated
