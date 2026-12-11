class_name DropTable
extends Resource
## What an entity may drop when destroyed. `chance` is rolled first (plus
## the rule bonus), then one pickup id is picked by weight.

@export var chance: float = 0.0
@export var pickups: Array[StringName] = [&"capsule"]
@export var weights: PackedFloat32Array = PackedFloat32Array([1.0])


## Returns the pickup id to drop, or &"" for nothing.
func roll(rng: SeededRng, bonus: float = 0.0) -> StringName:
	if pickups.is_empty() or not rng.chance(clampf(chance + bonus, 0.0, 1.0)):
		return &""
	var w: Array = []
	for i in pickups.size():
		w.append(weights[i] if i < weights.size() else 1.0)
	return rng.weighted_pick(pickups, w)
