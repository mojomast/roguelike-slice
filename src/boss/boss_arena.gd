class_name BossArena
extends RefCounted
## Pure arena maths for scaled bosses: where the hitboxes may be, and the
## extent a boss reaches over a phase's movement. No nodes, so tests and the
## brain share one answer.

## Margin kept between weak points / guns and the screen edge.
const EDGE_MARGIN := 24.0


## World-space centre range a HOVER-style move sweeps: x within 0.3 of the
## amplitude around stop_x (Mover), y within the amplitude around base_y.
static func sweep(move: MoveDef, base_y: float) -> Rect2:
	if move == null:
		return Rect2(Vector2(0, base_y), Vector2.ZERO)
	var amp := absf(move.amplitude)
	return Rect2(Vector2(move.stop_x - amp * 0.3, base_y - amp), Vector2(amp * 0.6, amp * 2.0))


## Smallest centre x that keeps the front of every hitbox at or right of
## arena_front_x. -INF when the def has no clamp.
static func min_center_x(def: BossDef) -> float:
	if def == null or def.arena_front_x <= 0.0:
		return -INF
	return def.arena_front_x - def.front_extent()


## Centre y range that keeps every weak point (core + parts) and gun on screen.
static func center_y_range(def: BossDef, bounds: Rect2) -> Vector2:
	var lo := -INF
	var hi := INF
	var k := def.body_scale
	var pts: Array[Vector2] = [def.core_offset * k]
	var radii: Array[float] = [def.core_radius * k]
	for part in def.parts:
		pts.append(part.offset * k)
		radii.append(part.hitbox_radius * k)
	for g in def.gun_offsets:
		pts.append(g * k)
		radii.append(0.0)
	for i in pts.size():
		lo = maxf(lo, bounds.position.y + EDGE_MARGIN + radii[i] - pts[i].y)
		hi = minf(hi, bounds.end.y - EDGE_MARGIN - radii[i] - pts[i].y)
	return Vector2(lo, hi)


## Clamps a boss centre so the hitboxes keep the arena lane and the weak
## points stay on screen. Never pushes past the range when it is empty.
static func clamp_center(def: BossDef, pos: Vector2, bounds: Rect2) -> Vector2:
	var out := pos
	out.x = maxf(out.x, min_center_x(def))
	var yr := center_y_range(def, bounds)
	if yr.x <= yr.y:
		out.y = clampf(out.y, yr.x, yr.y)
	else:
		out.y = (yr.x + yr.y) * 0.5
	return out
