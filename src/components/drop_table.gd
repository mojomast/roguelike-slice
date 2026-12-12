class_name DropTable
extends Resource
## What an entity may drop when destroyed. `medal_chance` is an optional
## independent roll for a medal (0 by default, so existing tables never drop
## one). Then `chance` is rolled (plus the rule bonus) and one pickup id is
## picked by weight.

const MEDAL_ID := &"medal"

@export var chance: float = 0.0
@export var medal_chance: float = 0.0
@export var pickups: Array[StringName] = [&"capsule"]
@export var weights: PackedFloat32Array = PackedFloat32Array([1.0])


## Returns the pickup id to drop, or &"" for nothing.
func roll(rng: SeededRng, bonus: float = 0.0) -> StringName:
	if medal_chance > 0.0 and rng.chance(clampf(medal_chance, 0.0, 1.0)):
		return MEDAL_ID
	if pickups.is_empty() or not rng.chance(clampf(chance + bonus, 0.0, 1.0)):
		return &""
	var w: Array = []
	for i in pickups.size():
		w.append(weights[i] if i < weights.size() else 1.0)
	return rng.weighted_pick(pickups, w)
