class_name Autopilot
extends RefCounted
## Bot pilot for attract mode, filming (--autoplay) and soak tests. Each
## tick it scores nine candidate moves by predicted bullet danger, enemy
## bodies and hazard beams, then by goals: line up with a target, grab
## capsules, hold a comfortable x. Deterministic: reads only the world.

const DIRS: Array[Vector2] = [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT,
	Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]
const LOOKAHEAD: Array[float] = [0.05, 0.12, 0.22]
const SCAN_RADIUS := 200.0
const HOME_X := 250.0
const TERRAIN_MARGIN := 46.0
const TERRAIN_AHEAD := 36.0

var bar: PowerBar
var speed_fn: Callable
var decisions := 0


func _init(p_bar: PowerBar = null, p_speed_fn: Callable = Callable()) -> void:
	bar = p_bar
	speed_fn = p_speed_fn


func read(world: WorldContext, can_activate: bool) -> PlayerIntent:
	decisions += 1
	var p := world.player_pos
	var speed: float = speed_fn.call() if speed_fn.is_valid() else 260.0
	var near := _nearby_bullets(world, p)
	var target := _pick_target(world, p)
	var capsule := _nearest_capsule(world, p)
	var best_dir := Vector2.ZERO
	var best_score := -INF
	for dir in DIRS:
		var d := dir.normalized()
		var score := -_danger(world, near, p, d * speed)
		var np := p + d * speed * 0.12
		if target != Vector2.INF:
			score -= absf(np.y - target.y) * 0.06
			var want_x := clampf(target.x - 380.0, 140.0, 520.0)
			score -= absf(np.x - want_x) * 0.015
		else:
			score -= absf(np.x - HOME_X) * 0.02 + absf(np.y - 360.0) * 0.01
		if capsule != Vector2.INF:
			score -= np.distance_to(capsule) * 0.08
		score -= _edge_penalty(world, np)
		if score > best_score + 0.0001:
			best_score = score
			best_dir = d
	return PlayerIntent.make(best_dir, true, can_activate and _wants(bar.highlighted() if bar else &""))


func _nearby_bullets(world: WorldContext, p: Vector2) -> Array[int]:
	var out: Array[int] = []
	if world.bullets == null:
		return out
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	var r2 := SCAN_RADIUS * SCAN_RADIUS
	for i in pool.count:
		if pool.pos[i].distance_squared_to(p) < r2:
			out.append(i)
	return out


func _danger(world: WorldContext, near: Array[int], p: Vector2, v: Vector2) -> float:
	var danger := 0.0
	var pool := world.bullets.pools[BulletField.Team.ENEMY] if world.bullets else null
	for t in LOOKAHEAD:
		var me := p + v * t
		var weight := 1.0 / (1.0 + t * 6.0)
		if pool:
			for i in near:
				var b := pool.pos[i] + pool.vel[i] * t
				var d := b.distance_to(me)
				if d < 34.0:
					danger += weight * (2600.0 / (d + 4.0) + (400.0 if d < 12.0 else 0.0))
		for e in world.enemies:
			if e.dead:
				continue
			var ep := e.global_position + Vector2(-world.scroll_speed * t, 0)
			var hb := e.get_component(Hitbox) as Hitbox
			var r := (hb.radius if hb else 16.0) + 26.0
			var de := ep.distance_to(me)
			if de < r:
				danger += weight * 600.0 * (1.0 - de / r) + 200.0
		for h in world.hazards:
			var rect: Rect2 = h
			if rect.grow(14.0).has_point(me):
				danger += weight * 1500.0
		danger += weight * _terrain_danger(world, me, t)
	return danger


## Terrain scrolls towards the ship, so look up the heights where they will
## be after `t` seconds, at the ship and a little ahead of it.
func _terrain_danger(world: WorldContext, me: Vector2, t: float) -> float:
	if world.track == null:
		return 0.0
	var danger := 0.0
	for ahead in [0.0, TERRAIN_AHEAD]:
		var h := world.terrain_height_at(me.x + ahead + world.scroll_speed * t)
		var room := minf(me.y - h.x, h.y - me.y)
		if room < TERRAIN_MARGIN:
			danger += 900.0 + (TERRAIN_MARGIN - room) * 40.0
	return danger


func _edge_penalty(world: WorldContext, p: Vector2) -> float:
	var b := world.bounds.grow(-40.0)
	var pen := 0.0
	if p.y < b.position.y:
		pen += (b.position.y - p.y) * 2.0
	if p.y > b.end.y:
		pen += (p.y - b.end.y) * 2.0
	if p.x < b.position.x:
		pen += (b.position.x - p.x) * 2.0
	return pen


func _pick_target(world: WorldContext, p: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_score := INF
	for e in world.enemies:
		if e.dead or e.global_position.x < p.x + 30.0 or e.global_position.x > 1300.0:
			continue
		var aim := e.global_position
		for hb in e.get_components(Hitbox):
			if not (hb as Hitbox).armored:
				aim = (hb as Hitbox).global_position
				break
		var s := absf(aim.y - p.y) + (aim.x - p.x) * 0.25
		if s < best_score:
			best_score = s
			best = aim
	return best


func _nearest_capsule(world: WorldContext, p: Vector2) -> Vector2:
	var best := Vector2.INF
	for c in world.pickups:
		if c.global_position.x < p.x - 80.0:
			continue
		if best == Vector2.INF or c.global_position.distance_squared_to(p) < best.distance_squared_to(p):
			best = c.global_position
	return best


## Which highlighted slot is worth buying right now.
func _wants(slot: StringName) -> bool:
	if bar == null or slot == &"" or bar.is_maxed(slot):
		return false
	var main_pref := &"double" if bar.rules.s("double_weapon") != "double" else &"laser"
	match slot:
		&"speed":
			return bar.level(&"speed") < 2
		&"missile":
			return true
		&"double", &"laser":
			return slot == main_pref and bar.level(slot) == 0
		&"option":
			return true
		&"shield":
			return bar.level(&"option") >= 2
	return false
