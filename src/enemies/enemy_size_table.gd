class_name EnemySizeTable
extends Resource
## The tier list and the global limits (data/enemy_sizes/size_table.tres).

const DEFAULT_PATH := "res://data/enemy_sizes/size_table.tres"

static var _default: EnemySizeTable

@export var tiers: Array[EnemySizeDef] = []
## Brutes, elites and giants alive together.
@export var max_big_alive: int = 3
## Auto eligibility (EnemyDef.size_cap = -1): too weak or already heavy.
@export var auto_min_hp: float = 1.0
@export var auto_max_hp: float = 12.0
@export var auto_max_radius: float = 26.0
## Giants need a base def at least this sturdy and no wider than this.
@export var giant_min_hp: float = 1.4
@export var giant_max_radius: float = 22.0
## Lane rules: a big enemy within this x distance shares the player's lane.
@export var lane_window_x: float = 520.0
## Open vertical gap kept between two bigs, and to a screen edge.
@export var lane_clearance: float = 96.0
## Bigs may not cover more than this fraction of the arena height in a window.
@export var lane_max_block: float = 0.55
@export var edge_margin: float = 24.0


static func default() -> EnemySizeTable:
	if _default == null:
		_default = load(DEFAULT_PATH) as EnemySizeTable
	return _default


func tier(id: StringName) -> EnemySizeDef:
	for t in tiers:
		if t != null and t.id == id:
			return t
	return null


## Highest tier rank the def may roll (0 = never sized).
func cap_for(def: EnemyDef) -> int:
	if def == null:
		return 0
	if def.size_cap >= 0:
		return def.size_cap
	if def.scene != null:
		return 0
	if def.hp <= auto_min_hp or def.hp > auto_max_hp or def.hitbox_radius > auto_max_radius:
		return 0
	if def.hp >= giant_min_hp and def.hitbox_radius <= giant_max_radius:
		return 2
	return 1


## Most arena-height a lone tier of this scale needs (radius, with the cap).
func radius_for(def: EnemyDef, t: EnemySizeDef, scale: float) -> float:
	return minf(def.hitbox_radius * (1.0 + (scale - 1.0) * t.hitbox_fit), t.max_hitbox_radius)
