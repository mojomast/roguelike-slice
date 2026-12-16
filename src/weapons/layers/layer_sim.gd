class_name LayerSim
extends RefCounted
## Pooled woven projectiles. The player's normal gun still fires through
## WeaponSystem; this volley is the composed extra, and only when
## LayerBalance.live_scale() is above zero (tests pass a scale directly).
##
## Every pattern composes with every behavior, element and trigger. Split and
## chain stop at LayerBalance.MAX_RECURSION / MAX_CHAIN, and the pool never
## grows past MAX_PROJECTILES. No RNG: targets come from sorted queries.

const SHOT_RADIUS := 12.0

var live_count := 0
var peak_live := 0
var max_depth_seen := 0
var procs := 0
var damage_dealt := 0.0
## Copied onto each shot of the next on_shot. Weapon swap sets this above 1.
var element_boost := 1.0
var leech := 0.0
var reaction_ids: Array[StringName] = []

var fx: LayerSimFx
var charge := WeaveCharge.new()
var fields := WeaveFields.new()
var _pool: Array[WeaveShot] = []
var _tick_ids: Array[int] = []
var _budget := 0
var _racks: Dictionary = {}
var _marked: Dictionary = {}
var _stack: LayerStack
var _plan: Dictionary = {}


func _init() -> void:
	fx = LayerSimFx.new()
	fx.sim = self
	for _i in LayerBalance.MAX_PROJECTILES:
		_pool.append(WeaveShot.new())


func reset() -> void:
	charge.clear()
	fields.clear()
	for shot in _pool:
		shot.alive = false
		shot.hit.clear()
	live_count = 0
	peak_live = 0
	max_depth_seen = 0
	procs = 0
	damage_dealt = 0.0
	leech = 0.0
	reaction_ids.clear()
	_racks.clear()
	_marked.clear()
	_stack = null
	_plan = {}


func first_element_scale() -> float:
	for shot in _pool:
		if shot.alive:
			return shot.element_scale
	return 1.0


func on_shot(origin: Vector2, stack: LayerStack, damage: float, scale: float,
		resolved: Dictionary = {}) -> int:
	if scale <= 0.0 or stack == null or (stack.is_empty() and not resolved.get("explicit", false)):
		return 0
	_stack = stack
	_plan = resolved if not resolved.is_empty() else WeaveVolley.plan(stack)
	var spawned := 0
	var count := int(_plan["count"])
	var shot_damage := damage * scale * float(_plan.get("damage_scale", 1.0))
	for i in count:
		var shot := _alloc()
		if shot == null:
			break
		if spawned == 0:
			shot_damage *= charge.spend(_plan)
		WeaveVolley.arm(self, shot, origin, _plan, i, count, shot_damage, 0)
		shot.element_scale = element_boost
		spawned += 1
	return spawned


func note_accepted_kill(world: WorldContext, at: Vector2, plan: Dictionary,
		overkill: float = 0.0) -> void:
	var scale := LayerBalance.live_scale()
	if scale <= 0.0 or plan.is_empty():
		return
	fields.schedule(plan, at, LayerLibrary.layer(&"explode").radius, overkill, true)
	for id: StringName in plan.triggers:
		var def := WeaveVolley.kill_trigger(id)
		if def != null:
			fx.trigger(def, at, 4.0 * scale, 1, world, plan, id)


func _pulse(field: Dictionary, world: WorldContext) -> bool:
	if _budget <= 0:
		return false
	fx._hurt_circle(world, field.at, field.radius, field.amount, 1, field.plan)
	return true


func tick(dt: float, world: WorldContext, scale: float) -> void:
	if scale <= 0.0:
		return
	_budget = LayerBalance.MAX_PROCS_PER_TICK
	if fields.has_pending():
		fields.tick(dt, _pulse.bind(world))
	fx.tick_dots(dt, world)
	_tick_ids.clear()
	for i in _pool.size():
		if _pool[i].alive:
			_tick_ids.append(i)
	for i in _tick_ids:
		var shot := _pool[i]
		if shot.alive:
			_move(shot, dt, world)
			if shot.alive:
				_collide(shot, world)


func _move(shot: WeaveShot, dt: float, world: WorldContext) -> void:
	var previous := shot.pos
	shot.age += dt
	if shot.orbit != 0.0:
		shot.orbit_angle += shot.orbit * dt
		if shot.composition.transformation == &"projectiles_to_orbiters":
			shot.origin = world.player_pos
		else:
			shot.travel += shot.speed * 0.35 * dt
		shot.pos = shot.origin + Vector2(shot.travel, 0.0) + \
			Vector2.from_angle(shot.orbit_angle) * shot.orbit_arm
	else:
		if shot.homing > 0.0:
			var aim := _nearest_point(world, shot.pos)
			if aim.x < 1.0e8:
				var desired := (aim - shot.pos).normalized() * shot.speed
				shot.vel = shot.vel.lerp(desired, clampf(shot.homing * dt, 0.0, 1.0))
		if shot.returning and shot.age > shot.life * 0.4:
			var back := shot.origin - shot.pos
			if back.length() > 6.0:
				shot.vel = back.normalized() * shot.speed
			else:
				_free_shot(shot)
				return
		shot.travel += shot.vel.length() * dt
		shot.pos += shot.vel * dt
		if shot.helix > 0.0 and shot.vel.length() > 1.0:
			var side := Vector2(-shot.dir.y, shot.dir.x)
			shot.pos += side * sin(shot.travel * 0.05) * shot.helix * dt
	if shot.depth == 0 and shot.composition.get("transformation") == &"movement_to_energy":
		charge.travel(shot.composition, previous.distance_to(shot.pos))
	if shot.age >= shot.life or not world.on_screen(shot.pos, 80.0):
		if shot.mine:
			fx.explode(shot.pos, shot.radius + 28.0, shot.damage, shot.depth, world,
				shot.composition)
		_free_shot(shot)
		return
	_bounce(shot, world)


func _bounce(shot: WeaveShot, world: WorldContext) -> void:
	var box := world.bounds
	var flipped := false
	if shot.pos.y < box.position.y or shot.pos.y > box.end.y:
		flipped = true
		shot.vel.y = -shot.vel.y
		shot.pos.y = clampf(shot.pos.y, box.position.y + 1.0, box.end.y - 1.0)
	if flipped:
		if shot.bounces > 0:
			shot.bounces -= 1
		else:
			_free_shot(shot)


func _collide(shot: WeaveShot, world: WorldContext) -> void:
	if world.combat == null or _budget <= 0:
		return
	var hits := world.combat.overlap_circle(shot.pos, shot.radius, CombatSpace.Layer.ENEMY_HURT, 8)
	for hit: Dictionary in hits:
		if not shot.alive or _budget <= 0:
			return
		var hb := instance_from_id(int(hit.collider_id)) as Hitbox
		if hb == null or not hb.is_damageable():
			continue
		var entity := hb.entity()
		var serial := entity.serial if entity != null else -1
		if shot.hit.has(serial):
			continue
		shot.hit[serial] = true
		if shot.phase and not shot.phased:
			shot.phased = true
			continue
		_impact(shot, hb, serial, world)
		if shot.pierce > 0:
			shot.pierce -= 1
		else:
			_free_shot(shot)
			return


func _impact(shot: WeaveShot, hb: Hitbox, serial: int, world: WorldContext) -> void:
	var amount := shot.damage
	if _marked.has(serial):
		amount *= 1.0 + float(_marked[serial])
		_marked.erase(serial)
	fx.hurt(world, hb, amount, shot.pos, shot.composition, shot.depth == 0)
	fx.apply_elements(shot, hb, serial, amount, world)
	if shot.chain > 0:
		fx.chain(shot.pos, serial, amount * 0.7, shot.chain, shot.depth, world,
			shot.composition)
	if shot.split > 0 and shot.depth < LayerBalance.MAX_RECURSION:
		fx.child(shot, shot.vel.rotated(0.55), shot.split - 1)
		fx.child(shot, shot.vel.rotated(-0.55), shot.split - 1)
	for id in shot.triggers:
		var def := WeaveVolley.impact_trigger(id, shot.composition)
		if def != null:
			fx.trigger(def, shot.pos, amount, shot.depth, world, shot.composition, id)


func _nearest_point(world: WorldContext, from: Vector2) -> Vector2:
	var hb := _nearest_hitbox(world, from, -1)
	if hb == null:
		return Vector2(1.0e9, 0.0)
	return hb.global_position


func _nearest_serial(world: WorldContext, from: Vector2) -> int:
	var hb := _nearest_hitbox(world, from, -1)
	if hb == null:
		return -1
	var entity := hb.entity()
	return entity.serial if entity != null else -1


func _nearest_hitbox(world: WorldContext, from: Vector2, skip_serial: int) -> Hitbox:
	if world.combat == null:
		return null
	var hits := world.combat.overlap_circle(from, 280.0, CombatSpace.Layer.ENEMY_HURT, 8)
	var best: Hitbox = null
	var best_dist := 1.0e12
	for hit: Dictionary in hits:
		var hb := instance_from_id(int(hit.collider_id)) as Hitbox
		if hb == null or not hb.is_damageable():
			continue
		var entity := hb.entity()
		var serial := entity.serial if entity != null else -1
		if serial == skip_serial:
			continue
		var dist := from.distance_squared_to(hb.global_position)
		if dist < best_dist:
			best_dist = dist
			best = hb
	return best


func _alloc() -> WeaveShot:
	if live_count >= LayerBalance.MAX_PROJECTILES:
		return null
	for shot in _pool:
		if not shot.alive:
			shot.alive = true
			shot.hit.clear()
			shot.elements.clear()
			shot.triggers.clear()
			shot.composition = {}
			shot.element_scale = 1.0
			live_count += 1
			peak_live = maxi(peak_live, live_count)
			return shot
	return null


func _free_shot(shot: WeaveShot) -> void:
	if not shot.alive:
		return
	shot.alive = false
	live_count = maxi(0, live_count - 1)
