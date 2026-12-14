class_name EnemyDevour
extends RefCounted
## Pure prey selection for ally eating. No state, no allocation.


## Nearest legal prey for `eater`, ties by lowest serial. Null if none.
static func find_prey(eater: Entity, tier: EnemySizeDef, eater_radius: float,
		enemies: Array[Entity], bounds: Rect2) -> Entity:
	var best: Entity = null
	var best_d2 := INF
	var eater_rank := tier.tier_rank
	for e in enemies:
		if e == eater or e == null or e.dead or not (e.def is EnemyDef):
			continue
		var def := e.def as EnemyDef
		if def.hp > tier.eat_max_prey_hp:
			continue
		var rank: int = int(e.get_meta(EnemySizeRoller.META_RANK, 0))
		if rank > eater_rank - tier.eat_tier_gap:
			continue
		if not bounds.has_point(e.position):
			continue
		var prey_r: float = float(e.get_meta(EnemySizeRoller.META_RADIUS, def.hitbox_radius))
		var reach := eater_radius + prey_r + tier.eat_reach
		var d2 := e.position.distance_squared_to(eater.position)
		if d2 > reach * reach:
			continue
		if d2 < best_d2 or (is_equal_approx(d2, best_d2) and best != null and e.serial < best.serial):
			best_d2 = d2
			best = e
	return best
