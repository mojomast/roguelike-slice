class_name ArchetypeRequests
extends RefCounted
## Catalog operation dispatcher. Causes belong to the executor; reservations
## for wells/orbits belong to their behaviour, including refused captures.


static func route(executor: ArchetypeExecutor, slot: int, output: Dictionary,
		policy: Dictionary) -> void:
	var space := executor.space
	var op := StringName(policy.get("op", &""))
	var id := int(output.get("id", 0))
	var at := HorizontalArchetypeOperations.vec(output.get("pos"))
	var velocity := HorizontalArchetypeOperations.vec(output.get("vel"))
	var accepted := false
	match op:
		&"target_impulse":
			accepted = space.apply_target_impulse(id, velocity)
		&"projectile_impulse":
			accepted = space.nudge_projectile(id, velocity)
		&"construct", &"capture":
			var cause_id := _create(executor, slot, output, op)
			if cause_id > 0:
				if op == &"construct":
					accepted = space.sync_construct(cause_id, output)
				else:
					accepted = space.capture_projectile(id, _metadata(executor, cause_id))
					if accepted:
						space.sync_construct(cause_id, _orbit_view(output))
				if not accepted:
					executor.retire_cause(cause_id, &"request_refused")
		&"erase_construct":
			var cause_id := _find(executor, slot, id, &"construct")
			if cause_id > 0:
				executor.retire_cause(cause_id, &"collapse")
				accepted = true
		&"hold", &"release":
			var cause_id := _find(executor, slot, id, &"capture")
			if cause_id > 0:
				if op == &"hold":
					accepted = space.hold_projectile(id, at)
					if accepted:
						space.sync_construct(cause_id, _orbit_view(output))
				else:
					var cause := executor._causes[cause_id] as Dictionary
					var event := executor._output_event(slot, output)
					event.damage_kind = &"gravity"
					cause["event"] = event
					accepted = space.release_projectile(id, at, velocity,
						event.damage, _metadata(executor, cause_id))
					# The reservation was released by the behaviour. The cause now
					# follows the real friendly projectile until pool retirement.
					cause["operation"] = &"projectile"
					cause["persistent"] = true
					space.sync_construct(cause_id, {"retired": true})
				if not accepted:
					executor.retire_cause(cause_id, &"request_refused")
		_:
			executor._refuse_route(executor._configured_ids[slot],
				StringName(output.get("kind", &"")))
	var behaviour := executor.behaviour_for(slot)
	if accepted and op in [&"construct", &"release"] and not output.get("restored_view", false):
		executor._audio.cue(executor.rack, slot, &"attack")
	if behaviour != null:
		behaviour.on_operation_result(output, accepted)


static func _create(executor: ArchetypeExecutor, slot: int, output: Dictionary,
		op: StringName) -> int:
	if executor._causes.size() >= ArchetypeExecutor.MAX_CAUSES:
		return 0
	var id := executor._next_cause
	executor._next_cause += 1
	var expires := INF
	if op == &"construct":
		expires = executor.rack.mechanic_time + maxf(0.0, float(output.get("ttl", 0.0)))
	executor._causes[id] = {"slot": slot, "release": 0, "expires": expires,
		"event": executor._output_event(slot, output), "space": weakref(executor.space),
		"operation": op, "request_id": int(output.get("id", 0))}
	IdentityLaunch.attach(executor._causes[id], executor.launches.slots[slot])
	return id


static func _find(executor: ArchetypeExecutor, slot: int, request_id: int,
		op: StringName) -> int:
	for key: int in executor._causes:
		var cause := executor._causes[key] as Dictionary
		var owner := cause["space"] as WeakRef
		if int(cause["slot"]) == slot and cause.get("operation", &"") == op \
				and int(cause.get("request_id", 0)) == request_id \
				and owner.get_ref() == executor.space:
			return key
	return 0


static func _metadata(executor: ArchetypeExecutor, id: int) -> Dictionary:
	var cause := executor._causes[id] as Dictionary
	var event := cause["event"] as EffectEvent
	var metadata := {"cause_id": id, "slot": int(cause["slot"]), "event": event,
		"archetype_id": event.archetype_id, "effect_id": event.effect_id}
	IdentityLaunch.attach(metadata, cause)
	return metadata


static func _orbit_view(output: Dictionary) -> Dictionary:
	return {"kind": &"orbit", "pos": output.get("pos", Vector2.ZERO),
		"radius": 6.0, "ttl": maxf(0.02, float(output.get("ttl", 0.0)))}


static func sync_constructs(executor: ArchetypeExecutor, slot: int,
		descriptors: Array[Dictionary]) -> void:
	var seen := {}
	for index in mini(descriptors.size(), 16):
		var row := descriptors[index]
		var id := int(row.get("id", index + 1))
		var cause_id := _find(executor, slot, id, &"snapshot_construct")
		if cause_id == 0:
			row["id"] = id
			cause_id = _create(executor, slot, row, &"snapshot_construct")
		if cause_id == 0:
			continue
		row["ttl"] = 0.1
		seen[cause_id] = true
		if not executor.space.sync_construct(cause_id, row):
			executor.retire_cause(cause_id, &"view_refused")
	for cause_id: int in executor._causes.keys():
		var cause := executor._causes[cause_id] as Dictionary
		var owner := cause["space"] as WeakRef
		if int(cause["slot"]) == slot and cause.get("operation", &"") == &"snapshot_construct" \
				and owner.get_ref() == executor.space and not seen.has(cause_id):
			executor.retire_cause(cause_id, &"construct_expired")
