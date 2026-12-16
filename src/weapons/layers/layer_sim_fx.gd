class_name LayerSimFx
extends RefCounted
## Elements, reactions and triggers for a LayerSim. Split, chain and spawn
## stop at the balance caps. The sim owns the pool and the status racks.

var sim: LayerSim


func apply_elements(shot: WeaveShot, hb: Hitbox, serial: int, amount: float,
		world: WorldContext) -> void:
	for id in shot.elements:
		var amp_def := LayerLibrary.layer(id)
		if amp_def != null and amp_def.mode == LayerDef.AMP:
			_rack(serial)["amp"] = maxf(_amp(serial), amp_def.damage_scale)
			_rack(serial)["has:" + String(id)] = true
	var amp := _amp(serial)
	for id in shot.elements:
		var def := LayerLibrary.layer(id)
		if def == null or def.mode == LayerDef.AMP:
			continue
		var scaled := amount * def.damage_scale * shot.element_scale * _copy_scale(id, shot.composition)
		if def.mode == LayerDef.DOT:
			var rack := _rack(serial)
			rack[String(id)] = {"dps": scaled, "left": def.duration,
				"hb": hb.get_instance_id(), "at": shot.pos, "composition": shot.composition,
				"root": shot.depth == 0}
		else:
			hurt(world, hb, scaled * amp, shot.pos, shot.composition, shot.depth == 0)
			if def.count > 0:
				chain(shot.pos, serial, scaled, mini(def.count, LayerBalance.MAX_CHAIN),
					shot.depth, world, shot.composition)
	_react(serial, amount * amp, shot.pos, shot.depth, world, shot.composition)


func trigger(def: LayerDef, at: Vector2, amount: float, depth: int,
		world: WorldContext, composition: Dictionary = {}, selected_id: StringName = &"") -> void:
	if sim._budget <= 0 and not def.on_kill:
		return
	amount *= _copy_scale(def.id if selected_id == &"" else selected_id, composition)
	match def.mode:
		LayerDef.EXPLODE:
			explode(at, maxf(def.radius, 24.0), amount * maxf(def.damage_scale, 0.2),
				depth, world, composition)
		LayerDef.SPAWN:
			_spawn_fan(at, mini(def.count, 4), amount * def.damage_scale, depth, composition)
		LayerDef.LIGHTNING:
			chain(at, -1, amount * def.damage_scale, mini(def.count, LayerBalance.MAX_CHAIN),
				depth, world, composition)
		LayerDef.LEECH:
			sim.leech += maxf(amount, 0.0) * def.damage_scale
		LayerDef.MARK:
			sim._marked[sim._nearest_serial(world, at)] = \
				def.damage_scale * _copy_scale(def.id, composition)
		LayerDef.NOVA:
			_spawn_fan(at, mini(def.count, LayerBalance.MAX_VOLLEY),
				amount * def.damage_scale, depth, composition)


func _copy_scale(id: StringName, composition: Dictionary = {}) -> float:
	var plan := composition
	if plan.is_empty() and sim != null:
		plan = sim._plan
	var inventory: LayerStack = sim._stack if sim != null else null
	var copies := ResolvedWeave.copy_count(plan, inventory, id)
	return 1.0 + 0.35 * float(maxi(0, copies - 1))


func explode(at: Vector2, radius: float, amount: float, depth: int,
		world: WorldContext, composition: Dictionary = {}) -> void:
	if sim.fields.schedule(composition, at, radius, amount):
		return
	_hurt_circle(world, at, radius, amount, depth, composition)


func child(parent: WeaveShot, vel: Vector2, split_left: int) -> void:
	if parent.depth >= LayerBalance.MAX_RECURSION:
		return
	var shot := sim._alloc()
	if shot == null:
		return
	shot.pos = parent.pos
	shot.origin = parent.pos
	shot.vel = vel.normalized() * parent.speed if vel.length() > 1.0 else parent.vel
	shot.dir = shot.vel.normalized() if shot.vel.length() > 1.0 else Vector2.RIGHT
	shot.speed = parent.speed
	shot.damage = parent.damage * 0.5
	shot.radius = parent.radius
	shot.life = parent.life * 0.6
	shot.age = 0.0
	shot.travel = 0.0
	shot.depth = parent.depth + 1
	shot.pierce = 0
	shot.bounces = 0
	shot.homing = parent.homing
	shot.split = split_left
	shot.chain = 0
	shot.helix = 0.0
	shot.returning = false
	shot.phase = false
	shot.phased = false
	shot.mine = false
	shot.orbit = 0.0
	shot.composition = parent.composition
	shot.elements.clear()
	for id in parent.elements:
		shot.elements.append(id)
	shot.triggers.clear()
	for id in parent.triggers:
		shot.triggers.append(id)
	sim.max_depth_seen = maxi(sim.max_depth_seen, shot.depth)


func chain(from: Vector2, skip_serial: int, amount: float, hops: int, depth: int,
		world: WorldContext, composition: Dictionary = {}) -> void:
	var cursor := from
	var skipped := skip_serial
	for _hop in mini(hops, LayerBalance.MAX_CHAIN):
		if sim._budget <= 0 or amount <= 0.05:
			return
		var hb := sim._nearest_hitbox(world, cursor, skipped)
		if hb == null:
			return
		var entity := hb.entity()
		var serial := entity.serial if entity != null else -1
		hurt(world, hb, amount, hb.global_position, composition)
		cursor = hb.global_position
		skipped = serial
		amount *= 0.65
		depth += 1
		sim.max_depth_seen = maxi(sim.max_depth_seen, mini(depth, LayerBalance.MAX_RECURSION))


func hurt(world: WorldContext, hb: Hitbox, amount: float, at: Vector2,
		composition: Dictionary = {}, root: bool = false) -> void:
	if hb == null or amount <= 0.0 or sim._budget <= 0:
		return
	sim._budget -= 1
	sim.procs += 1
	sim.damage_dealt += amount
	var health := hb.health() if root else null
	var before := health.hp if health != null and not health.is_dead else 0.0
	world.damage(hb, amount, at)
	if before > 0.0 and health.is_dead and health.hp < before:
		sim.note_accepted_kill(world, at, composition, maxf(0.0, amount - before))
	var entity := hb.entity()
	if entity != null:
		_rack(entity.serial)["touched"] = true
		_tag_burst(entity.serial, composition)


func tick_dots(dt: float, world: WorldContext) -> void:
	var dead: Array[int] = []
	for key: Variant in sim._racks.keys():
		var serial := int(key)
		var rack: Dictionary = sim._racks[serial]
		var amp := float(rack.get("amp", 1.0))
		var any := false
		for id in LayerLibrary.ids_of_kind(LayerDef.Kind.ELEMENT):
			var slot: Variant = rack.get(String(id), null)
			if typeof(slot) != TYPE_DICTIONARY:
				continue
			var dot: Dictionary = slot
			var left := float(dot.get("left", 0.0))
			if left <= 0.0:
				continue
			any = true
			var step := minf(dt, left)
			var hb := instance_from_id(int(dot.get("hb", 0))) as Hitbox
			if hb != null and hb.is_damageable():
				var composition: Dictionary = dot.get("composition", {})
				hurt(world, hb, float(dot.get("dps", 0.0)) * step * amp,
					dot.get("at", Vector2.ZERO), composition, bool(dot.get("root", false)))
			dot["left"] = left - dt
			rack[String(id)] = dot
		for cd_key: Variant in rack.keys():
			if String(cd_key).begins_with("cd:"):
				rack[cd_key] = maxf(0.0, float(rack[cd_key]) - dt)
		if not any and float(rack.get("amp", 0.0)) <= 0.0:
			dead.append(serial)
	for serial in dead:
		sim._racks.erase(serial)


func _react(serial: int, amount: float, at: Vector2, depth: int,
		world: WorldContext, composition: Dictionary = {}) -> void:
	var rack := _rack(serial)
	var present: Array[StringName] = []
	for id in LayerLibrary.ids_of_kind(LayerDef.Kind.ELEMENT):
		if _rack_has(rack, id):
			present.append(id)
	for id in present:
		for other in present:
			if String(id) >= String(other):
				continue
			_try_reaction(id, other, serial, amount, at, depth, world, composition)


func _try_reaction(a: StringName, b: StringName, serial: int, amount: float,
		at: Vector2, depth: int, world: WorldContext, composition: Dictionary = {}) -> void:
	var reaction := LayerLibrary.reaction_for(a, b)
	if reaction == null:
		return
	var rack := _rack(serial)
	var key := "cd:" + String(reaction.id)
	if float(rack.get(key, 0.0)) > 0.0:
		return
	if not _rack_has(rack, a) or not _rack_has(rack, b):
		return
	rack[key] = 0.45
	sim.reaction_ids.append(reaction.id)
	explode(at, reaction.radius, amount * reaction.damage_scale, depth, world, composition)
	if reaction.spawn > 0 and depth < LayerBalance.MAX_RECURSION:
		for i in mini(reaction.spawn, 4):
			_spawn_dir(at, Vector2.from_angle(TAU * float(i) / float(reaction.spawn)),
				amount * 0.35, depth + 1, composition)


func _spawn_fan(at: Vector2, count: int, damage: float, depth: int,
		composition: Dictionary = {}) -> void:
	if depth >= LayerBalance.MAX_RECURSION:
		return
	for i in maxi(count, 0):
		_spawn_dir(at, Vector2.from_angle(TAU * float(i) / float(maxi(count, 1))),
			damage, depth + 1, composition)


func _spawn_dir(at: Vector2, dir: Vector2, damage: float, depth: int,
		composition: Dictionary = {}) -> void:
	if depth > LayerBalance.MAX_RECURSION:
		return
	var shot := sim._alloc()
	if shot == null:
		return
	shot.pos = at
	shot.origin = at
	shot.dir = dir
	shot.speed = 420.0
	shot.vel = dir * shot.speed
	shot.damage = damage
	shot.radius = LayerSim.SHOT_RADIUS
	shot.life = 0.45
	shot.age = 0.0
	shot.travel = 0.0
	shot.depth = depth
	shot.pierce = 0
	shot.bounces = 0
	shot.homing = 0.0
	shot.split = 0
	shot.chain = 0
	shot.helix = 0.0
	shot.returning = false
	shot.phase = false
	shot.phased = false
	shot.mine = false
	shot.orbit = 0.0
	shot.composition = composition
	shot.elements.clear()
	shot.triggers.clear()
	sim.max_depth_seen = maxi(sim.max_depth_seen, depth)


func _hurt_circle(world: WorldContext, at: Vector2, radius: float, amount: float,
		_depth: int, composition: Dictionary = {}) -> void:
	if world.combat == null or amount <= 0.0 or sim._budget <= 0:
		return
	var hits := world.combat.overlap_circle(at, radius, CombatSpace.Layer.ENEMY_HURT, 8)
	for hit: Dictionary in hits:
		if sim._budget <= 0:
			return
		var hb := instance_from_id(int(hit.collider_id)) as Hitbox
		if hb != null and hb.is_damageable():
			hurt(world, hb, amount, at, composition)


func _tag_burst(serial: int, composition: Dictionary = {}) -> void:
	var plan := composition
	if plan.is_empty():
		plan = sim._plan
	var rack := _rack(serial)
	var element_ids: Variant = plan.get("elements", [])
	if typeof(element_ids) != TYPE_ARRAY:
		return
	for raw_id: Variant in element_ids:
		var id := StringName(raw_id)
		var def := LayerLibrary.layer(id)
		if def != null and def.mode != LayerDef.DOT:
			rack["has:" + String(id)] = true


func _rack(serial: int) -> Dictionary:
	if not sim._racks.has(serial):
		sim._racks[serial] = {}
	return sim._racks[serial]


func _rack_has(rack: Dictionary, id: StringName) -> bool:
	if rack.has(String(id)):
		return true
	return bool(rack.get("has:" + String(id), false))


func _amp(serial: int) -> float:
	if not sim._racks.has(serial):
		return 1.0
	return maxf(float(sim._racks[serial].get("amp", 1.0)), 1.0)
