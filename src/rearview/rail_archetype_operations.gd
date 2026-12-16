class_name RailArchetypeOperations
extends RefCounted
## Only CampaignFlight spawns hostile shots. The RailSpace slot is transient:
## resolve its monotonic flight id again before every mutation.

const UNITS := RailWeaponSpace.UNITS
const MAX_HELD := 6
const MAX_ROWS := 64
var held: Dictionary = {}
var _space: RailArchetypeSpace
var _r: RailWeapons
var _rows: Array[Dictionary] = []
var _health_cap := 0.0


func setup(space: RailArchetypeSpace, runtime: RailWeapons) -> void:
	_space = space
	_r = runtime
	_health_cap = float(runtime.mode._health_state.get("max", runtime.mode.current_health()))


func clear() -> void:
	held.clear()
	_rows.clear()
	_space = null
	_r = null


func _live() -> bool:
	return _r != null and is_instance_valid(_r.mode) and _r.mode.flight != null


func projectiles() -> Array[Dictionary]:
	_rows.clear()
	if not _live():
		return _rows
	var mode := _r.mode
	var pool := mode.rail_space
	for i in pool.count:
		var id := pool.ids[i]
		var interaction := mode.flight.projectile_class(mode, id)
		if interaction < 0:
			continue
		_rows.append({"id": id + _space._reflection_namespace,
			"pos": _space._flatten(pool.positions[i]), "radius": pool.radii[i] / UNITS,
			"vel": _space._flatten_vector(pool.velocities[i]) / UNITS,
			"interaction": interaction, "hostile": true, "kind": mode.flight.sprites[id]})
		if _rows.size() == MAX_ROWS:
			break
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return _rows


func grazes() -> Array[Dictionary]:
	if not _live():
		return []
	var rows := _r.mode.grazes.drain()
	for row in rows:
		row.id += _space._reflection_namespace
		row.pos = _space._flatten(row.rail_pos)
	return rows


func _slot(id: int, absorb := false) -> int:
	if not _live():
		return -1
	var mode := _r.mode
	var local := id - _space._reflection_namespace
	var interaction := mode.flight.projectile_class(mode, local)
	if not ProjectileClass.can_cancel(interaction) or (absorb and not ProjectileClass.can_absorb(interaction)):
		return -1
	return mode.rail_space.find_id(local)


func nudge(id: int, delta: Vector2) -> bool:
	var slot := _slot(id)
	if slot < 0 or not delta.is_finite():
		return false
	var pool := _r.mode.rail_space
	pool.velocities[slot] = (pool.velocities[slot] + _space._lift_vector(delta) * UNITS).limit_length(1800.0 * UNITS)
	return true


func target_impulse(id: int, delta: Vector2) -> bool:
	if not _live() or not delta.is_finite() or _r.mode.entity_kinds.get(id) != &"drone" \
			or float(_r.mode.flight.target_hp.get(id, 0.0)) <= 0.0:
		return false
	var pool := _r.mode.rail_space
	var slot := pool.find_id(id)
	if slot < 0:
		return false
	pool.velocities[slot] = (pool.velocities[slot] + _space._lift_vector(delta) * UNITS).limit_length(1800.0 * UNITS)
	return true


func remove(id: int) -> bool:
	if _slot(id) < 0:
		return false
	_r.mode._despawn_entity(id - _space._reflection_namespace)
	return true


func capture(id: int, cause: Dictionary) -> bool:
	var slot := _slot(id, true)
	if slot < 0 or held.size() >= MAX_HELD or held.has(id):
		return false
	var pool := _r.mode.rail_space
	held[id] = {"pos": _space._flatten(pool.positions[slot]), "radius": pool.radii[slot],
		"cause": cause.duplicate()}
	_r.mode._despawn_entity(pool.ids[slot])
	return true


func hold(id: int, at: Vector2) -> bool:
	if not held.has(id) or not at.is_finite():
		return false
	held[id].pos = at
	return true


func release(id: int, at: Vector2, velocity: Vector2, damage: float, cause: Dictionary) -> bool:
	if not _live() or not held.has(id) or not at.is_finite() or not velocity.is_finite() \
			or not is_finite(damage) or int(held[id].cause.get("cause_id", 0)) != int(cause.get("cause_id", 0)):
		return false
	var radius := float(held[id].radius)
	held.erase(id)
	var p := _r.bullets.acquire(&"bullet", _space._mounted(at))
	if p.is_empty():
		return false
	p.bullet = CombatKit.PLAYER_SHOT
	p.radius = radius
	p.size = Vector2.ONE * radius * 2.0
	p.life = CombatKit.PLAYER_SHOT.lifetime
	p.velocity = _space._lift_vector(velocity) * UNITS
	p.direction = _space._forward
	p.side = _space._lateral
	p.up = p.direction.cross(p.side)
	p.damage = maxf(0.0, damage)
	p.color = Palette.GOLD
	p.asset_key = CombatKit.PLAYER_SHOT.sprite_key
	p.cause = cause.duplicate()
	return true


func erase(cause_id: int) -> void:
	for id: int in held.keys():
		if int(held[id].cause.get("cause_id", 0)) == cause_id:
			held.erase(id)


func heal(event: EffectEvent) -> Dictionary:
	var restored := 0.0
	if _live():
		restored = _r.mode.heal(float(event.payload.get("heal", 0.0)), _health_cap)
	return {"accepted": restored > 0.0, "restored": restored}


func region(event: EffectEvent, shape: StringName) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not _live() or event.damage <= 0 or event.cosmetic_only:
		return results
	var data := event.payload
	var pos := HorizontalArchetypeOperations.vec(data.get("pos", data.get("start")))
	var start := _space._mounted(pos)
	var end := start
	var radius := maxf(0.0, float(data.get("width", 12.0))) * 0.5 * UNITS
	match shape:
		&"circle":
			radius = maxf(0.0, float(data.get("radius", 0.0))) * UNITS
		&"segment":
			end = _space._mounted(HorizontalArchetypeOperations.vec(data.get("end"), pos))
		&"ray":
			var direction := HorizontalArchetypeOperations.vec(data.get("aim"), Vector2.RIGHT)
			end += _space._lift_vector(direction.normalized()) * clampf(float(data.get("length", 480.0)), 0.0, 2000.0) * UNITS
		_:
			return results
	if not start.is_finite() or not end.is_finite() or not is_finite(radius):
		return results
	# Native swept-sphere query includes the collider radius and the axis omitted
	# from the behaviour plane. Damage acceptance still belongs to CampaignFlight.
	for target in _space.targets():
		var id := int(target.id)
		if _r.space.crossing(id, start, end, radius) == INF:
			continue
		var contact := EffectEvent.from_dict(event.to_dict())
		contact.target_id = id
		contact.payload["contact"] = target.pos
		var result := _space.apply_damage(contact)
		result["event"] = contact
		results.append(result)
	if shape != &"circle" and start != end:
		RailWeaponFire.line(_r, &"rail", start, end, radius * 2.0, &"", Palette.PLAYER_ACCENT)
	else:
		var p := _r.effects.acquire(&"burst", start)
		if not p.is_empty():
			p.radius = radius
			p.color = Palette.GOLD
			p.life = 0.18
	return results
