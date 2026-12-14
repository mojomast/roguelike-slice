class_name SectorPacing
extends RefCounted
## IntensityCurve for one sector. Builds and peaks pull the next wave forward
## while the field is empty, and a still-long gap asks for a filler wing.
## Breathers and the boss lead stay on the authored clock.

## How far the spawn clock may run ahead of the wall clock.
const MAX_LEAD := 1.25
## Leave a short beat so a pulled wave does not appear on the same frame.
const HOLD_S := 0.4
## Gaps at least this long are dead air. Shorter authored beats stay put,
## so a 2s squad is not dragged into the one before it.
const DEAD_AIR_S := 4.0
## Empty hot stretches longer than this get a filler wing.
const FILLER_GAP := 4.0

var _plan: Array = []
var _filled_at := -1.0


func begin(length: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	_plan = IntensityCurve.plan(length, difficulty, rng)
	_filled_at = -1.0


func intensity_at(t: float) -> float:
	return IntensityCurve.sample(_plan, t)


func is_hot(t: float) -> bool:
	var kind := _kind_at(t)
	return kind == IntensityCurve.KIND_BUILD or kind == IntensityCurve.KIND_PEAK


## Extra seconds to add to the spawn clock this frame. Zero while enemies
## are up, during a breather, during the boss lead, or when the next wave
## is already inside a normal beat.
func catch_up(wall: float, spawn_time: float, next_spawn: float, enemies_alive: int) -> float:
	if enemies_alive > 0 or not is_hot(wall):
		return 0.0
	var gap := next_spawn - spawn_time
	if gap <= DEAD_AIR_S:
		return 0.0
	var room := wall + MAX_LEAD - spawn_time
	if room <= 0.0:
		return 0.0
	return minf(gap - HOLD_S, room)


## True once per upcoming spawn while a hot gap is still long after the lead.
func wants_filler(wall: float, spawn_time: float, next_spawn: float, enemies_alive: int) -> bool:
	if enemies_alive > 0 or not is_hot(wall):
		return false
	if next_spawn - spawn_time <= FILLER_GAP:
		return false
	if is_equal_approx(next_spawn, _filled_at):
		return false
	_filled_at = next_spawn
	return true


func _kind_at(t: float) -> String:
	if _plan.is_empty():
		return IntensityCurve.KIND_BREATHER
	var kind := String(_plan[0].get("kind", IntensityCurve.KIND_BREATHER))
	for beat in _plan:
		var row: Dictionary = beat
		if float(row.get("t", 0.0)) > t:
			break
		kind = String(row.get("kind", kind))
	return kind
