class_name DispersingGroup
extends RefCounted
## Fixed formation slots. A new hit cannot restart the retreat until the
## group has spent a full recovery period in close formation.

const DEF: FamilyTuning = preload("res://data/enemies_pending/dispersing_group.tres")
const MAX_MEMBERS := 6
var _center: Vector2
var _angle: float
var _scatter_tick := -1000


func _init(run_seed: int, center: Vector2, player: Vector2, player_radius: float = 16) -> void:
	_angle = SeededRng.new(run_seed).child("dispersing_group").randf() * TAU
	var away := center.direction_to(player) * -1.0
	if away.is_zero_approx():
		away = Vector2.RIGHT
	var clearance := player_radius + DEF.hitbox_radius + float(DEF.behavior_params.radius) + 1.0
	_center = player + away * maxf(clearance, center.distance_to(player))


func attacked(tick: int) -> void:
	if tick - _scatter_tick >= 120:
		_scatter_tick = tick


func positions(tick: int) -> Array[Vector2]:
	var age := tick - _scatter_tick
	var spread := clampf(minf(age / 24.0, (90 - age) / 48.0), 0, 1)
	var radius := float(DEF.behavior_params.radius) + spread * float(DEF.behavior_params.scatter)
	var points: Array[Vector2] = []
	for i in MAX_MEMBERS:
		points.append(_center + Vector2.from_angle(_angle + i * TAU / MAX_MEMBERS) * radius)
	return points
