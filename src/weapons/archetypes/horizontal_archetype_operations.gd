class_name HorizontalArchetypeOperations
extends RefCounted
## Authoritative side operations. Stable projectile serials are resolved at the
## instant of mutation, so dense pool compaction cannot redirect a request.

const MAX_ROWS := 64
const MAX_HELD := 6
var world: GameWorld
var held: Dictionary = {}
var grazes: Array[Dictionary] = []
var _rows: Array[Dictionary] = []


func projectiles() -> Array[Dictionary]:
	_rows.clear()
	if not _live():
		return _rows
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	for i in mini(pool.count, MAX_ROWS):
		var def := world.bullets.get_def(pool.def_index[i])
		_rows.append({"id": pool.serial[i], "pos": pool.pos[i], "vel": pool.vel[i],
			"interaction": def.interaction, "radius": def.radius, "hostile": true})
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return _rows


func nudge(id: int, delta: Vector2) -> bool:
	var index := _index(id)
	if index < 0 or not delta.is_finite():
		return false
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	if not ProjectileClass.can_cancel(world.bullets.get_def(pool.def_index[index]).interaction):
		return false
	pool.vel[index] = (pool.vel[index] + delta).limit_length(1800.0)
	return true


func remove(id: int, reason: StringName) -> bool:
	var index := _index(id)
	if index < 0:
		return false
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	if not ProjectileClass.can_cancel(world.bullets.get_def(pool.def_index[index]).interaction):
		return false
	pool.remove(index, reason)
	return true


func capture(id: int, cause: Dictionary) -> bool:
	if held.size() >= MAX_HELD or held.has(id):
		return false
	var index := _index(id)
	if index < 0:
		return false
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	var def := world.bullets.get_def(pool.def_index[index])
	if not ProjectileClass.can_absorb(def.interaction):
		return false
	held[id] = {"def": def, "pos": pool.pos[index], "cause": cause}
	pool.remove(index, &"capture")
	return true


func hold(id: int, at: Vector2) -> bool:
	if not held.has(id) or not at.is_finite():
		return false
	held[id]["pos"] = at
	return true


func release(id: int, at: Vector2, velocity: Vector2, damage: float, cause: Dictionary) -> bool:
	if not _live() or not held.has(id) or not at.is_finite() or not velocity.is_finite():
		return false
	var row := held[id] as Dictionary
	held.erase(id)
	return world.bullets.spawn_attributed(row["def"] as BulletDef, at, velocity,
		BulletField.Team.PLAYER, maxf(0.0, damage), cause)


func target_impulse(id: int, delta: Vector2) -> bool:
	var hitbox := instance_from_id(id) as Hitbox
	if hitbox == null or not _enemy(hitbox):
		return false
	var entity := hitbox.entity()
	if entity == world.boss or entity == world.mid_boss or entity is BossPart:
		return false
	var mover := entity.get_component(Mover) as Mover
	return mover != null and mover.apply_impulse(delta)


func region(event: EffectEvent, shape: StringName, targets: Array[Dictionary]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var entities := {}
	for target in targets:
		var hitbox := instance_from_id(int(target["id"])) as Hitbox
		if hitbox == null or not _enemy(hitbox) or entities.has(hitbox.entity()):
			continue
		if not contains(event.payload, shape, hitbox.global_position, hitbox.radius):
			continue
		entities[hitbox.entity()] = true
		var contact := EffectEvent.from_dict(event.to_dict())
		contact.target_id = hitbox.get_instance_id()
		contact.payload["contact"] = hitbox.global_position
		var result := world.damage_archetype(hitbox, contact)
		result["event"] = contact
		results.append(result)
	return results


func heal(event: EffectEvent) -> Dictionary:
	if not _live() or world.controller == null or not world.controller.alive:
		return {"accepted": false, "restored": 0.0}
	var health := world.controller.health
	var restored := health.heal(maxf(0.0, float(event.payload.get("heal", 0.0))))
	return {"accepted": restored > 0.0, "restored": restored}


func record_graze(fact: Dictionary) -> void:
	if grazes.size() < MAX_ROWS and float(fact.get("gap", 0.0)) > 0.0:
		grazes.append(fact.duplicate(true))


func take_grazes() -> Array[Dictionary]:
	var out := grazes
	grazes = []
	return out


func clear() -> void:
	held.clear()
	grazes.clear()
	_rows.clear()


func _index(id: int) -> int:
	if not _live():
		return -1
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	for i in pool.count:
		if pool.serial[i] == id:
			return i
	return -1


func _enemy(hitbox: Hitbox) -> bool:
	return _live() and hitbox.team == Entity.Team.ENEMY and hitbox.is_damageable() \
		and owns_hitbox(hitbox)


func owns_hitbox(hitbox: Hitbox) -> bool:
	# PartHitbox sits directly on a boss but routes health to its BossPart child.
	return _live() and hitbox.team == Entity.Team.ENEMY \
		and (world.ctx.enemies.has(hitbox.entity()) or world.ctx.enemies.has(hitbox.get_parent()))


func _live() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.bullets) and not world.bullets.pools.is_empty()


static func vec(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if raw is Vector2:
		return raw
	if raw is Array and raw.size() == 2:
		return Vector2(float(raw[0]), float(raw[1]))
	return fallback


static func contains(payload: Dictionary, shape: StringName, point: Vector2, radius: float) -> bool:
	var start := vec(payload.get("pos", payload.get("start", [0.0, 0.0])))
	if shape == &"circle":
		return point.distance_to(start) <= maxf(0.0, float(payload.get("radius", 0.0))) + radius
	var end := vec(payload.get("end", start))
	if shape == &"ray":
		var aim := vec(payload.get("aim", Vector2.RIGHT)).normalized()
		end = start + aim * clampf(float(payload.get("length", 480.0)), 0.0, 2000.0)
	elif shape != &"segment":
		return false
	var nearest := Geometry2D.get_closest_point_to_segment(point, start, end)
	return point.distance_to(nearest) <= maxf(0.0, float(payload.get("width", 12.0))) * 0.5 + radius
