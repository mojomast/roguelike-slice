class_name FormationLayout
extends RefCounted
## Turns FormationSlots into the offsets StageDirector already promises.
## Odd V wings and columns come from the slot geometry. A zero-spacing line
## keeps every member on the leader, which is how a time-staggered stream
## and a sine snake share one entrance.


## Horizontal slot spacing, recentered so the squad straddles the leader.
static func column_offset(index: int, count: int, spacing: float) -> float:
	var slots := FormationSlots.new()
	var n := maxi(count, 1)
	slots.configure("line", n, spacing)
	slots.record_leader(Vector2.ZERO, 0.0)
	var along := slots.slot_position(clampi(index, 0, n - 1), 0.0).x
	return along - spacing * float(n - 1) * 0.5


## V wing offset. Even counts cannot sit on integer slot layers, so they
## keep the centered legacy wing; odd counts use the slot V, with x scaled
## by the stage's depth ratio.
static func vee_offset(index: int, count: int, spacing: float, depth_ratio: float) -> Vector2:
	var n := maxi(count, 1)
	var legacy := Vector2(
		absf(float(index) - float(n - 1) * 0.5) * spacing * depth_ratio,
		(float(index) - float(n - 1) * 0.5) * spacing)
	if n % 2 == 0:
		return legacy
	var slots := FormationSlots.new()
	slots.configure("v", n, spacing)
	slots.record_leader(Vector2.ZERO, 0.0)
	var center := (n - 1) >> 1
	var delta := slots.slot_position(_vee_slot(index, center), 0.0)
	delta.x *= depth_ratio
	return delta


## Shared entrance for a stream or a snake. Spacing 0 puts every slot on
## the leader, so the schedule's interval (not a spatial gap) does the trailing.
static func line_delta(index: int, count: int, spacing: float) -> Vector2:
	var slots := FormationSlots.new()
	var n := maxi(count, 1)
	slots.configure("line", n, spacing)
	slots.record_leader(Vector2.ZERO, 0.0)
	return slots.slot_position(clampi(index, 0, n - 1), 0.0)


## A small V wing around `leader`, used when a hot gap would otherwise be empty.
static func wing(leader: Vector2, count: int, spacing: float, now_s: float) -> Array[Vector2]:
	var slots := FormationSlots.new()
	var n := maxi(count, 1)
	slots.configure("v", n, spacing)
	slots.record_leader(leader, now_s)
	var out: Array[Vector2] = []
	for i in n:
		out.append(slots.slot_position(i, now_s))
	return out


static func _vee_slot(index: int, center: int) -> int:
	var d := index - center
	if d > 0:
		return d * 2 - 1
	if d < 0:
		return -d * 2
	return 0
