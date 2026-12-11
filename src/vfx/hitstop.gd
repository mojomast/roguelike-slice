class_name HitStop
extends RefCounted
## Deterministic hit-stop: a count of simulation ticks to skip. Overlapping
## requests do not stack or cut each other short; the freeze lasts until
## the latest one ends. Capped so big chains never stall the game.

const MAX_TICKS := 8

var frozen_ticks := 0
var total_frozen := 0


func request(ticks: int) -> void:
	frozen_ticks = maxi(frozen_ticks, mini(ticks, MAX_TICKS))


## Call once per simulation tick; true means "skip this tick".
func consume() -> bool:
	if frozen_ticks <= 0:
		return false
	frozen_ticks -= 1
	total_frozen += 1
	return true


func is_frozen() -> bool:
	return frozen_ticks > 0
