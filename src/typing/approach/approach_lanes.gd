class_name ApproachLanes
extends TypingApproach
## Level 1 (neon grid): the enemy enters on one of eight spokes through the
## ship. The raw spawn is projected onto the nearest spoke first, then the
## enemy flies straight down that spoke to the target.

const SPOKES := 8


func setup(p_spawn: Vector2, p_target: Vector2, p_seed: int) -> void:
	super.setup(p_spawn, p_target, p_seed)
	var offset: Vector2 = p_spawn - p_target
	if offset.length_squared() <= 0.0:
		spawn = p_target
		return
	var best_dot := -INF
	var best_dir := Vector2.RIGHT
	for k in SPOKES:
		var dir := Vector2.from_angle(TAU * float(k) / float(SPOKES))
		var dot := offset.dot(dir)
		if dot > best_dot:
			best_dot = dot
			best_dir = dir
	spawn = p_target + best_dir * best_dot


## A straight spoke has an exact travel time, so the generic 1/60 s search is
## not needed here.
func travel_time() -> float:
	var speed: float = base_speed * speed_mult
	if speed <= 0.0:
		return MAX_TRAVEL_TIME
	var left: float = maxf(spawn.distance_to(target) - ARRIVE_RADIUS, 0.0)
	return minf(left / speed, MAX_TRAVEL_TIME)
