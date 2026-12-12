class_name BulletFieldMath
extends RefCounted
## Pure bullet kinematics and bounds maths for BulletField. These helpers keep
## the hot simulation loop free of temporary objects.


## Applies turning and acceleration/braking along the current heading.
static func step_velocity(v: Vector2, turn_rate: float, accel: float, min_speed: float, dt: float) -> Vector2:
	if turn_rate != 0.0:
		v = v.rotated(deg_to_rad(turn_rate) * dt)
	if accel != 0.0:
		var s := v.length()
		if s > 0.001:
			var ns := s + accel * dt
			if accel < 0.0:
				ns = maxf(ns, min_speed)
			v = v * (ns / s)
	return v


## Weave displacement for this step across the bullet's travel direction.
static func wave_motion(velocity: Vector2, amplitude: float, frequency: float, phase: float, age: float, dt: float) -> Vector2:
	var omega := TAU * frequency
	var before := amplitude * sin(omega * age + phase)
	var after := amplitude * sin(omega * (age + dt) + phase)
	var axis := velocity.normalized().orthogonal() if velocity.length_squared() > 0.000001 else Vector2.UP
	return axis * (after - before)


## 0 no bounce, -1 top edge, 1 bottom edge.
static func vertical_bounce_side(y: float, vy: float, top: float, bottom: float, bounces: int, limit: int) -> int:
	if bounces >= limit:
		return 0
	if y < top and vy < 0.0:
		return -1
	if y > bottom and vy > 0.0:
		return 1
	return 0


## Mirrors an edge crossing back inside, preserving the overshoot distance.
static func reflected_y(y: float, edge: float, side: int) -> float:
	if side < 0:
		return edge + (edge - y)
	return edge - (y - edge)


static func expired_or_outside(age: float, lifetime: float, pos: Vector2, cull_bounds: Rect2) -> bool:
	return age >= lifetime or not cull_bounds.has_point(pos)
