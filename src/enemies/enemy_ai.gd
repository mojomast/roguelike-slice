class_name EnemyAI
extends RefCounted
## Stateless enemy decisions. `is_blocked` is a Callable(cell: Vector2i) -> bool
## supplied by the simulation, so this module never touches board internals.

const PATROL_DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]


## Builds the enemy roster for a round from spawn points.
static func spawn_wave(spawns: Array[Vector2i], round_index: int, rng: SeededRng) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var chaser_interval := 3 if round_index < 2 else 2
	for i in spawns.size():
		if i % 2 == 0:
			out.append(Enemy.new(Enemy.Kind.CHASER, spawns[i], Vector2i.LEFT, chaser_interval))
		else:
			var d: Vector2i = rng.pick(PATROL_DIRS)
			out.append(Enemy.new(Enemy.Kind.PATROLLER, spawns[i], d, 2))
	return out


## Returns the direction the enemy steps this tick, or Vector2i.ZERO to wait.
static func choose_dir(enemy: Enemy, head: Vector2i, is_blocked: Callable) -> Vector2i:
	match enemy.kind:
		Enemy.Kind.CHASER:
			return _chase(enemy, head, is_blocked)
		Enemy.Kind.PATROLLER:
			return _patrol(enemy, is_blocked)
	return Vector2i.ZERO


## Greedy step that most reduces Manhattan distance to the head. Avoids
## reversing unless it is the only open move, which stops jittering.
static func _chase(enemy: Enemy, head: Vector2i, is_blocked: Callable) -> Vector2i:
	var best := Vector2i.ZERO
	var best_score := INF
	for d in GridMetrics.DIRS:
		var n := enemy.cell + d
		if is_blocked.call(n):
			continue
		var score := float(GridMetrics.manhattan(n, head))
		if d == -enemy.dir:
			score += 2.5
		if score < best_score:
			best_score = score
			best = d
	return best


## Walks straight; on a blocked cell, reverses; if that is blocked, turns.
static func _patrol(enemy: Enemy, is_blocked: Callable) -> Vector2i:
	for d: Vector2i in [enemy.dir, -enemy.dir, Vector2i(enemy.dir.y, enemy.dir.x), Vector2i(-enemy.dir.y, -enemy.dir.x)]:
		if not is_blocked.call(enemy.cell + d):
			return d
	return Vector2i.ZERO
