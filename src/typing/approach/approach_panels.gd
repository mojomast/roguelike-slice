class_name ApproachPanels
extends TypingApproach
## Level 4 (comic): the enemy hops toward the ship. Each hop spends the first
## 60% of its duration moving with a smoothstep and the rest resting, while an
## arc lifts the sprite sideways during the moving part only.

## Seconds per hop, including the rest.
const HOP := 0.8
## Fraction of a hop spent moving.
const MOVE_FRACTION := 0.6
## Peak sideways lift in px.
const ARC := 22.0


func position_at(t: float) -> Vector2:
	var time: float = maxf(t, 0.0)
	var total: float = spawn.distance_to(target)
	if total <= 0.0:
		return target
	var speed: float = base_speed * speed_mult
	var hop_distance: float = speed * HOP
	if hop_distance <= 0.0:
		return spawn
	var index: int = int(floor(time / HOP))
	var start: float = float(index) * hop_distance
	if start >= total:
		return target
	var phase: float = (time - float(index) * HOP) / HOP
	var remaining: float = total - start
	# Once the settle is inside the arrival radius there is no reason to take
	# another short hop: finish on the ship so the path never backs away.
	if index > 0 and remaining <= ARRIVE_RADIUS:
		return target
	var segment: float = minf(hop_distance, remaining)
	var k := 1.0
	if phase < MOVE_FRACTION:
		k = _smoothstep(phase / MOVE_FRACTION)
	var along: float = start + segment * k
	var base_point: Vector2 = target if along >= total else spawn + (target - spawn) / total * along
	if phase >= MOVE_FRACTION:
		return base_point
	var perpendicular: Vector2 = (target - spawn) / total
	return base_point + perpendicular.orthogonal() * sin(PI * k) * ARC
