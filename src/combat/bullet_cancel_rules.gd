class_name BulletCancelRules
extends RefCounted
## Pure scoring rules for cancelling enemy bullets, Gradius-style. Callers pass
## the bullets they want to wipe as plain dictionaries ({kind: String, pos:
## Vector2}) plus the reason and the current chain; the rules decide which
## bullets are exempt, what each cancelled bullet pays, and where the small
## score pickups spawn. No node tree, clock or RNG is used.

## Points each cancelled bullet pays, keyed by cancel reason.
const REASON_VALUES := {
	"phase_end": 100,
	"bomb": 50,
	"parry": 150,
}
## Points paid for a reason that is not in REASON_VALUES.
const DEFAULT_VALUE := 100
## Bullet kinds that can never be cancelled and come back in `kept`.
const EXEMPT := ["laser"]
## Added to the cancel multiplier per chain step.
const CHAIN_STEP := 0.25
## Upper bound on the chain multiplier.
const CHAIN_CAP := 4.0
## Most score pickups a single cancel can spawn.
const MAX_SPAWNS := 8


## Cancels every non-exempt bullet in `bullets`. Returns
## {cancelled: int, points: int, spawns: Array[Vector2], kept: Array}.
static func cancel(bullets: Array, reason: String, chain: int) -> Dictionary:
	var base := int(REASON_VALUES.get(reason, DEFAULT_VALUE))
	var mult := chain_multiplier(chain)
	var cancelled := 0
	var kept: Array = []
	var positions: Array[Vector2] = []
	for entry in bullets:
		if not (entry is Dictionary):
			continue
		var bullet: Dictionary = entry
		var kind: String = String(bullet.get("kind", ""))
		if kind in EXEMPT:
			kept.append(bullet)
			continue
		var pos: Vector2 = bullet.get("pos", Vector2.ZERO)
		positions.append(pos)
		cancelled += 1
	var points := int(round(float(cancelled) * float(base) * mult))
	return {
		"cancelled": cancelled,
		"points": points,
		"spawns": _sample_spawns(positions, MAX_SPAWNS),
		"kept": kept,
	}


## Cancel multiplier for a `chain` of consecutive cancels, capped at CHAIN_CAP.
static func chain_multiplier(chain: int) -> float:
	return minf(1.0 + float(maxi(chain, 0)) * CHAIN_STEP, CHAIN_CAP)


## Evenly samples at most `max_spawns` positions, spread across the whole list.
static func _sample_spawns(positions: Array[Vector2], max_spawns: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if positions.is_empty() or max_spawns <= 0:
		return out
	var n := mini(positions.size(), max_spawns)
	var total := positions.size()
	for i in n:
		var idx := int(floor(float(i) * float(total) / float(n)))
		out.append(positions[idx])
	return out
