class_name ArenaGenerator
extends RefCounted
## Seeded arena layouts. Same (seed, round, enemy_count) -> same layout.
##
## Walls are stamped as small shapes mirrored with 180-degree rotational
## symmetry so the board reads as designed rather than noisy. Any pocket the
## snake cannot reach is filled in, so every free cell is reachable.

const SHAPES: Array = [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)],
	[Vector2i(0, 0)],
]

const MAX_WALL_FRACTION := 0.16
const SPAWN_CLEAR_HALF := Vector2i(4, 1)
const MIN_ENEMY_DISTANCE := 9


static func generate(run_seed: int, round_index: int, enemy_count: int = 0,
		size: Vector2i = GridMetrics.GRID_SIZE) -> ArenaLayout:
	var rng := SeededRng.new(SeededRng.derive(run_seed, "arena:%d" % round_index))
	var layout := ArenaLayout.new()
	layout.size = size
	layout.snake_spawn = Vector2i(size.x / 4, size.y / 2)
	layout.snake_dir = Vector2i.RIGHT

	var clusters := 3 + round_index * 2 + rng.randi_range(0, 2)
	var max_walls := int(size.x * size.y * MAX_WALL_FRACTION)
	var attempts := 0
	while clusters > 0 and attempts < 200:
		attempts += 1
		var shape: Array = rng.pick(SHAPES)
		var origin := Vector2i(rng.randi_range(1, size.x - 5), rng.randi_range(1, size.y - 4))
		var cells: Array[Vector2i] = []
		for offset: Vector2i in shape:
			var c: Vector2i = origin + offset
			cells.append(c)
			cells.append(Vector2i(size.x - 1 - c.x, size.y - 1 - c.y))
		if not _can_place(layout, cells, max_walls):
			continue
		for c in cells:
			layout.walls[c] = true
		clusters -= 1

	_fill_unreachable(layout)
	layout.enemy_spawns = _pick_enemy_spawns(layout, rng, enemy_count)
	return layout


static func _can_place(layout: ArenaLayout, cells: Array[Vector2i], max_walls: int) -> bool:
	if layout.walls.size() + cells.size() > max_walls:
		return false
	for c in cells:
		if not GridMetrics.in_bounds(c, layout.size):
			return false
		if _in_spawn_zone(layout, c):
			return false
		# Keep a one-cell gap between clusters so corridors stay readable.
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if layout.walls.has(c + Vector2i(dx, dy)):
					return false
	return true


static func _in_spawn_zone(layout: ArenaLayout, c: Vector2i) -> bool:
	var d := (c - layout.snake_spawn).abs()
	# Whole row ahead of the snake is clear so the first second is never a crash.
	if c.y == layout.snake_spawn.y and c.x >= layout.snake_spawn.x - SPAWN_CLEAR_HALF.x:
		return true
	return d.x <= SPAWN_CLEAR_HALF.x and d.y <= SPAWN_CLEAR_HALF.y


static func _fill_unreachable(layout: ArenaLayout) -> void:
	var reachable := flood_fill(layout, layout.snake_spawn)
	for c in layout.free_cells():
		if not reachable.has(c):
			layout.walls[c] = true


## Cells reachable from `start` moving orthogonally through non-wall cells.
static func flood_fill(layout: ArenaLayout, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in GridMetrics.DIRS:
			var n: Vector2i = cur + d
			if GridMetrics.in_bounds(n, layout.size) and not layout.walls.has(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


static func _pick_enemy_spawns(layout: ArenaLayout, rng: SeededRng, count: int) -> Array[Vector2i]:
	var candidates: Array = []
	for c in layout.free_cells():
		if GridMetrics.manhattan(c, layout.snake_spawn) >= MIN_ENEMY_DISTANCE and c.y != layout.snake_spawn.y:
			candidates.append(c)
	candidates = rng.shuffled(candidates)
	var out: Array[Vector2i] = []
	for c: Vector2i in candidates:
		if out.size() >= count:
			break
		var too_close := false
		for o in out:
			if GridMetrics.manhattan(c, o) < 4:
				too_close = true
				break
		if not too_close:
			out.append(c)
	return out
