class_name WeakPointMover
extends RefCounted
## The roaming point freezes at the start of the tell. During the attack,
## even a body shot receives bonus damage, so precision remains optional.

const DEF: FamilyTuning = preload("res://data/enemies_pending/weak_point_mover.tres")
var _phase: float


func _init(run_seed: int) -> void:
	_phase = SeededRng.new(run_seed).child("weak_point_mover").randf() * TAU


func state(tick: int) -> Dictionary:
	var cycle := tick % 180
	var tell := int(DEF.behavior_params.tell_at)
	var attack := int(DEF.behavior_params.attack_at)
	var angle := _phase + TAU * mini(cycle, tell) / tell
	return {"offset": Vector2.from_angle(angle) * 18, "radius": DEF.behavior_params.radius,
		"warning": cycle >= tell and cycle < attack, "attacking": cycle >= attack}


func damage_scale(tick: int, local_hit: Vector2) -> float:
	var pose := state(tick)
	var weak := local_hit.distance_to(pose.offset) <= float(pose.radius)
	return (1.5 if pose.attacking else 1.0) * (1.6 if weak else 1.0)
