class_name RailWeaponFire
extends RefCounted


static func launch_plan(r: RailWeapons) -> Dictionary:
	if r.world == null or r.world.controller == null:
		return {}
	return r.world.controller.weapons.weave_view.resolved_plan(r.weave)


static func bank_reflection(r: RailWeapons, fact: Dictionary) -> bool:
	var plan := launch_plan(r)
	return not plan.is_empty() and r.world.controller.weapons.weave_sim.charge.reflect(plan, fact)


## Only ordinary root launches supply a plan. Fusion calls share the helpers
## but have no launch plan and must keep their existing report depth.
static func apply_root(r: RailWeapons, id: int, amount: float, at: Vector3,
		essence: StringName, depth: int, plan: Dictionary, look: Dictionary) -> bool:
	var before := 0.0
	if not plan.is_empty() and r.mode.flight != null:
		before = float(r.mode.flight.target_hp.get(id, 0.0))
	var accepted := r.hurt(id, amount, at, essence, depth)
	if accepted and before > 0.0 and not r.space.exists(id):
		r.layers.note_accepted_kill(r, at, plan, maxf(0.0, amount - before), look)
	return accepted


static func fire(r: RailWeapons, w: WeaponDef, payload: Dictionary = {},
		auxiliary: bool = false) -> void:
	r.shots_fired += 1
	var plan := launch_plan(r)
	var damage := w.damage * float(payload.get("damage_mult", 1.0))
	var count := 1 if auxiliary or not w.options_fire else r.origins.size()
	for i in count:
		var origin := r.origins[i]
		var forward := r.space.direction(origin)
		var lateral := RailWeaponSpace.side(forward)
		match w.kind:
			WeaponDef.Kind.PROJECTILE:
				var first := r.bullets.live.size()
				r.pattern.origin = origin
				r.pattern.forward = forward
				r.pattern.lateral = lateral
				r.pattern.weapon = w
				r.pattern.damage_scale = float(payload.get("damage_mult", 1.0))
				r.pattern.radius_scale = float(payload.get("radius_mult", 1.0))
				r.pattern.pierce_add = int(payload.get("pierce_add", 0))
				var volleys := maxi(1, int(payload.get("projectile_mult", 1)))
				for k in volleys:
					var spin := (k - (volleys - 1) * 0.5) * w.charge_spread_deg
					if i > 0 and i - 1 < r.option_angles.size():
						spin += rad_to_deg(r.option_angles[i - 1])
					PatternRunner.fire(w.pattern, r.pattern, BulletField.Team.PLAYER,
						Vector2.ZERO, Vector2.RIGHT * 100.0, spin)
				for index in range(first, r.bullets.live.size()):
					r.bullets.live[index].weave_plan = plan
			WeaponDef.Kind.RAIL:
				ray(r, origin, origin + forward * w.max_range * r.UNITS,
					w.width * r.rules.f("laser_width_mult") * r.UNITS, damage,
					w.essence, w.beam_vfx, {}, 0, w, plan)
			WeaponDef.Kind.CHAIN:
				chain(r, origin, damage, w.chain_hops + 1, w.chain_range * r.UNITS,
					w.essence, w.beam_vfx, {}, 0, 1.0, 1.8, w, plan)
			WeaponDef.Kind.RIPPLE:
				var ripple := ring(r, origin, forward, damage, w.ripple_speed * r.UNITS,
					w.ripple_start_radius * r.UNITS, w.ripple_growth, w.ripple_lifetime,
					w.essence, w.beam_vfx)
				if not ripple.is_empty():
					ripple.weave_plan = plan
					ripple.impact_vfx = w.impact_vfx
					ripple.weapon_id = w.id
					ripple.look = r.style.weapon_look(r, w.id)
			WeaponDef.Kind.MISSILE:
				for k in clampi(r.rules.i("missile_count"), 1, MissileSwarm.POOL):
					var spread := (k - (maxi(1, r.rules.i("missile_count")) - 1) * 0.5) * 0.35
					launch(r, w, origin, forward, lateral, 0.6 + spread, damage, false, plan)
				break
	burst(r, r.origins[0], w.muzzle_vfx, style_color(r, w.essence), 0.22, &"muzzle",
		r.style.weapon_look(r, w.id))
	r.style.firing_sound(w, r.clock, r.origins[0])
	r.layers.volley(r, w, r.origins[0], plan)


static func style_color(r: RailWeapons, essence: StringName) -> Color:
	var def := FusionLibrary.essence(essence)
	return def.color if def != null else r.style.weapon_color(r.main)


static func charge_volley(r: RailWeapons, payload: Dictionary) -> void:
	# CombatKit's dedicated charge uses its own authored player shot even when
	# the main gun is a beam. Keep the burst local rather than ticking that kit.
	var count := clampi(int(payload.get("projectile_mult", CombatKit.CHARGE_SHOTS)), 0, 16)
	r.pattern.origin = r.origins[0]
	r.pattern.forward = r.space.direction(r.origins[0])
	r.pattern.lateral = RailWeaponSpace.side(r.pattern.forward)
	r.pattern.weapon = r.main
	r.pattern.damage_scale = 1.0
	r.pattern.radius_scale = 1.0
	r.pattern.pierce_add = 0
	var first := r.bullets.live.size()
	for i in count:
		if not r.heat.try_fire(r.clock):
			break
		var spread := (i - (count - 1) * 0.5) * CombatKit.CHARGE_SPREAD
		r.pattern.spawn(CombatKit.PLAYER_SHOT, Vector2.ZERO,
			Vector2.from_angle(spread) * CombatKit.SHOT_SPEED, BulletField.Team.PLAYER)
	for index in range(first, r.bullets.live.size()):
		r.bullets.live[index].weave_plan = {}


static func beam(r: RailWeapons, w: WeaponDef, dt: float) -> void:
	var plan := launch_plan(r)
	var damage_dt := dt
	if not plan.is_empty():
		damage_dt = r.world.controller.weapons.weave_sim.charge.beam_dt(plan, dt)
	if damage_dt <= 0.0:
		return
	var look := r.style.weapon_look(r, w.id)
	r.style.firing_sound(w, r.clock, r.origins[0], true)
	var spark := r.beam_gap <= 0.0
	if spark:
		r.beam_gap = 0.06
	var count := r.origins.size() if w.options_fire else 1
	for i in count:
		var origin := r.origins[i]
		var end := origin + r.space.direction(origin) * w.max_range * r.UNITS
		var width := w.width * r.rules.f("laser_width_mult") * r.UNITS
		var hit := r.space.first(origin, end, width * 0.5, r.space.empty)
		if int(hit.id) >= 0:
			end = origin.lerp(end, float(hit.t))
			var amount := w.damage * damage_dt * r.rules.f("damage_mult")
			var damageable := r.space.damageable(int(hit.id))
			if apply_root(r, int(hit.id), amount, end, &"", -1, plan, look):
				r.statuses.note_hit(r, int(hit.id), w.essence, w.damage * damage_dt)
				if spark:
					r.payloads.report(r, int(hit.id), end, w.damage * WeaponSystem.BEAM_PROC_SCALE, w.essence)
			if spark:
				burst(r, end, w.impact_vfx if damageable else &"armor_spark",
					style_color(r, w.essence), 0.18, &"burst", look)
		var p := line(r, &"beam", origin, end, width, w.beam_vfx, style_color(r, w.essence))
		if not p.is_empty():
			p.continuous = true
			p.weapon_id = w.id
			p.look = look
	if spark:
		r.layers.volley(r, w, r.origins[0], plan)


static func ray(r: RailWeapons, start: Vector3, end: Vector3, width: float,
		damage: float, essence: StringName, vfx: StringName, visited: Dictionary, depth: int,
		source: WeaponDef = null, plan: Dictionary = {}) -> void:
	var look := r.style.weapon_look(r, source.id) if source != null else {}
	line(r, &"rail", start, end, width, vfx, style_color(r, essence), look)
	for id in r.space.ids:
		if visited.has(id) or not r.space.damageable(id):
			continue
		var t := r.space.crossing(id, start, end, width * 0.5)
		if t == INF:
			continue
		visited[id] = true
		var at := start.lerp(end, t)
		if apply_root(r, id, damage * r.rules.f("damage_mult"), at, essence, depth, plan, look) \
				and source != null:
			r.statuses.note_hit(r, id, essence, damage)
			burst(r, at, source.impact_vfx, style_color(r, essence), 0.18, &"burst", look)


static func chain(r: RailWeapons, start: Vector3, damage: float, hops: int, reach: float,
		essence: StringName, vfx: StringName, visited: Dictionary, depth: int,
		decay: float = 1.0, first_scale: float = 1.0, source: WeaponDef = null,
		plan: Dictionary = {}) -> void:
	var look := r.style.weapon_look(r, source.id) if source != null else {}
	var cursor := start
	var points := PackedVector3Array([start])
	for hop in mini(hops, 16):
		var id := r.space.nearest(cursor, reach * (first_scale if hop == 0 else 1.0), visited)
		if id < 0:
			break
		visited[id] = true
		cursor = r.space.position(id)
		points.append(cursor)
		if apply_root(r, id, damage * r.rules.f("damage_mult"), cursor, essence, depth, plan, look) \
				and source != null:
			r.statuses.note_hit(r, id, essence, damage)
			burst(r, cursor, source.impact_vfx, style_color(r, essence), 0.18, &"burst", look)
		damage *= decay
	if points.size() == 1:
		points.append(start + r.space.direction(start) * 2.75)
	var p := line(r, &"arc", start, cursor, 0.08, vfx, style_color(r, essence), look)
	if not p.is_empty():
		p.points = points


static func line(r: RailWeapons, kind: StringName, start: Vector3, end: Vector3,
		width: float, vfx: StringName, color: Color, look: Dictionary = {}) -> Dictionary:
	var p := r.effects.acquire(kind, start)
	if p.is_empty():
		return p
	p.from = start
	p.to = end
	p.width = width
	p.life = maxf(float(r.style.effect(vfx, color).life), 0.06)
	r.style.apply(p, vfx, color)
	p.look = look
	return p


static func burst(r: RailWeapons, at: Vector3, vfx: StringName, color: Color,
		radius: float = 0.4, kind: StringName = &"burst", look: Dictionary = {}) -> void:
	if vfx == &"":
		return
	if kind != &"muzzle":
		r.style.effect_sound(vfx, r.clock, at)
	var p := r.effects.acquire(kind, at)
	if p.is_empty():
		return
	p.radius = radius
	p.life = maxf(float(r.style.effect(vfx, color).life), 0.06)
	r.style.apply(p, vfx, color)
	p.look = look


static func age_effects(r: RailWeapons, dt: float) -> void:
	for i in range(r.effects.live.size() - 1, -1, -1):
		var p := r.effects.live[i]
		p.age += dt
		if float(p.age) >= float(p.life):
			r.effects.release(i)


static func ring(r: RailWeapons, at: Vector3, forward: Vector3, damage: float,
		speed: float, radius: float, growth: float, life: float, essence: StringName,
		vfx: StringName, depth: int = 0) -> Dictionary:
	var p := r.ripples.acquire(&"ripple", at)
	if p.is_empty():
		return p
	p.direction = forward
	p.side = RailWeaponSpace.side(forward)
	p.up = forward.cross(p.side).normalized()
	p.velocity = forward * speed
	p.radius = radius
	p.start_radius = radius
	p.growth = growth
	p.life = life
	p.damage = damage
	p.essence = essence
	p.depth = depth
	p.weave_plan = {}
	r.style.apply(p, vfx, style_color(r, essence))
	return p


static func launch(r: RailWeapons, w: WeaponDef, at: Vector3, forward: Vector3,
		lateral: Vector3, angle: float, damage: float, fragment: bool = false,
		plan: Dictionary = {}, launch_look: Dictionary = {}) -> void:
	forward = forward.normalized()
	lateral = (lateral - forward * lateral.dot(forward)).normalized()
	if lateral.length_squared() < 0.000001:
		lateral = RailWeaponSpace.side(forward)
	var pattern := MissileSwarm.pattern_for(w)
	var count := 2 if pattern == MissileSwarm.PATTERN_TWO_WAY and not fragment else 1
	for i in count:
		var p := r.missiles.acquire(&"missile", at)
		if p.is_empty():
			return
		var heading := angle if i == 0 else -angle
		p.weapon = w
		p.weapon_id = w.id
		p.essence = w.essence
		p.damage = damage
		p.radius = 6.0 * r.UNITS
		p.size = Vector2(22, 10) * r.UNITS
		p.direction = forward
		p.side = lateral
		p.up = forward.cross(lateral).normalized()
		p.velocity = (forward * cos(heading) + lateral * sin(heading)).normalized() * \
			w.missile_speed * r.UNITS * (MissileSwarm.FRAGMENT_SPEED_SCALE if fragment else 0.6)
		p.fragment = fragment
		p.weave_plan = plan
		p.pierce = 1 if pattern == MissileSwarm.PATTERN_PHOTON else 0
		p.life = w.missile_lifetime
		r.style.apply(p, w.trail_vfx, style_color(r, w.essence))
		p.trail = p.effect
		p.impact_vfx = w.impact_vfx
		p.look = launch_look if not launch_look.is_empty() else r.style.weapon_look(r, w.id)
		p.asset_key = "bullet_missile"
