class_name WeaponSystemFire
extends RefCounted

const BEAM_PROBE_OFFSETS: Array[float] = [-0.33, 0.0, 0.33]


static func launch_cause(system: WeaponSystem, w: WeaponDef) -> Dictionary:
	var cause := system.weapon_cause(w)
	var plan := system.weave_view.resolved_plan(system.weave)
	# Preserve untagged legacy BulletField subclasses unless a kill hook needs it.
	if not plan.triggers.is_empty() or plan.transformation == &"excess_to_delayed":
		cause["ordinary"] = true
		cause["weave_plan"] = plan
	return cause


## Observe only the live-to-dead edge of the existing ordinary damage route.
## Shared by immediate weapons and GameWorld's delayed projectile delivery.
static func apply_root(system: WeaponSystem, world: WorldContext, hb: Hitbox,
		amount: float, at: Vector2, cause: Dictionary) -> void:
	var plan: Dictionary = cause.get("weave_plan", {})
	var health := hb.health() if not plan.is_empty() and hb != null else null
	var before := health.hp if health != null and not health.is_dead else 0.0
	system.apply_weapon_damage(world, hb, amount, at, cause)
	if before > 0.0 and health.is_dead and health.hp < before:
		system.weave_sim.note_accepted_kill(world, at, plan, maxf(0.0, amount - before))


static func fire_staged(system: WeaponSystem, w: WeaponDef, world: WorldContext,
		origins: Array[Vector2], payload: Dictionary, option_fire_angles: Array[float] = []) -> void:
	var scaled := w
	if w.kind == WeaponDef.Kind.PROJECTILE and w.pattern != null and w.pattern.bullet != null:
		scaled = w.duplicate() as WeaponDef
		scaled.pattern = w.pattern.duplicate() as PatternDef
		var bullet := w.pattern.bullet.duplicate() as BulletDef
		bullet.damage *= float(payload.get("damage_mult", 1.0))
		bullet.radius *= maxf(0.0, float(payload.get("radius_mult", 1.0)))
		bullet.pierce = bullet.pierce or int(payload.get("pierce_add", 0)) > 0
		scaled.pattern.bullet = bullet
	fire(system, scaled, world, origins, float(payload.get("damage_mult", 1.0)),
		maxi(1, int(payload.get("projectile_mult", 1))), w.charge_spread_deg, option_fire_angles)


static func fire(system: WeaponSystem, w: WeaponDef, world: WorldContext, origins: Array[Vector2],
		damage_scale: float = 1.0, volleys: int = 1, spin_step: float = 0.0,
		option_fire_angles: Array[float] = []) -> void:
	system.shots_fired += 1
	var cause := launch_cause(system, w)
	match w.kind:
		WeaponDef.Kind.PROJECTILE:
			for i in origins.size():
				var o := origins[i]
				var heading := 0.0
				if i > 0 and i - 1 < option_fire_angles.size():
					heading = rad_to_deg(option_fire_angles[i - 1])
				for k in volleys:
					var spin := (float(k) - float(volleys - 1) * 0.5) * spin_step + heading
					PatternRunner.fire(w.pattern, world.bullets, BulletField.Team.PLAYER, o,
						o + Vector2.RIGHT * 100.0, spin, 0.0, 1.0, null, cause)
		WeaponDef.Kind.RAIL:
			for o in origins:
				fire_rail(system, w, world, o, damage_scale)
		WeaponDef.Kind.CHAIN:
			for o in origins:
				fire_chain(system, w, world, o, damage_scale)
		WeaponDef.Kind.RIPPLE:
			for o in origins:
				spawn_ripple(system, w, o, damage_scale)
		WeaponDef.Kind.MISSILE:
			var n := maxi(1, world.rules.i("missile_count"))
			for k in n:
				var spread := (k - (n - 1) * 0.5) * 0.35
				system.missiles.launch(w, origins[0] + Vector2(0, 10), Vector2.from_angle(0.6 + spread), cause)
	if w.muzzle_vfx != &"":
		var opts := {}
		if system.fusion.recipe != null and w.id == system.fusion.primary:
			opts = {"color": system.fusion.recipe.color.lerp(Color.WHITE, 0.4) * 1.15}
		VFX.play(w.muzzle_vfx, origins[0] + Vector2(18, 0), opts)
	if w.id == system.fusion.primary:
		system.fusion_view.accent(system.fusion, origins[0] + Vector2(18, 0))
	if w.sound != "":
		EventBus.sound_requested.emit(w.sound, 1.0)
	EventBus.player_fired.emit(w.id, origins[0])
	if not origins.is_empty():
		system.weave_view.note_shot(system, w, origins[0])


static func spawn_ripple(system: WeaponSystem, w: WeaponDef, o: Vector2, damage_scale: float = 1.0) -> void:
	var ring := WeaponSystem.RippleRing.new()
	ring.origin = o
	ring.position = o
	ring.start_radius = w.ripple_start_radius
	ring.radius = ring.start_radius
	ring.speed = w.ripple_speed
	ring.growth = w.ripple_growth
	ring.lifetime = w.ripple_lifetime
	ring.damage = w.damage * damage_scale
	ring.impact_vfx = w.impact_vfx
	ring.cause = launch_cause(system, w)
	system.ripples.append(ring)
	if w.beam_vfx != &"":
		ring.vfx_handle = VFX.play(w.beam_vfx, o)


static func tick_beam(system: WeaponSystem, dt: float, world: WorldContext, w: WeaponDef,
		origins: Array[Vector2]) -> void:
	var plan := system.weave_view.resolved_plan(system.weave)
	var damage_dt := system.weave_sim.charge.beam_dt(plan, dt)
	system._impact_timer -= dt
	if damage_dt <= 0.0:
		system.stop_beams()
		return
	if system._beam_weapon != w.id:
		system.stop_beams()
		system._beam_weapon = w.id
	while system._beam_handles.size() < origins.size():
		system._beam_handles.append(VFX.play(w.beam_vfx, origins[system._beam_handles.size()]))
	while system._beam_handles.size() > origins.size():
		VFX.stop(system._beam_handles.pop_back())
	var width := w.width * world.rules.f("laser_width_mult")
	var cause := launch_cause(system, w)
	var spark := system._impact_timer <= 0.0
	if spark:
		system._impact_timer = 0.06
	for i in origins.size():
		var o := origins[i]
		var hit := beam_probe(world, o, w.max_range, width)
		var length: float = hit.get("distance", w.max_range)
		VFX.set_param(system._beam_handles[i], &"position", o)
		VFX.set_param(system._beam_handles[i], &"length", length)
		VFX.set_param(system._beam_handles[i], &"width", width)
		if hit.has("hitbox"):
			var hb: Hitbox = hit.hitbox
			var at: Vector2 = o + Vector2(length, 0)
			if hb.is_damageable():
				apply_root(system, world, hb,
					w.damage * damage_dt * world.rules.f("damage_mult") * hb.damage_mult, at, cause)
				world.report_status(hb.entity(), w.essence, w.damage * damage_dt)
				system.hits_landed += 1
				if spark:
					system.payloads.report(hb, at, w.damage * WeaponSystem.BEAM_PROC_SCALE, w.essence)
			if spark and w.impact_vfx != &"":
				VFX.play(w.impact_vfx if hb.is_damageable() else &"armor_spark", at, {"rotation": PI})
	if spark:
		EventBus.player_fired.emit(w.id, origins[0])
		if not origins.is_empty():
			system.weave_view.note_shot(system, w, origins[0])


static func beam_probe(world: WorldContext, o: Vector2, reach: float, width: float) -> Dictionary:
	var best := {}
	for k in BEAM_PROBE_OFFSETS:
		var from := o + Vector2(0, k * width)
		var hit := world.combat.raycast(from, from + Vector2(reach, 0), CombatSpace.Layer.ENEMY_HURT)
		if hit.is_empty():
			continue
		var d: float = hit.position.x - from.x
		if best.is_empty() or d < best.distance:
			var hb := instance_from_id(hit.collider_id) as Hitbox
			if hb:
				best = {"distance": maxf(d, 0.0), "hitbox": hb}
	return best


static func fire_rail(system: WeaponSystem, w: WeaponDef, world: WorldContext, o: Vector2,
		damage_scale: float = 1.0) -> void:
	var cause := launch_cause(system, w)
	var to := o + Vector2(w.max_range, 0)
	var width := w.width * world.rules.f("laser_width_mult")
	var hit_entities := {}
	for hit in world.combat.overlap_segment(o, to, width, CombatSpace.Layer.ENEMY_HURT):
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb == null or not hb.is_damageable() or hit_entities.has(hb.entity()):
			continue
		hit_entities[hb.entity()] = true
		var at := Vector2(hb.global_position.x, o.y)
		apply_root(system, world, hb,
			w.damage * damage_scale * world.rules.f("damage_mult") * hb.damage_mult, at, cause)
		world.report_status(hb.entity(), w.essence, w.damage * damage_scale)
		system.hits_landed += 1
		system.payloads.report(hb, at, w.damage * damage_scale, w.essence)
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, at)
	VFX.play(w.beam_vfx, o, {"length": w.max_range, "target_pos": to})


static func fire_chain(system: WeaponSystem, w: WeaponDef, world: WorldContext, o: Vector2,
		damage_scale: float = 1.0) -> void:
	var cause := launch_cause(system, w)
	var points := PackedVector2Array([o])
	var visited := {}
	var from := o
	var reach := w.chain_range * 1.8
	for hop in w.chain_hops + 1:
		var next: Hitbox = null
		for hb in world.targets_near(from, reach):
			if visited.has(hb.entity()) or hb.global_position.x < o.x - 24.0:
				continue
			next = hb
			break
		if next == null:
			break
		visited[next.entity()] = true
		points.append(next.global_position)
		apply_root(system, world, next,
			w.damage * damage_scale * world.rules.f("damage_mult") * next.damage_mult,
			next.global_position, cause)
		world.report_status(next.entity(), w.essence, w.damage * damage_scale)
		system.hits_landed += 1
		system.payloads.report(next, next.global_position, w.damage * damage_scale, w.essence)
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, next.global_position)
		from = next.global_position
		reach = w.chain_range
	if points.size() == 1:
		points.append(o + Vector2(110, sin(world.tick * 0.7) * 30.0))
	system._chain_seed += 1
	VFX.play(w.beam_vfx, o, {"points": points, "seed": system._chain_seed})
