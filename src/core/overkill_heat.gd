class_name OverkillHeat
extends RefCounted
## How far a strong gun pushes the field back. A baseline gun (no extra
## weave copies, damage and fire rate at 1) stays at 1, so a new player is
## on the authored sector. Surplus firepower raises enemy HP and, more
## gently, the spawn rate. Both are capped, so a stacked build is still
## clearly stronger than the sector it is fighting.

## A full weave at one copy is the gun. Kind caps keep that around a dozen
## layers, so only copies past the first, or a stack past this, count as surplus.
const QUIET_LAYERS := 12
## Each extra copy, or each layer past QUIET_LAYERS, multiplies offense.
const COPY_WEIGHT := 0.12
## Share of surplus offense that becomes enemy HP. The rest stays as
## the feeling of being ahead.
const HP_CATCHUP := 0.08
const HP_CAP := 1.35
## Spawn pressure follows HP, and stops well short of emptying the timeline.
const SPAWN_CATCHUP := 0.20
const SPAWN_CAP := 1.08


static func offense(damage_mult: float, fire_rate_mult: float, layer_count: int, extra_copies: int) -> float:
	var extra := extra_copies + maxi(0, layer_count - QUIET_LAYERS)
	var weave := 1.0 + COPY_WEIGHT * float(extra)
	return maxf(0.0, damage_mult) * maxf(0.0, fire_rate_mult) * weave


static func hp_scale(offense: float) -> float:
	var surplus := maxf(0.0, offense - 1.0)
	return clampf(1.0 + surplus * HP_CATCHUP, 1.0, HP_CAP)


static func spawn_scale(hp: float) -> float:
	return clampf(1.0 + maxf(0.0, hp - 1.0) * SPAWN_CATCHUP, 1.0, SPAWN_CAP)
