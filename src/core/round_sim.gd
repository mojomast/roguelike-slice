class_name RoundSim
extends RefCounted
## Pure, deterministic simulation of one round of Snake under a RuleSet.
## No nodes, no time source: the caller calls step() once per tick and gets a
## list of event dictionaries back. Same inputs -> same outputs.

var size: Vector2i
var rules: RuleSet
var round_index: int
var walls: Dictionary # mutable copy of the layout walls
var snake: Array[Vector2i] = [] # head first
var prev_snake: Array[Vector2i] = [] # snake before the last step (for view tweening)
var dir: Vector2i
var foods: Array[Dictionary] = [] # {cell: Vector2i, golden: bool}
var enemies: Array[Enemy] = []
var pending_growth := 0
var ghost_charges := 0

var score := 0
var combo := 0
var max_combo := 0
var foods_eaten := 0
var foods_spawned := 0
var kills := 0
var last_points := 0
var last_chips := 0
var last_mult := 0

var alive := true
var death_reason := ""
var clock := 0.0
var tick_count := 0
var tick_dt: float
var wrapped_last_step := false

var _rng: SeededRng
var _turn_queue: Array[Vector2i] = []
var _last_food_time := -1000.0
var _events: Array[Dictionary] = []


func _init(layout: ArenaLayout, p_rules: RuleSet, sim_seed: int, p_round_index: int = 0,
		base_ticks_per_second: float = 8.0) -> void:
	size = layout.size
	rules = p_rules
	round_index = p_round_index
	walls = layout.walls.duplicate()
	dir = layout.snake_dir
	_rng = SeededRng.new(sim_seed)
	tick_dt = 1.0 / maxf(1.0, base_ticks_per_second * rules.f("speed_scale"))
	ghost_charges = rules.i("ghost_charges")
	for k in 3:
		snake.append(layout.snake_spawn - dir * k)
	prev_snake = snake.duplicate()
	enemies = EnemyAI.spawn_wave(layout.enemy_spawns, round_index, _rng.child("enemies"))
	for k in maxi(1, rules.i("food_count")):
		_spawn_food()
	_events.clear()


func head() -> Vector2i:
	return snake[0]


## Buffers a turn. 180-degree turns and repeats are ignored; up to 3 queued.
func queue_turn(d: Vector2i) -> void:
	var last: Vector2i = dir if _turn_queue.is_empty() else _turn_queue.back()
	if d == last or d == -last or d == Vector2i.ZERO:
		return
	if _turn_queue.size() < 3:
		_turn_queue.append(d)


func is_wall(cell: Vector2i) -> bool:
	return walls.has(cell)


func food_at(cell: Vector2i) -> int:
	for k in foods.size():
		if foods[k].cell == cell:
			return k
	return -1


func enemy_at(cell: Vector2i) -> Enemy:
	for e in enemies:
		if e.cell == cell:
			return e
	return null


## Advances one tick and returns the events that happened during it.
func step() -> Array[Dictionary]:
	_events = []
	if not alive:
		return _events
	clock += tick_dt
	tick_count += 1
	if not _turn_queue.is_empty():
		dir = _turn_queue.pop_front()
	prev_snake = snake.duplicate()
	wrapped_last_step = false

	if _move_snake():
		_eat_if_food()
		_pull_food_with_magnet()
		_move_enemies()
		_apply_venom()
	return _events


func _move_snake() -> bool:
	var target := head() + dir
	if not GridMetrics.in_bounds(target, size):
		if rules.b("wrap_edges"):
			target = GridMetrics.wrap(target, size)
			wrapped_last_step = true
		elif _try_ghost(head(), "edge"):
			target = GridMetrics.wrap(target, size)
			wrapped_last_step = true
		else:
			return _die(head(), "edge")

	if walls.has(target):
		if _try_ghost(target, "wall"):
			walls.erase(target)
			_emit({"type": "wall_shattered", "cell": target})
		else:
			return _die(target, "wall")

	var body_index := snake.find(target)
	var tail_moves_away := body_index == snake.size() - 1 and pending_growth == 0
	var cut := false
	if body_index > 0 and not tail_moves_away:
		if rules.b("self_bite_cuts") or _try_ghost(target, "self"):
			_cut_tail(body_index, target)
			cut = true
		else:
			return _die(target, "self")

	var e := enemy_at(target)
	if e != null:
		if _try_ghost(target, "enemy"):
			_kill_enemy(e)
		else:
			return _die(target, "enemy")

	snake.insert(0, target)
	if pending_growth > 0:
		pending_growth -= 1
	elif not cut:
		snake.pop_back()
	return true


func _cut_tail(body_index: int, cell: Vector2i) -> void:
	var removed := snake.size() - body_index
	snake.resize(body_index)
	var pts := removed * rules.i("tail_cut_chips") * maxi(1, rules.i("base_mult"))
	score += pts
	_emit({"type": "tail_cut", "cell": cell, "segments": removed, "points": pts})


func _try_ghost(cell: Vector2i, reason: String) -> bool:
	if ghost_charges <= 0:
		return false
	ghost_charges -= 1
	_emit({"type": "ghost_used", "cell": cell, "reason": reason})
	return true


func _die(cell: Vector2i, reason: String) -> bool:
	alive = false
	death_reason = reason
	_emit({"type": "snake_died", "cell": cell, "reason": reason})
	return false


func _eat_if_food() -> void:
	var idx := food_at(head())
	if idx < 0:
		return
	var food: Dictionary = foods[idx]
	foods.remove_at(idx)

	if clock - _last_food_time <= rules.f("combo_window"):
		combo += 1
	else:
		combo = 0
	_last_food_time = clock
	max_combo = maxi(max_combo, combo)

	var chips := rules.i("base_chips") + rules.i("chips_per_food") + rules.i("chips_per_segment") * snake.size()
	var mult := rules.i("base_mult") + rules.i("mult_per_food") + combo
	if food.golden:
		mult *= maxi(1, rules.i("golden_mult"))
	var points := chips * mult
	score += points
	foods_eaten += 1
	pending_growth += maxi(0, rules.i("grow_per_food"))
	last_chips = chips
	last_mult = mult
	last_points = points
	_emit({"type": "food_eaten", "cell": head(), "chips": chips, "mult": mult,
		"points": points, "combo": combo, "golden": food.golden})

	var radius := rules.i("explode_radius")
	if radius > 0:
		_explode(head(), radius)
	while foods.size() < maxi(1, rules.i("food_count")):
		if not _spawn_food():
			break


func _explode(center: Vector2i, radius: int) -> void:
	_emit({"type": "explosion", "cell": center, "radius": radius})
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := center + Vector2i(dx, dy)
			if walls.has(c):
				walls.erase(c)
				_emit({"type": "wall_shattered", "cell": c})
			var e := enemy_at(c)
			if e != null:
				_kill_enemy(e)


func _kill_enemy(e: Enemy) -> void:
	enemies.erase(e)
	kills += 1
	var pts := rules.i("kill_points")
	score += pts
	_emit({"type": "enemy_killed", "cell": e.cell, "points": pts})


func _spawn_food() -> bool:
	var candidates: Array[Vector2i] = []
	var fallback: Array[Vector2i] = []
	var h := snake[0]
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if walls.has(c) or snake.has(c) or food_at(c) >= 0 or enemy_at(c) != null:
				continue
			if GridMetrics.manhattan(c, h) >= 4:
				candidates.append(c)
			else:
				fallback.append(c)
	if candidates.is_empty():
		candidates = fallback
	if candidates.is_empty():
		return false
	var cell: Vector2i = _rng.pick(candidates)
	foods_spawned += 1
	var every := rules.i("golden_every")
	var golden := every > 0 and foods_spawned % every == 0
	foods.append({"cell": cell, "golden": golden})
	_emit({"type": "food_spawned", "cell": cell, "golden": golden})
	return true


func _pull_food_with_magnet() -> void:
	var radius := rules.i("magnet_radius")
	if radius <= 0:
		return
	var h := head()
	for food in foods:
		var c: Vector2i = food.cell
		var dist := GridMetrics.manhattan(c, h)
		if dist <= 1 or dist > radius:
			continue
		var delta := h - c
		var step_dir := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
		var n := c + step_dir
		if not walls.has(n) and not snake.has(n) and food_at(n) < 0 and enemy_at(n) == null:
			food.cell = n


func _move_enemies() -> void:
	var blocked := func(cell: Vector2i) -> bool:
		if not GridMetrics.in_bounds(cell, size) or walls.has(cell):
			return true
		if enemy_at(cell) != null or food_at(cell) >= 0:
			return true
		var idx := snake.find(cell)
		return idx > 0
	for e in enemies.duplicate():
		if not alive:
			return
		if not e.ready_to_move():
			continue
		var d := EnemyAI.choose_dir(e, head(), blocked)
		if d == Vector2i.ZERO:
			continue
		e.dir = d
		e.cell += d
		if e.cell == head():
			if _try_ghost(e.cell, "enemy"):
				_kill_enemy(e)
			else:
				_die(e.cell, "enemy")


func _apply_venom() -> void:
	if not alive or not rules.b("venom_tail"):
		return
	for e in enemies.duplicate():
		for d in GridMetrics.DIRS:
			var idx := snake.find(e.cell + d)
			if idx > 0:
				_kill_enemy(e)
				break


func _emit(ev: Dictionary) -> void:
	_events.append(ev)
