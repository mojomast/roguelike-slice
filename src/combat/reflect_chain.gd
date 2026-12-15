class_name ReflectChain
extends RefCounted
## Deterministic parry-reflect chain model. Callers pass absolute seconds in,
## so the chain never reads a clock or RNG and stays fixed-step safe.
## Every reflected parry extends the chain; a whiff or CHAIN_WINDOW_S without
## a reflect starts the next reflect back at chain 1.

## Seconds after the last reflect before the chain expires.
const CHAIN_WINDOW_S := 3.0
## Multiplier added per extra link beyond the first.
const CHAIN_STEP := 0.25
## Multiplier at chain 1.
const BASE_MULT := 1.0
## Upper bound on the chain multiplier.
const MAX_MULT := 3.0
## Return-shot damage multiplier for a perfect reflect.
const PERFECT_DAMAGE_MULT := 1.5
## Return-shot damage multiplier for a normal reflect.
const NORMAL_DAMAGE_MULT := 1.0
## Fixed simulation frames of hit-stop granted by a perfect reflect.
const PERFECT_HITSTOP_FRAMES := 3
## Energy granted by a perfect reflect.
const PERFECT_ENERGY := 10
## Charge acceleration in seconds granted by a perfect reflect.
const PERFECT_CHARGE_ACCEL_S := 0.15
## Base bonus score for a perfect reflect, scaled by the chain multiplier.
const PERFECT_BONUS_SCORE := 50

var chain := 0
var best := 0
var last_reflect_s := 0.0


## Records a reflect at `now_s` and returns the feedback payload:
## {chain, multiplier, damage_mult, hitstop_frames, energy,
##  charge_accel_s, bonus_score}. Normal reflects keep gameplay rewards at
## their pre-chain values.
func note_reflect(now_s: float, perfect: bool) -> Dictionary:
	tick(now_s)
	chain += 1
	best = maxi(best, chain)
	last_reflect_s = now_s
	var mult := multiplier()
	var payload: Dictionary = {
		"chain": chain,
		"multiplier": mult,
		"damage_mult": NORMAL_DAMAGE_MULT,
		"hitstop_frames": 0,
		"energy": 0,
		"charge_accel_s": 0.0,
		"bonus_score": 0,
	}
	if perfect:
		payload["damage_mult"] = PERFECT_DAMAGE_MULT
		payload["hitstop_frames"] = PERFECT_HITSTOP_FRAMES
		payload["energy"] = PERFECT_ENERGY
		payload["charge_accel_s"] = PERFECT_CHARGE_ACCEL_S
		payload["bonus_score"] = int(round(float(PERFECT_BONUS_SCORE) * mult))
	return payload


## A whiff breaks the chain immediately. The next reflect starts at chain 1.
func note_miss() -> void:
	chain = 0
	last_reflect_s = 0.0


## Expires the chain once CHAIN_WINDOW_S has passed since the last reflect.
func tick(now_s: float) -> void:
	if chain > 0 and (now_s - last_reflect_s) >= CHAIN_WINDOW_S:
		chain = 0


func multiplier() -> float:
	return multiplier_for(chain)


static func multiplier_for(n: int) -> float:
	if n <= 0:
		return BASE_MULT
	return minf(BASE_MULT + CHAIN_STEP * float(n - 1), MAX_MULT)
