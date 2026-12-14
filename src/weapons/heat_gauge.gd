class_name HeatGauge
extends RefCounted
## Weapon overheat model for an optional heat-based weapon type. Pure maths:
## the caller owns the clock (`now_s`) and the fixed step (`dt`), so the same
## inputs always produce the same heat. A gauge starts cool, each accepted shot
## adds `heat_per_shot`, and every `tick` bleeds heat at `cool_per_s` — faster
## once the trigger has been quiet for `VENT_DELAY_S` (the "vent" window).
## Reaching 1.0 overheats: firing is refused until the lockout has elapsed AND
## the gauge has cooled back below `RESUME_AT`.

const DEFAULT_HEAT_PER_SHOT := 0.1
const DEFAULT_COOL_PER_S := 0.35
const DEFAULT_OVERHEAT_LOCKOUT_S := 1.5
## Cooling multiplier while the trigger has been idle past the delay.
const VENT_MULT := 2.0
## Seconds without firing before vent cooling starts.
const VENT_DELAY_S := 0.35
## Heat must be strictly below this before an overheated gauge can fire again.
const RESUME_AT := 0.25
## No shot has been fired yet; large enough that any clock reads as idle.
const NEVER_FIRED_S := -1.0e9

var heat_per_shot := DEFAULT_HEAT_PER_SHOT
var cool_per_s := DEFAULT_COOL_PER_S
var overheat_lockout_s := DEFAULT_OVERHEAT_LOCKOUT_S

var heat_value := 0.0
var last_fire_s := NEVER_FIRED_S
var overheated := false
var overheat_start_s := NEVER_FIRED_S


## Sets the model parameters and returns the gauge to a full cool state. A
## reconfigure never leaves stale timers behind.
func configure(p_heat_per_shot: float, p_cool_per_s: float,
		p_overheat_lockout_s: float) -> void:
	heat_per_shot = maxf(p_heat_per_shot, 0.0)
	cool_per_s = maxf(p_cool_per_s, 0.0)
	overheat_lockout_s = maxf(p_overheat_lockout_s, 0.0)
	heat_value = 0.0
	last_fire_s = NEVER_FIRED_S
	overheated = false
	overheat_start_s = NEVER_FIRED_S


## Accepts a shot if the gauge is not locked, adding its heat. Returns whether
## the shot went out. The shot that reaches 1.0 fires, then locks.
func try_fire(now_s: float) -> bool:
	if is_overheated(now_s):
		return false
	last_fire_s = now_s
	heat_value = minf(heat_value + heat_per_shot, 1.0)
	if heat_value >= 1.0 and not overheated:
		overheated = true
		overheat_start_s = now_s
	return true


## Bleeds heat for `dt` seconds. Idle gauges cool `VENT_MULT` faster.
func tick(now_s: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var rate := cool_per_s
	if now_s - last_fire_s >= VENT_DELAY_S:
		rate *= VENT_MULT
	heat_value = maxf(heat_value - rate * dt, 0.0)


## Normalised heat, 0..1.
func heat() -> float:
	return clampf(heat_value, 0.0, 1.0)


## True while firing is locked. Clears the lock once both the lockout time and
## the resume heat threshold have been met.
## A clock that restarts behind `overheat_start_s` (a new sector, or a snapshot
## restored onto that clock) must not keep the gun locked until the new clock
## catches the old timestamp. The lockout starts over from `now_s` instead.
func is_overheated(now_s: float) -> bool:
	if not overheated:
		return false
	if now_s < overheat_start_s:
		overheat_start_s = now_s
		if last_fire_s > now_s:
			last_fire_s = now_s
	if heat_value < RESUME_AT and now_s - overheat_start_s >= overheat_lockout_s:
		overheated = false
		return false
	return true


## Moves stamps that sit in the future onto `now_s`. Sector start and snapshot
## restore both hand the gauge a clock that has gone back to zero.
func rebase(now_s: float) -> void:
	if last_fire_s > now_s:
		last_fire_s = now_s
	if overheated and now_s < overheat_start_s:
		overheat_start_s = now_s


func to_dict() -> Dictionary:
	return {
		"heat_per_shot": heat_per_shot,
		"cool_per_s": cool_per_s,
		"overheat_lockout_s": overheat_lockout_s,
		"heat": heat_value,
		"last_fire_s": last_fire_s,
		"overheated": overheated,
		"overheat_start_s": overheat_start_s,
	}


## Restores a gauge from `to_dict()` output and returns itself.
func from_dict(data: Dictionary) -> HeatGauge:
	heat_per_shot = float(data.get("heat_per_shot", DEFAULT_HEAT_PER_SHOT))
	cool_per_s = float(data.get("cool_per_s", DEFAULT_COOL_PER_S))
	overheat_lockout_s = float(
			data.get("overheat_lockout_s", DEFAULT_OVERHEAT_LOCKOUT_S))
	heat_value = clampf(float(data.get("heat", 0.0)), 0.0, 1.0)
	last_fire_s = float(data.get("last_fire_s", NEVER_FIRED_S))
	overheated = bool(data.get("overheated", false))
	overheat_start_s = float(data.get("overheat_start_s", NEVER_FIRED_S))
	return self
