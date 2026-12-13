class_name ChargeShotModel
extends RefCounted
## Standalone charge-and-release logic for a hold-to-charge weapon. Holds
## accumulate charge in seconds up to MAX_CHARGE_S; releasing within the short
## OVERCHARGE_WINDOW_S after full applies OVERCHARGE_PENALTY to the top tier.
## Not wired into WeaponDef/WeaponSystem yet; a WIRE ticket does that.
##
## Tier bands are named in seconds at the top so tuning stays data-driven.

## Charge (seconds) needed to reach each tier. The first band is always tier 0.
const TIER_THRESHOLDS_S: Array = [0.0, 0.4, 0.8, 1.2]
## Seconds of holding that count as a full charge (top tier).
const MAX_CHARGE_S := 1.2
## How long past MAX_CHARGE_S a release still counts as a full charge.
const OVERCHARGE_WINDOW_S := 0.25
## Damage multiplier applied to a release that sits in the overcharge window.
const OVERCHARGE_PENALTY := 0.75
## Tier table. release() returns a copy of one row, with tier re-stamped.
const TIERS: Array = [
	{"tier": 0, "damage_mult": 1.0, "width_mult": 1.0, "pierce": 0},
	{"tier": 1, "damage_mult": 1.75, "width_mult": 1.25, "pierce": 0},
	{"tier": 2, "damage_mult": 2.75, "width_mult": 1.6, "pierce": 1},
	{"tier": 3, "damage_mult": 4.0, "width_mult": 2.0, "pierce": 2},
]

var _charge := 0.0
var _charging := false


## Accumulates charge for dt seconds. Clamps at the end of the overcharge
## window so a release always reports a known tier.
func hold(dt: float) -> void:
	if dt <= 0.0:
		return
	_charging = true
	_charge = minf(_charge + dt, MAX_CHARGE_S + OVERCHARGE_WINDOW_S)


## Returns the release payload and resets the model. A copy of the tier row is
## returned so callers cannot mutate TIERS.
func release() -> Dictionary:
	var tier := _tier_for(_charge)
	var row: Dictionary = (TIERS[tier] as Dictionary).duplicate(true)
	row["tier"] = tier
	if is_overcharged():
		row["damage_mult"] = float(row["damage_mult"]) * OVERCHARGE_PENALTY
	cancel()
	return row


## Drops the current charge without firing.
func cancel() -> void:
	_charge = 0.0
	_charging = false


func get_charge() -> float:
	return _charge


func is_charging() -> bool:
	return _charging


func is_charged() -> bool:
	return _charge >= MAX_CHARGE_S


func is_overcharged() -> bool:
	return _charge > MAX_CHARGE_S


func _tier_for(charge: float) -> int:
	var tier := 0
	for i in TIER_THRESHOLDS_S.size():
		if charge >= float(TIER_THRESHOLDS_S[i]):
			tier = clampi(i, 0, TIERS.size() - 1)
	return tier
