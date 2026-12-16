class_name RailWeaponStatus
extends RefCounted
## CombatFeel's base-weapon statuses, with rail IDs instead of side entities.
## Shock spreads status/slow only; CombatFeel does not add secondary damage
## or constrain enemy movement. Burn is the only periodic health change.
var racks: Dictionary = {}
var chain_queries := 0


func clear() -> void:
	racks.clear()
	chain_queries = 0


func status_for(id: int) -> StatusEffects:
	return racks.get(id) as StatusEffects


func _rack(id: int) -> StatusEffects:
	if not racks.has(id):
		racks[id] = StatusEffects.new()
	return racks[id] as StatusEffects


func tick(r: RailWeapons, dt: float) -> void:
	for id: int in racks.keys():
		if not r.space.exists(id):
			racks.erase(id)
			continue
		var fx := status_for(id)
		var damage := float(fx.tick(dt).damage)
		if damage > 0.0:
			r.hurt(id, damage, r.space.position(id))
		if not r.space.exists(id):
			racks.erase(id)


func note_hit(r: RailWeapons, id: int, essence: StringName, damage: float) -> void:
	if not r.space.damageable(id):
		return
	if essence == &"beam":
		_rack(id).apply(StatusEffects.Kind.BURN, CombatFeel.BURN_DPS, CombatFeel.BURN_DURATION_S)
	elif essence == &"arc":
		var fx := _rack(id)
		fx.apply(StatusEffects.Kind.SHOCK, maxf(damage, 0.0), CombatFeel.SHOCK_DURATION_S)
		fx.apply(StatusEffects.Kind.SLOW, CombatFeel.SLOW_POWER, CombatFeel.SLOW_DURATION_S)
		_chain(r, id, fx)


func _chain(r: RailWeapons, origin: int, fx: StatusEffects) -> void:
	chain_queries += 1
	var cursor := r.space.position(origin)
	var visited := {origin: true}
	var mult := StatusEffects.CHAIN_FIRST_MULT
	# StatusEffects.chain_targets is 2D. Preserve its distance/tie policy in 3D
	# while sharing its authored radius, hop cap, falloff and status model.
	for _hop in StatusEffects.CHAIN_COUNT:
		var selected := -1
		var best := INF
		for id in r.space.ids:
			if visited.has(id) or not r.space.exists(id):
				continue
			var distance := cursor.distance_to(r.space.position(id)) / r.UNITS
			if distance > StatusEffects.CHAIN_RADIUS:
				continue
			if distance < best - StatusEffects.EPSILON:
				selected = id
				best = distance
		if selected < 0:
			break
		visited[selected] = true
		cursor = r.space.position(selected)
		var other := _rack(selected)
		other.apply(StatusEffects.Kind.SHOCK, fx.shock_power() * mult, CombatFeel.SHOCK_DURATION_S)
		other.apply(StatusEffects.Kind.SLOW, CombatFeel.SLOW_POWER * 0.5, CombatFeel.SLOW_DURATION_S)
		mult *= StatusEffects.CHAIN_HOP_FALLOFF
