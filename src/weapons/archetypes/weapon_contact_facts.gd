class_name WeaponContactFacts
extends RefCounted
## Ordinary guns keep their damage authority. This boundary observes its actual
## HP outcome and preserves launch ownership for delayed hit/kill consumers.


static func launch(executor: ArchetypeExecutor, weapon: WeaponDef) -> Dictionary:
	if executor.rack == null or executor.space == null or weapon == null:
		return {}
	var slot := executor.rack.active
	var event := EffectEvent.new()
	event.source_id = executor.space.source_id()
	event.archetype_id = &"weapon"
	event.effect_id = weapon.id
	event.damage_kind = &"electric" if weapon.essence == &"arc" else weapon.essence
	event.tick = executor.rack.mechanic_tick
	event.payload = {"slot": slot, "owner": executor._owner_serials[slot],
		"build_identity": executor.rack.slots[slot].archetype_id}
	return {"ordinary": true, "slot": slot, "event": event}


static func apply(executor: ArchetypeExecutor, world: WorldContext, hitbox: Hitbox,
		amount: float, at: Vector2, cause: Dictionary, weave: LayerSim = null) -> void:
	var original := cause.get("event") as EffectEvent
	if original == null and not cause.has("plan"):
		world.damage(hitbox, amount, at)
		return
	var health := hitbox.health()
	if health == null or not hitbox.is_damageable() or amount <= 0.0:
		return
	var before := health.hp
	var position := hitbox.global_position
	world.damage(hitbox, amount, at)
	var effective := maxf(0.0, before - health.hp)
	if effective <= 0.0:
		return
	var killed := before > 0.0 and health.is_dead
	var overkill := maxf(0.0, amount - before) if killed else 0.0
	if killed and weave != null and cause.has("plan"):
		weave.note_accepted_kill(world, at, cause.plan, overkill)
	if original == null:
		return
	var event := EffectEvent.from_dict(original.to_dict())
	event.target_id = hitbox.get_instance_id()
	event.damage = amount
	event.payload["position"] = position
	event.payload["contact_pos"] = at
	event.payload["death_pos"] = position
	executor.note_accepted_contact(int(cause.get("slot", 0)), event,
		{"accepted": true, "damage": effective, "killed": killed,
		"overkill": overkill})
