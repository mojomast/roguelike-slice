class_name RotatingBarrier
extends RefCounted
## Angles point from the unit toward the attacker, in radians. The same
## opening is exposed to both hit resolution and the telegraph renderer.

const DEF: FamilyTuning = preload("res://data/enemies_pending/rotating_barrier.tres")
var _phase: float


func _init(run_seed: int) -> void:
	_phase = SeededRng.new(run_seed).child("rotating_barrier").randf() * TAU


func opening(tick: int) -> Dictionary:
	var angle := _phase + TAU * tick / float(DEF.behavior_params.period)
	return {"angle": wrapf(angle, -PI, PI), "half_width": deg_to_rad(DEF.behavior_params.gap * 0.5)}


func damage_scale(tick: int, from_angle: float) -> float:
	var gap := opening(tick)
	if absf(angle_difference(gap.angle, from_angle)) <= gap.half_width:
		return 1.0
	return DEF.behavior_params.chip
