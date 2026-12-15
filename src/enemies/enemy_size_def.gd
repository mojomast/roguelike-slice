class_name EnemySizeDef
extends Resource
## One enemy size tier (data/enemy_sizes/<id>.tres). Every number a brute,
## elite or giant needs lives here; code only reads it.

enum Bar { NEVER, DAMAGED, ALWAYS }

@export var id: StringName
@export var display_name: String
## Ordering for "can eat" and lane checks. 0 is a normal enemy.
@export var tier_rank: int = 1
## Compared with EnemyDef.size_cap: 1 brute, 2 giant (0 = elite, never rolled).
@export var cap_level: int = 1
@export var scale_min: float = 1.3
@export var scale_max: float = 1.6

@export_group("Stats")
@export var hp_mult: float = 2.0
## Multiplies Entity.tempo: movement and fire cadence together.
@export var tempo_mult: float = 0.9
@export var points_mult: float = 2.0
## Scrap banked on a kill (ScrapEconomy.earn, reason "size").
@export var scrap: int = 2
## Skip this tier when def.hp * hp_mult would exceed it (0 = no limit).
@export var max_total_hp: float = 0.0
@export var tint: Color = Color.WHITE

@export_group("Roll")
@export var min_rank: float = 0.0
## Sector seconds before this tier may roll (the opening stays plain).
@export var min_time: float = 12.0
## If none of this tier has spawned by then, the next eligible spawn is
## this tier (0 = no guarantee). Keeps footage and short sectors honest.
@export var force_after: float = 0.0
@export var chance_base: float = 0.06
@export var chance_per_rank: float = 0.02
@export var chance_cap: float = 0.25

@export_group("Lanes")
## Most of this tier alive at once.
@export var max_alive: int = 2
## Seconds since the last spawn of this tier before another may roll.
@export var min_gap: float = 3.0

@export_group("Presentation")
## Spawn at this fraction of full scale, then ease up over grow_time.
@export var spawn_scale: float = 0.6
@export var grow_time: float = 0.4
@export var pulse_amp: float = 0.03
@export var pulse_hz: float = 1.1
## Hitbox grows by (scale - 1) * hitbox_fit, so big art stays slightly forgiving.
@export var hitbox_fit: float = 0.85
@export var max_hitbox_radius: float = 64.0
## Hit flash is heavier than a normal enemy's: the def's hit_flash times
## flash_strength, never below flash_floor, held for flash_time seconds.
@export var flash_strength: float = 1.4
@export var flash_floor: float = 0.85
@export var flash_time: float = 0.12
## Pin nearest-neighbour filtering on every sprite so scaling stays crisp.
@export var nearest_filter: bool = true
@export var bar: Bar = Bar.DAMAGED
@export var death_vfx: StringName = &""
## Extra death effect plays this many times beyond the def's own.
@export var death_vfx_extra: int = 0
@export var gib_mult: float = 1.5
@export var death_shake: float = 0.0
@export var death_hitstop: int = 0

@export_group("Anger")
## Enrages below this HP fraction (0 = never).
@export var anger_hp_fraction: float = 0.4
@export var anger_tempo_mult: float = 1.3
@export var anger_scale_bump: float = 0.05
@export var anger_tint: Color = Color(1.0, 0.55, 0.5)
## Seconds for scale, tint and tempo to ease to the angry state.
@export var anger_tween: float = 0.45

@export_group("Devour")
@export var eats: bool = false
## Prey must sit within this many pixels beyond both hitbox radii.
@export var eat_reach: float = 14.0
@export var eat_max: int = 2
@export var eat_cooldown: float = 2.5
## Prey must be at least this many tiers below the eater.
@export var eat_tier_gap: int = 1
## Prey above this base HP is too big a mouthful.
@export var eat_max_prey_hp: float = 4.0
## Fraction of the prey's max HP the eater heals.
@export var eat_heal: float = 0.5
## Each meal grows the eater by this (capped at scale_max * eat_growth_cap).
@export var eat_growth: float = 0.06
@export var eat_growth_cap: float = 1.15
## Seconds a meal's growth takes to play out, plus a brief gulp swell.
@export var eat_tween: float = 0.4
@export var eat_punch: float = 0.1
@export var eat_punch_time: float = 0.3
@export var buff_time: float = 4.0
@export var buff_tempo_mult: float = 1.15


func chance_for(rank: float, time: float) -> float:
	if rank < min_rank or time < min_time:
		return 0.0
	return minf(chance_cap, chance_base + chance_per_rank * (rank - min_rank))


## Maps u in [0, 1] onto the scale band.
func scale_for(u: float) -> float:
	return lerpf(scale_min, scale_max, clampf(u, 0.0, 1.0))
