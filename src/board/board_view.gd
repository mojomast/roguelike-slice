class_name BoardView
extends Node2D
## Draws the current RoundSim: arena, snake, fruit, enemies, and visual hints
## for every active rule bend (portal edges, ghost aura, magnet field...).
## Read-only: never mutates the sim. Fed entirely by EventBus.

var sim: RoundSim
var _since_step := 0.0
var _time := 0.0
var _danger := 0.0
var _combo_glow := 0.0
var _spawn_pop: Dictionary = {} # Vector2i -> age seconds
var _enemy_draw_pos: Dictionary = {} # Enemy -> Vector2
var _intro := 0.0


func _ready() -> void:
	EventBus.sim_created.connect(_on_sim_created)
	EventBus.sim_stepped.connect(_on_sim_stepped)
	EventBus.food_spawned.connect(func(cell: Vector2i, _g: bool) -> void: _spawn_pop[cell] = 0.0)
	EventBus.food_eaten.connect(func(_c: Vector2i, _ch: int, _m: int, _p: int, combo: int, _g: bool) -> void:
		_combo_glow = minf(1.0, 0.35 + combo * 0.2))
	EventBus.timer_changed.connect(func(left: float, _limit: float) -> void:
		_danger = clampf((5.0 - left) / 5.0, 0.0, 1.0) if left > 0.0 else 0.0)
	EventBus.state_changed.connect(func(s: String) -> void: visible = s != "title")


func _on_sim_created(p_sim: RoundSim) -> void:
	sim = p_sim
	_since_step = 0.0
	_intro = 0.0
	_enemy_draw_pos.clear()
	_spawn_pop.clear()
	for f in sim.foods:
		_spawn_pop[f.cell] = 0.0
	for e in sim.enemies:
		_enemy_draw_pos[e] = GridMetrics.cell_center(e.cell)


func _on_sim_stepped(_sim: RoundSim) -> void:
	_since_step = 0.0


func _process(delta: float) -> void:
	_time += delta
	_since_step += delta
	_intro = minf(1.0, _intro + delta * 2.5)
	_combo_glow = maxf(0.0, _combo_glow - delta * 0.8)
	for k in _spawn_pop.keys():
		_spawn_pop[k] += delta
		if _spawn_pop[k] > 1.0:
			_spawn_pop.erase(k)
	if sim:
		var k := 1.0 - exp(-delta * 18.0)
		for e in sim.enemies:
			var target := GridMetrics.cell_center(e.cell)
			_enemy_draw_pos[e] = (_enemy_draw_pos.get(e, target) as Vector2).lerp(target, k)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_board()
	_draw_walls()
	_draw_rule_hints()
	_draw_food()
	_draw_enemies()
	_draw_snake()


func _draw_board() -> void:
	var rect := GridMetrics.board_rect().grow(6.0)
	var border := Palette.WALL_EDGE.lerp(Palette.DANGER, _danger * (0.5 + 0.5 * sin(_time * 14.0)))
	border = border.lerp(Palette.glow(Palette.SNAKE_HEAD, 1.4), _combo_glow * 0.6)
	draw_rect(rect, Palette.BOARD)
	var portal := sim.rules.b("wrap_edges")
	if portal:
		_draw_portal_border(rect)
	else:
		draw_rect(rect, border, false, 3.0)
	var dot := Palette.GRID_DOT
	for y in sim.size.y + 1:
		for x in sim.size.x + 1:
			draw_circle(GridMetrics.BOARD_ORIGIN + Vector2(x, y) * GridMetrics.CELL, 1.6, dot)


func _draw_portal_border(rect: Rect2) -> void:
	var dash := 18.0
	var phase := fmod(_time * 60.0, dash * 2.0)
	var pts := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var t := -phase
		while t < length:
			var s := maxf(t, 0.0)
			var e := minf(t + dash, length)
			if e > s:
				draw_line(a + dir * s, a + dir * e, Palette.glow(Palette.PORTAL, 1.5), 4.0)
			t += dash * 2.0


func _draw_walls() -> void:
	var inset := 3.0
	for c: Vector2i in sim.walls:
		var r := GridMetrics.cell_rect(c).grow(-inset)
		draw_rect(r, Palette.WALL)
		draw_rect(r, Palette.WALL_EDGE, false, 2.0)
		draw_line(r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), Palette.WALL_EDGE.lightened(0.2), 2.0)


func _draw_rule_hints() -> void:
	var head_pos := GridMetrics.cell_center(sim.head())
	var magnet := sim.rules.i("magnet_radius")
	if magnet > 0:
		var r := (magnet + 0.5) * GridMetrics.CELL
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_arc(head_pos, r, 0.0, TAU, 64, Color(Palette.FOOD, 0.12 + 0.1 * pulse), 2.0)
	for k in sim.ghost_charges:
		var rr := GridMetrics.CELL * (0.75 + 0.18 * k)
		draw_arc(head_pos, rr, _time * 3.0 + k, _time * 3.0 + k + PI * 1.4, 24, Palette.glow(Palette.GHOST, 1.3), 2.5)


func _draw_food() -> void:
	var explode := sim.rules.i("explode_radius") > 0
	for f in sim.foods:
		var c: Vector2i = f.cell
		var p := GridMetrics.cell_center(c)
		var pop := 1.0
		if _spawn_pop.has(c):
			var t: float = _spawn_pop[c]
			pop = 1.0 + 0.6 * exp(-t * 6.0) * sin(t * 25.0) if t < 1.0 else 1.0
			pop *= minf(1.0, t * 8.0)
		var pulse := 1.0 + 0.08 * sin(_time * 6.0 + c.x)
		var col := Palette.GOLD if f.golden else Palette.FOOD
		var radius := GridMetrics.CELL * 0.3 * pop * pulse
		draw_circle(p, radius * 2.0, Color(col, 0.08))
		draw_circle(p, radius * 1.4, Color(col, 0.18))
		if f.golden:
			var pts := PackedVector2Array()
			for i in 10:
				var ang := _time * 1.5 + i * TAU / 10.0
				pts.append(p + Vector2.from_angle(ang) * (radius * (1.25 if i % 2 == 0 else 0.6)))
			draw_colored_polygon(pts, Palette.glow(col, 1.5))
		else:
			draw_circle(p, radius, Palette.glow(col, 1.5))
			draw_circle(p + Vector2(-radius * 0.3, -radius * 0.35), radius * 0.28, Color(1, 1, 1, 0.7))
		if explode:
			for i in 4:
				var ang := _time * 2.0 + i * TAU / 4.0
				draw_line(p + Vector2.from_angle(ang) * radius * 1.2, p + Vector2.from_angle(ang) * radius * 1.8, Palette.DANGER, 2.0)


func _draw_enemies() -> void:
	for e in sim.enemies:
		var p: Vector2 = _enemy_draw_pos.get(e, GridMetrics.cell_center(e.cell))
		var s := GridMetrics.CELL * 0.36
		if e.kind == Enemy.Kind.CHASER:
			var wob := 1.0 + 0.06 * sin(_time * 10.0 + p.x)
			var r := Rect2(p - Vector2(s, s) * wob, Vector2(s, s) * 2.0 * wob)
			draw_rect(r.grow(4.0), Color(Palette.CHASER, 0.15))
			draw_rect(r, Palette.glow(Palette.CHASER, 1.3))
			var look := (GridMetrics.cell_center(sim.head()) - p).normalized() * 3.0
			for side in [-1.0, 1.0]:
				var eye := p + Vector2(side * s * 0.45, -s * 0.15)
				draw_circle(eye, 5.0, Color.WHITE)
				draw_circle(eye + look, 2.4, Color.BLACK)
			draw_line(p + Vector2(-s * 0.7, -s * 0.6), p + Vector2(-s * 0.15, -s * 0.4), Color.BLACK, 2.5)
			draw_line(p + Vector2(s * 0.7, -s * 0.6), p + Vector2(s * 0.15, -s * 0.4), Color.BLACK, 2.5)
		else:
			var ang := _time * 3.0
			var pts := PackedVector2Array()
			for i in 4:
				pts.append(p + Vector2.from_angle(ang + i * TAU / 4.0) * s * 1.25)
			draw_circle(p, s * 1.6, Color(Palette.PATROLLER, 0.12))
			draw_colored_polygon(pts, Palette.glow(Palette.PATROLLER, 1.3))
			draw_circle(p, 4.0, Color.WHITE)


func _segment_positions() -> Array[Vector2]:
	var t := clampf(_since_step / sim.tick_dt, 0.0, 1.0) if sim.alive else 1.0
	var out: Array[Vector2] = []
	for i in sim.snake.size():
		var cur := sim.snake[i]
		var prev := cur
		if i < sim.prev_snake.size():
			prev = sim.prev_snake[i]
		elif not sim.prev_snake.is_empty():
			prev = sim.prev_snake.back()
		if GridMetrics.manhattan(prev, cur) > 1:
			prev = cur
		out.append(GridMetrics.cell_center(prev).lerp(GridMetrics.cell_center(cur), t))
	return out


func _draw_snake() -> void:
	var pts := _segment_positions()
	var n := pts.size()
	var venom := sim.rules.b("venom_tail")
	var shed := sim.rules.i("grow_per_food") <= 0
	var dead_fade := 1.0 if sim.alive else 0.55
	for i in range(n - 1, -1, -1):
		var k := float(i) / maxf(1.0, n - 1)
		var col := Palette.SNAKE_HEAD.lerp(Palette.SNAKE_TAIL, k)
		if venom and i > 0:
			col = col.lerp(Palette.VENOM, 0.5 + 0.3 * sin(_time * 8.0 - i * 0.6))
		col = Color(col, dead_fade)
		var width := GridMetrics.CELL * (0.78 - 0.3 * k) * minf(1.0, _intro * 1.5)
		if i < n - 1 and pts[i].distance_to(pts[i + 1]) < GridMetrics.CELL * 1.5:
			draw_line(pts[i], pts[i + 1], col, width)
		draw_circle(pts[i], width * 0.5, col)
		if shed:
			draw_arc(pts[i], width * 0.5, 0.0, TAU, 16, Color(1, 1, 1, 0.35), 1.5)
	if n == 0:
		return
	var head := pts[0]
	draw_circle(head, GridMetrics.CELL * 0.45, Color(Palette.glow(Palette.SNAKE_HEAD, 1.4), dead_fade))
	var fwd := Vector2(sim.dir)
	var side := Vector2(-fwd.y, fwd.x)
	for sgn in [-1.0, 1.0]:
		var eye: Vector2 = head + fwd * 6.0 + side * sgn * 8.0
		draw_circle(eye, 5.5, Color.WHITE)
		draw_circle(eye + fwd * 2.0, 2.8, Color.BLACK if sim.alive else Palette.DANGER)
	if sim.rules.b("self_bite_cuts") and n > 2:
		draw_arc(pts[n - 1], GridMetrics.CELL * 0.32, _time * 4.0, _time * 4.0 + PI, 12, Palette.glow(Color(0.75, 0.45, 1.0), 1.4), 3.0)
