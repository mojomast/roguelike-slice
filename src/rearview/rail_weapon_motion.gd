class_name RailWeaponMotion
extends RefCounted


static func step(r: RailWeapons, dt: float) -> void:
	for pool in [r.bullets, r.missiles, r.ripples, r.woven]:
		for i in range(pool.live.size() - 1, -1, -1):
			var p: Dictionary = pool.live[i]
			if float(p.delay) > 0.0:
				p.delay -= dt
				continue
			p.previous = p.position
			p.age += dt
			var alive := true
			match p.kind:
				&"bullet":
					move_bullet(p, dt)
					alive = bounce(p) and collide(r, p)
				&"missile":
					move_missile(r, p, dt)
					alive = missile_contact(r, p)
				&"ripple":
					move_ring(r, p, dt)
				&"weave":
					alive = r.layers.move_shot(r, p, dt)
					if alive:
						alive = bounce(p) and collide(r, p)
			var at: Vector3 = p.position
			var outside := at.z < 0.15 or at.z > 80.0 or absf(at.x) > 18.0 or absf(at.y) > 18.0
			if float(p.age) >= float(p.life) or outside:
				if bool(p.mine):
					r.layers.explode(r, p.position, float(p.radius) + 28.0 * r.UNITS,
						float(p.damage), p.color, p.look, p.get("composition", {}))
				alive = false
			if not alive:
				pool.release(i)


static func move_bullet(p: Dictionary, dt: float) -> void:
	var def: BulletDef = p.bullet
	var velocity: Vector3 = p.velocity
	var local := Vector2(velocity.dot(p.direction), velocity.dot(p.side)) / RailWeaponSpace.UNITS
	local = BulletFieldMath.step_velocity(local, def.turn_rate, def.accel, def.min_speed, dt)
	var residual: Vector3 = p.up * velocity.dot(p.up)
	p.velocity = RailWeaponSpace.lift(local, p.direction, p.side) * RailWeaponSpace.UNITS + residual
	p.position += p.velocity * dt
	if def.wave_amplitude != 0.0:
		var wave := BulletFieldMath.wave_motion(local, def.wave_amplitude,
			def.wave_frequency, float(p.phase), float(p.age) - dt, dt)
		p.position += RailWeaponSpace.lift(wave, p.direction, p.side) * RailWeaponSpace.UNITS


static func bounce(p: Dictionary) -> bool:
	var at: Vector3 = p.position
	# The playable tunnel widens in perspective, just like its scenery walls.
	var bounds := RearViewMode.PLAYER_LIMITS * maxf(1.0, at.z / RearViewMode.PLAYER_DEPTH)
	# A valid formation can start beyond the player's movement box. Its launch
	# corridor widens with depth too, including when the reticle is at a limit.
	var origin: Vector3 = p.origin
	var launch_scale := maxf(1.0, at.z / maxf(0.5, origin.z))
	bounds.x = maxf(bounds.x, (absf(origin.x) + float(p.radius)) * launch_scale)
	bounds.y = maxf(bounds.y, (absf(origin.y) + float(p.radius)) * launch_scale)
	for axis in 2:
		if absf(at[axis]) <= bounds[axis]:
			continue
		if int(p.bounces) <= 0:
			return false
		p.bounces -= 1
		var velocity: Vector3 = p.velocity
		velocity[axis] = -velocity[axis]
		p.velocity = velocity
		at[axis] = clampf(at[axis], -bounds[axis], bounds[axis])
	p.position = at
	return true


static func collide(r: RailWeapons, p: Dictionary) -> bool:
	for _contact in r.space.ids.size():
		if p.kind == &"weave" and r.layers.budget <= 0:
			return true
		var hit := r.space.first(p.previous, p.position, float(p.radius), p.hit,
			true, p.kind != &"weave")
		var id := int(hit.id)
		if id < 0:
			break
		p.hit[id] = true
		if bool(p.phase_skip) and not bool(p.phased):
			p.phased = true
			continue
		var at: Vector3 = p.previous.lerp(p.position, float(hit.t))
		if p.kind == &"weave":
			r.layers.impact(r, p, id, at)
		elif not (p.get("cause", {}) as Dictionary).is_empty():
			var result := r.archetype_contact(p.cause, id, at)
			RailWeaponFire.burst(r, at, p.impact_vfx if bool(result.get("accepted", false)) else &"armor_spark",
				p.color, 0.18, &"burst", p.look)
		else:
			var damageable := r.space.damageable(id)
			_apply_root(r, p, id, at)
			RailWeaponFire.burst(r, at, p.impact_vfx if damageable else &"armor_spark",
				p.color, 0.18, &"burst", p.look)
		if int(p.pierce) <= 0:
			return false
		p.pierce -= 1
	return true


static func _apply_root(r: RailWeapons, p: Dictionary, id: int, at: Vector3) -> bool:
	return RailWeaponFire.apply_root(r, id, float(p.damage) * r.rules.f("damage_mult"),
		at, p.essence, int(p.depth), p.get("weave_plan", {}), p.look)


static func move_missile(r: RailWeapons, p: Dictionary, dt: float) -> void:
	var w: WeaponDef = p.weapon
	var velocity: Vector3 = p.velocity
	var speed := minf(w.missile_speed * r.UNITS, velocity.length() + 900.0 * r.UNITS * dt)
	var heading := velocity.normalized()
	if not bool(p.fragment):
		var target := r.space.nearest(p.position, HomingSteer.ACQUIRE_RADIUS * r.UNITS,
			p.hit, float(p.position.z) - 40.0 * r.UNITS)
		if target >= 0:
			var desired: Vector3 = (r.space.position(target) - p.position).normalized()
			var angle := heading.angle_to(desired)
			if angle > 0.00001:
				heading = heading.slerp(desired, minf(1.0, w.missile_turn * dt / angle)).normalized()
	p.velocity = heading * speed
	p.position += p.velocity * dt


static func missile_contact(r: RailWeapons, p: Dictionary) -> bool:
	if bool(p.fragment) and float(p.age) < MissileSwarm.FRAGMENT_ARM_TIME:
		return true
	var hit := r.space.first(p.previous, p.position, float(p.radius), p.hit, true, false)
	var id := int(hit.id)
	if id < 0:
		return true
	p.hit[id] = true
	var at: Vector3 = p.previous.lerp(p.position, float(hit.t))
	if int(p.pierce) > 0:
		p.pierce -= 1
		if _apply_root(r, p, id, at):
			r.statuses.note_hit(r, id, p.essence, float(p.damage))
		return true
	var w: WeaponDef = p.weapon
	# Splash centers at the target surface; include the triggering target even
	# when its collider is larger than the authored blast radius.
	var radius := w.missile_blast_radius * r.UNITS
	for target in r.space.ids:
		var nearby := r.space.overlaps(target, at, radius)
		if target == id or nearby:
			if _apply_root(r, p, target, at):
				r.statuses.note_hit(r, target, p.essence, float(p.damage))
	RailWeaponFire.burst(r, at, w.impact_vfx, p.color, radius, &"burst", p.look)
	if MissileSwarm.pattern_for(w) == MissileSwarm.PATTERN_SPREAD and not bool(p.fragment):
		var forward: Vector3 = p.velocity.normalized()
		var lateral := RailWeaponSpace.side(forward)
		for i in MissileSwarm.FRAGMENT_COUNT:
			RailWeaponFire.launch(r, w, at, forward, lateral,
				TAU * i / MissileSwarm.FRAGMENT_COUNT,
				float(p.damage) * MissileSwarm.FRAGMENT_DAMAGE_SCALE, true,
				p.get("weave_plan", {}), p.look)
	return false


static func move_ring(r: RailWeapons, p: Dictionary, dt: float) -> void:
	p.position += p.velocity * dt
	var traveled: float = p.position.distance_to(p.origin)
	p.radius = float(p.start_radius) + float(p.growth) * traveled
	if float(p.max_radius) > 0.0:
		p.radius = lerpf(float(p.start_radius), float(p.max_radius),
			clampf(float(p.age) / float(p.life), 0.0, 1.0))
	for id in r.space.ids:
		if p.hit.has(id) or not r.space.damageable(id):
			continue
		var at := r.space.position(id)
		var old: Vector3 = r.space.previous.get(id, at)
		var start: Vector3 = old - p.previous
		var end: Vector3 = at - p.position
		var forward: Vector3 = p.direction
		var a := start.dot(forward)
		var b := end.dot(forward)
		var thickness := r.space.radius(id) + 0.12
		if minf(a, b) > thickness or maxf(a, b) < -thickness:
			continue
		var t := clampf(a / (a - b), 0.0, 1.0) if absf(a - b) > 0.000001 else 1.0
		var offset := start.lerp(end, t)
		var radial := offset - forward * offset.dot(forward)
		if radial.length() > float(p.radius) + r.space.radius(id):
			continue
		p.hit[id] = true
		_apply_root(r, p, id, at)
		RailWeaponFire.burst(r, at, p.impact_vfx, p.color, 0.2, &"burst", p.look)
