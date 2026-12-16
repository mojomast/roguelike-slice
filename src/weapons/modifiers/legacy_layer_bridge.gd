class_name LegacyLayerBridge
extends RefCounted
## Converts the raw v1 LayerStack into FamilyComposer picks without changing
## that inventory. Larger priority means older acquisition, so the first saved
## delivery and movement win deterministically rather than by id sorting.


static func picks(stack: LayerStack) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if stack == null:
		return out
	var has_delivery := false
	var movement_profiles: Array[Dictionary] = []
	var catalog := ModifierCatalog.new()
	for index in stack.order.size():
		var id := stack.order[index]
		var definition := LayerLibrary.layer(id)
		if definition == null:
			continue
		var copies := stack.stacks_of(id)
		var priority := float(stack.order.size() - index)
		var family := catalog.map_layer(id)
		match definition.kind:
			LayerDef.Kind.PATTERN:
				var profile := _pattern_params(definition, copies)
				if family == FamilyComposer.FAMILY_MOVEMENT:
					var movement := profile.duplicate(true)
					movement["speed_mult"] = 1.0
					_append_copies(out, family, id, movement, copies, priority)
					movement_profiles.append({
						"id": id, "params": profile, "copies": copies, "priority": priority,
					})
				else:
					_append_copies(out, FamilyComposer.FAMILY_DELIVERY, id,
						profile, copies, priority)
					has_delivery = true
			LayerDef.Kind.BEHAVIOR:
				if family == FamilyComposer.FAMILY_MOVEMENT:
					_append_copies(out, family, id,
						_movement_params(definition, copies), copies, priority)
				else:
					_append_copies(out, FamilyComposer.FAMILY_DELIVERY, id,
						_behavior_params(definition, copies), copies, priority)
					has_delivery = true
			LayerDef.Kind.ELEMENT:
				_append_copies(out, FamilyComposer.FAMILY_ELEMENT, id,
					_effect_params(definition), copies, priority)
			LayerDef.Kind.TRIGGER:
				_append_copies(out, FamilyComposer.FAMILY_TRIGGER, id,
					_effect_params(definition), copies, priority)
	# A movement-mapped pattern is still a gun profile. Supply that profile only
	# when no independently acquired delivery exists (wave-only, helix-only...).
	if not has_delivery:
		for entry: Dictionary in movement_profiles:
			_append_copies(out, FamilyComposer.FAMILY_DELIVERY,
				StringName(entry["id"]), entry["params"] as Dictionary,
				int(entry["copies"]), float(entry["priority"]))
			break
	return out


static func _append_copies(out: Array[Dictionary], family: StringName,
		id: StringName, params: Dictionary, copies: int, priority: float) -> void:
	for _copy in maxi(1, copies):
		var row := params.duplicate(true)
		row["priority"] = priority
		out.append({"family": family, "id": id, "params": row})


static func _pattern_params(definition: LayerDef, copies: int) -> Dictionary:
	var extra := maxi(0, copies - 1)
	return {
		"count": definition.count + extra,
		"speed": definition.speed,
		"life": definition.duration,
		"radius": definition.radius,
		"spread": definition.spread_deg * (1.0 + 0.12 * float(extra)),
		"motion": definition.motion,
		"helix": 18.0 if (definition.motion & LayerDef.MOTION_HELIX) != 0 else 0.0,
		"returning": (definition.motion & LayerDef.MOTION_RETURN) != 0,
	}


static func _behavior_params(definition: LayerDef, copies: int) -> Dictionary:
	var amount := definition.count * copies
	var params := _base_delivery()
	params["motion"] = 0
	match definition.mode:
		LayerDef.PIERCE:
			params["pierce"] = amount
		LayerDef.BOUNCE:
			params["bounces"] = amount
		LayerDef.SPLIT:
			params["split"] = amount
		LayerDef.CHAIN:
			params["chain"] = amount
		LayerDef.RETURN:
			params["returning"] = true
		LayerDef.FORK:
			params["count"] = 1 + amount
	return params


static func _movement_params(definition: LayerDef, _copies: int) -> Dictionary:
	return {
		"motion": 0,
		"homing": maxf(definition.speed, 4.0) if definition.mode == LayerDef.HOMING else 0.0,
		"phase": definition.mode == LayerDef.PHASE,
		"speed_mult": 1.0,
	}


static func _effect_params(definition: LayerDef) -> Dictionary:
	return {
		"damage_scale": definition.damage_scale,
		"duration": definition.duration,
		"count": float(definition.count),
		"radius": definition.radius,
	}


static func _base_delivery() -> Dictionary:
	return {
		"count": 1,
		"speed": 480.0,
		"life": 0.75,
		"radius": 12.0,
		"spread": 0.0,
	}
