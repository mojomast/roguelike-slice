class_name ComboMeter
extends RefCounted
## Kill-streak combo model for Shotty Pew Pew 2. Each kill extends the streak and
## pays points scaled by a stepwise multiplier; a hit taken or an idle window
## with no kill drops the streak back to zero. Pure data: the caller passes the
## clock, so the model stays deterministic and frame-rate independent.

## Seconds without a kill before the streak expires.
const IDLE_WINDOW_S := 2.5
## Highest multiplier the tier table can reach.
const MAX_MULT := 4.0
## Ascending kill counts that unlock each multiplier tier.
const TIER_KILLS := [0, 5, 12, 22, 35]
## Multiplier paid at each tier, aligned with TIER_KILLS.
const TIER_MULTS := [1.0, 1.5, 2.0, 3.0, 4.0]

var combo := 0
var best := 0
var points := 0
var last_kill_s := 0.0


## Records a kill at `now_s` and returns the points it paid. A kill that lands
## after the idle window restarts the streak instead of extending it.
func register_kill(now_s: float, base_points: int) -> int:
	if _expired(now_s):
		combo = 0
	combo += 1
	last_kill_s = now_s
	best = maxi(best, combo)
	var paid := int(round(base_points * multiplier_for(combo)))
	points += paid
	return paid


## Drops the streak to zero once IDLE_WINDOW_S has passed since the last kill.
func tick(now_s: float) -> void:
	if combo > 0 and _expired(now_s):
		combo = 0


## Taking a hit breaks the streak immediately.
func register_hit_taken() -> void:
	combo = 0


## Stepwise multiplier for a streak of `n` kills, capped at MAX_MULT.
func multiplier_for(n: int) -> float:
	for i in range(TIER_KILLS.size() - 1, -1, -1):
		if n >= int(TIER_KILLS[i]):
			return minf(float(TIER_MULTS[i]), MAX_MULT)
	return 1.0


func best_combo() -> int:
	return best


func to_dict() -> Dictionary:
	return {
		"combo": combo,
		"best": best,
		"points": points,
		"last_kill_s": last_kill_s,
	}


static func from_dict(data: Dictionary) -> ComboMeter:
	var meter := ComboMeter.new()
	meter.combo = int(data.get("combo", 0))
	meter.best = int(data.get("best", meter.combo))
	meter.points = int(data.get("points", 0))
	meter.last_kill_s = float(data.get("last_kill_s", 0.0))
	return meter


func _expired(now_s: float) -> bool:
	return combo > 0 and (now_s - last_kill_s) >= IDLE_WINDOW_S
