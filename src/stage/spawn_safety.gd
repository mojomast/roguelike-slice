class_name SpawnSafety
extends RefCounted
## Picks enemy spawn points that are fair to the player: never on top of
## them, never in the space they are about to fly through, and spread out.
## Standalone and deterministic: all randomness comes from the passed
## RandomNumberGenerator, so gameplay can keep using SeededRng.

## Preferred distance a spawn keeps from the player and their lookahead.
const MIN_DIST := 140.0
## Spawns stay this far inside the arena's border.
const EDGE_MARGIN := 48.0
## Seconds of player travel treated as unsafe, so a spawn does not appear
## right where the player is heading.
const LOOKAHEAD_S := 0.75
## Minimum gap between two spawn points of the same pick.
const SEPARATION := 90.0
## Candidate draws attempted per requested point before falling back.
const MAX_TRIES := 24


## Returns up to `count` fair spawn points inside `arena`. Every accepted
## point is at least `min_dist` from the player and from the player's
## LOOKAHEAD_S-second future position, and at least SEPARATION from the
## other points. A point that cannot be found falls back to the arena
## corner farthest from the player.
static func pick(rng: RandomNumberGenerator, arena: Rect2, player_pos: Vector2,
		player_vel: Vector2, count: int, min_dist: float = MIN_DIST) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if count <= 0:
		return out
	var inner := _inner_rect(arena)
	for _i in count:
		var found := false
		for _attempt in MAX_TRIES:
			var candidate := Vector2(
				rng.randf_range(inner.position.x, inner.end.x),
				rng.randf_range(inner.position.y, inner.end.y))
			if not is_safe(candidate, arena, player_pos, player_vel, min_dist):
				continue
			if not _separated(candidate, out):
				continue
			out.append(candidate)
			found = true
			break
		if not found:
			out.append(_farthest_corner(inner, player_pos, out))
	return out


## True when `point` sits inside the arena's margin and is far enough from
## both the player and the position the player is about to reach.
static func is_safe(point: Vector2, arena: Rect2, player_pos: Vector2,
		player_vel: Vector2, min_dist: float) -> bool:
	var inner := _inner_rect(arena)
	if not _contains(inner, point):
		return false
	if point.distance_to(player_pos) < min_dist:
		return false
	var lookahead := player_pos + player_vel * LOOKAHEAD_S
	if point.distance_to(lookahead) < min_dist:
		return false
	return true


## The arena reduced by EDGE_MARGIN on every side. Degenerate arenas keep
## a non-negative size so the picker never draws outside the arena.
static func _inner_rect(arena: Rect2) -> Rect2:
	var margin := Vector2(
		minf(EDGE_MARGIN, arena.size.x * 0.5),
		minf(EDGE_MARGIN, arena.size.y * 0.5))
	var size := Vector2(
		maxf(0.0, arena.size.x - margin.x * 2.0),
		maxf(0.0, arena.size.y - margin.y * 2.0))
	return Rect2(arena.position + margin, size)


## Inclusive bounds check: fallback corners sit exactly on the inner edge.
static func _contains(rect: Rect2, point: Vector2) -> bool:
	return point.x >= rect.position.x and point.x <= rect.end.x \
		and point.y >= rect.position.y and point.y <= rect.end.y


static func _separated(point: Vector2, placed: Array[Vector2]) -> bool:
	for other in placed:
		if point.distance_to(other) < SEPARATION:
			return false
	return true


## Farthest corner from the player, preferring one that also keeps the
## same SEPARATION as the points already chosen. Ties keep corner order,
## so the fallback stays deterministic for a given arena and player.
static func _farthest_corner(inner: Rect2, player_pos: Vector2,
		placed: Array[Vector2]) -> Vector2:
	var corners: Array[Vector2] = [
		inner.position,
		Vector2(inner.end.x, inner.position.y),
		Vector2(inner.position.x, inner.end.y),
		inner.end,
	]
	var best := corners[0]
	var best_dist := -1.0
	for corner in corners:
		if not _separated(corner, placed):
			continue
		var dist := corner.distance_to(player_pos)
		if dist > best_dist:
			best_dist = dist
			best = corner
	if best_dist >= 0.0:
		return best
	best = corners[0]
	best_dist = -1.0
	for corner in corners:
		var dist := corner.distance_to(player_pos)
		if dist > best_dist:
			best_dist = dist
			best = corner
	return best
