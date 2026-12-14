class_name SpawnGuard
extends RefCounted
## Keeps an in-bounds spawn off the player. Off-screen entrances (the right
## edge stream, a rear pincer) stay where the schedule put them: that point
## is the approach, not a pop-in.


static func place(at: Vector2, arena: Rect2, player_pos: Vector2, player_vel: Vector2,
		rng: RandomNumberGenerator) -> Vector2:
	if not arena.has_point(at):
		return at
	if SpawnSafety.is_safe(at, arena, player_pos, player_vel, SpawnSafety.MIN_DIST):
		return at
	var picked := SpawnSafety.pick(rng, arena, player_pos, player_vel, 1)
	if picked.is_empty():
		return at
	return picked[0]
