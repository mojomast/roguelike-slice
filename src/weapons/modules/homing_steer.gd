class_name HomingSteer
extends RefCounted
## Standalone homing-steering helper: rotate a velocity toward the nearest
## target at a capped turn rate while keeping its speed. Pure maths, no Node
## tree, so systems and tests can reuse it. Not wired in yet.

## Targets farther than this from the projectile are ignored.
const ACQUIRE_RADIUS := 700.0
## Squared distance below this counts as "on top of the target".
const MIN_DISTANCE_SQ := 0.000001


## Returns vel rotated toward the nearest target by at most
## max_turn_rate * dt radians. Returns vel unchanged when no target is in
## range. The result keeps the magnitude of `speed` (or of vel when speed <= 0).
static func steer(pos: Vector2, vel: Vector2, targets: Array[Vector2],
		max_turn_rate: float, dt: float, speed: float) -> Vector2:
	var nearest := Vector2.ZERO
	var found := false
	var best := ACQUIRE_RADIUS * ACQUIRE_RADIUS
	for t in targets:
		var d := t.distance_squared_to(pos)
		if d <= MIN_DISTANCE_SQ:
			continue
		if d <= best:
			best = d
			nearest = t
			found = true
	if not found:
		return vel

	var current_speed := speed
	if current_speed <= 0.0:
		current_speed = vel.length()
	if current_speed <= 0.0:
		return vel

	var desired := nearest - pos
	if desired.length_squared() <= MIN_DISTANCE_SQ:
		return vel
	var base := vel
	if base.length_squared() <= MIN_DISTANCE_SQ:
		base = desired
	var step := maxf(max_turn_rate, 0.0) * maxf(dt, 0.0)
	var angle := rotate_toward(base.angle(), desired.angle(), step)
	return Vector2.from_angle(angle) * current_speed
