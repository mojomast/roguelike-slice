class_name Autopilot
extends RefCounted
## A simple bot that plays a RoundSim. Used for --autoplay filming, balance
## tests, and the GPU capture run. Deterministic: same sim -> same choice.
##
## Strategy: BFS to the nearest food; take that step only if the snake still
## has room afterwards, otherwise take the move with the most open space.


static func choose_dir(sim: RoundSim) -> Vector2i:
	var h := sim.head()
	var options: Array[Vector2i] = []
	for d in GridMetrics.DIRS:
		if d == -sim.dir:
			continue
		if not _blocked(sim, _next(sim, h, d)):
			options.append(d)
	if options.is_empty():
		return sim.dir

	var path_dir := _bfs_first_step(sim)
	if path_dir != Vector2i.ZERO and options.has(path_dir):
		if _open_area(sim, _next(sim, h, path_dir)) >= sim.snake.size() + 2:
			return path_dir

	var best := options[0]
	var best_area := -1
	for d in options:
		var area := _open_area(sim, _next(sim, h, d))
		if area > best_area:
			best_area = area
			best = d
	return best


static func _next(sim: RoundSim, cell: Vector2i, d: Vector2i) -> Vector2i:
	var n := cell + d
	if sim.rules.b("wrap_edges"):
		n = GridMetrics.wrap(n, sim.size)
	return n


static func _blocked(sim: RoundSim, cell: Vector2i) -> bool:
	if not GridMetrics.in_bounds(cell, sim.size) or sim.is_wall(cell):
		return true
	var idx := sim.snake.find(cell)
	if idx > 0 and not (idx == sim.snake.size() - 1 and sim.pending_growth == 0):
		return true
	for e in sim.enemies:
		if e.cell == cell:
			return true
		if e.kind == Enemy.Kind.CHASER and GridMetrics.manhattan(e.cell, cell) <= 1:
			return true
	return false


static func _bfs_first_step(sim: RoundSim) -> Vector2i:
	var start := sim.head()
	var first := {start: Vector2i.ZERO}
	var queue: Array[Vector2i] = [start]
	var food_cells := {}
	for f in sim.foods:
		food_cells[f.cell] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur != start and food_cells.has(cur):
			return first[cur]
		for d in GridMetrics.DIRS:
			if cur == start and d == -sim.dir:
				continue
			var n := _next(sim, cur, d)
			if first.has(n) or _blocked(sim, n):
				continue
			first[n] = d if cur == start else first[cur]
			queue.append(n)
	return Vector2i.ZERO


static func _open_area(sim: RoundSim, from: Vector2i) -> int:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var limit := sim.snake.size() * 3 + 20
	while not queue.is_empty() and seen.size() < limit:
		var cur: Vector2i = queue.pop_back()
		for d in GridMetrics.DIRS:
			var n := _next(sim, cur, d)
			if seen.has(n) or _blocked(sim, n):
				continue
			seen[n] = true
			queue.append(n)
	return seen.size()
