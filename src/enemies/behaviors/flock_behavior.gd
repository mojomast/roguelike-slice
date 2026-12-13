class_name FlockBehavior
extends RefCounted
## Boids-style steering for swarm enemies (BHV-3).
##
## Pure and deterministic: `step_all` takes the current agents, a target and a
## parameter dictionary and returns brand-new dictionaries. The input array is
## never mutated, and nothing here reads the clock or any RNG, so a seeded caller
## always gets the same next state.
##
## Each agent is `{"pos": Vector2, "vel": Vector2}`. All weights, radii and caps
## live in PARAMS; pass a Dictionary to override any subset of keys. An optional
## `bounds` Rect2 adds soft-wall steering that pushes agents back inside.

## O(n^2) per step is acceptable for a swarm this size.
const MAX_AGENTS: int = 40

const PARAMS: Dictionary = {
	"separation_weight": 1.8,
	"alignment_weight": 0.8,
	"cohesion_weight": 0.6,
	"seek_weight": 1.0,
	"separation_radius": 40.0,
	"neighbor_radius": 140.0,
	"max_speed": 160.0,
	"max_accel": 600.0,
	"bounds_margin": 48.0,
	"bounds_weight": 2.0,
}


## Advances every agent by `dt` and returns a new array of `{"pos", "vel"}`.
static func step_all(agents: Array, target: Vector2, params: Dictionary, dt: float) -> Array:
	var count: int = mini(agents.size(), MAX_AGENTS)
	var out: Array = []
	if count == 0:
		return out
	out.resize(count)

	var sep_w: float = _param(params, "separation_weight")
	var ali_w: float = _param(params, "alignment_weight")
	var coh_w: float = _param(params, "cohesion_weight")
	var seek_w: float = _param(params, "seek_weight")
	var sep_r: float = _param(params, "separation_radius")
	var nei_r: float = _param(params, "neighbor_radius")
	var max_speed: float = _param(params, "max_speed")
	var max_accel: float = _param(params, "max_accel")
	var margin: float = _param(params, "bounds_margin")
	var bounds_w: float = _param(params, "bounds_weight")
	var has_bounds: bool = params.has("bounds")
	var bounds: Rect2 = Rect2()
	if has_bounds:
		bounds = params["bounds"]

	for i in count:
		var pos: Vector2 = agents[i]["pos"]
		var vel: Vector2 = agents[i]["vel"]
		var sep: Vector2 = Vector2.ZERO
		var ali: Vector2 = Vector2.ZERO
		var coh: Vector2 = Vector2.ZERO
		var ali_count: int = 0
		var coh_sum: Vector2 = Vector2.ZERO
		var coh_count: int = 0
		for j in count:
			if j == i:
				continue
			var other_pos: Vector2 = agents[j]["pos"]
			var other_vel: Vector2 = agents[j]["vel"]
			var offset: Vector2 = pos - other_pos
			var dist: float = offset.length()
			if dist <= sep_r and dist > 0.0001:
				sep += offset / (dist * dist)
			if dist <= nei_r:
				ali += other_vel
				ali_count += 1
				coh_sum += other_pos
				coh_count += 1
		if ali_count > 0:
			ali = ali / float(ali_count) - vel
			if ali.length() > 0.0001:
				ali = ali.normalized()
		if coh_count > 0:
			var center: Vector2 = coh_sum / float(coh_count)
			coh = center - pos
			if coh.length() > 0.0001:
				coh = coh.normalized()
		if sep.length() > 0.0001:
			sep = sep.normalized()

		var seek: Vector2 = Vector2.ZERO
		if seek_w != 0.0:
			seek = target - pos
			if seek.length() > 0.0001:
				seek = seek.normalized()

		var accel: Vector2 = sep * sep_w + ali * ali_w + coh * coh_w + seek * seek_w
		if has_bounds and bounds_w != 0.0:
			accel += _bounds_force(pos, bounds, margin) * bounds_w
		if accel.length() > max_accel:
			accel = accel.normalized() * max_accel

		var new_vel: Vector2 = vel + accel * dt
		if new_vel.length() > max_speed:
			new_vel = new_vel.normalized() * max_speed
		out[i] = {"pos": pos + new_vel * dt, "vel": new_vel}
	return out


## Inward steering proportional to how far the agent has crossed the margin.
static func _bounds_force(pos: Vector2, bounds: Rect2, margin: float) -> Vector2:
	var safe_margin: float = maxf(margin, 0.001)
	var force: Vector2 = Vector2.ZERO
	var left: float = bounds.position.x + safe_margin
	var right: float = bounds.end.x - safe_margin
	var top: float = bounds.position.y + safe_margin
	var bottom: float = bounds.end.y - safe_margin
	if pos.x < left:
		force.x += (left - pos.x) / safe_margin
	elif pos.x > right:
		force.x -= (pos.x - right) / safe_margin
	if pos.y < top:
		force.y += (top - pos.y) / safe_margin
	elif pos.y > bottom:
		force.y -= (pos.y - bottom) / safe_margin
	if force.length() > 1.0:
		force = force.normalized()
	return force


static func _param(params: Dictionary, key: String) -> float:
	if params.has(key):
		return float(params[key])
	return float(PARAMS[key])
