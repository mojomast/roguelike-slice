class_name WeaveVolley
extends RefCounted
## The one composition boundary for side and rail. FamilyComposer selects family
## slots; this adapter restores the live LayerDef/arming schema and live caps.


static func resolve(stack: LayerStack, picks: Array[Dictionary] = [],
		revision: int = -1, slot: int = -1) -> Dictionary:
	var raw_counts: Dictionary = {}
	var raw_signature := "empty|"
	if stack != null:
		for id: StringName in stack.order:
			raw_counts[id] = stack.stacks_of(id)
		raw_signature = stack.signature()
	var selected := picks
	if selected.is_empty() and stack != null:
		selected = LegacyLayerBridge.picks(stack)
	var base := {
		"count": 1,
		"speed": 480.0,
		"life": 0.75,
		"radius": LayerSim.SHOT_RADIUS,
		"spread": 0.0,
		"damage": 1.0,
		"motion": 0,
		"pierce": 0,
		"bounces": 0,
		"homing": 0.0,
		"split": 0,
		"chain": 0,
		"helix": 0.0,
		"returning": false,
		"phase": false,
	}
	var plan := FamilyComposer.compose(base, selected)
	plan["count"] = clampi(int(plan["count"]), 1, LayerBalance.MAX_VOLLEY)
	plan["split"] = clampi(int(plan["split"]), 0, 3)
	plan["chain"] = clampi(int(plan["chain"]), 0, LayerBalance.MAX_CHAIN)
	plan["damage_scale"] = float(plan.get("damage", 1.0))
	plan["stack_counts"] = raw_counts
	if picks.is_empty():
		plan["element_copy_counts"] = raw_counts.duplicate()
		plan["trigger_copy_counts"] = raw_counts.duplicate()
	else:
		plan["element_copy_counts"] = (plan["element_stacks"] as Dictionary).duplicate()
		plan["trigger_copy_counts"] = (plan["trigger_stacks"] as Dictionary).duplicate()
	plan["revision"] = revision
	plan["slot"] = slot
	plan["explicit"] = not picks.is_empty()
	plan["resolution_key"] = "%d|%s|%s" % [
		revision, raw_signature, selection_key(picks),
	]
	plan["presentation_signature"] = "%s|active:%s" % [
		raw_signature, String(plan.get("signature", "")),
	]
	return ResolvedWeave.frozen(plan)


static func selection_key(picks: Array[Dictionary]) -> String:
	# Empty explicit picks mean legacy resolution. The raw stack key already
	# covers every bridge input, so cache lookup need not rebuild those picks.
	if picks.is_empty():
		return "legacy"
	return "explicit:" + FamilyComposer.params_signature(picks)


static func plan(stack: LayerStack) -> Dictionary:
	return resolve(stack)


static func gap(composition: Dictionary) -> float:
	return LayerBalance.VOLLEY_GAP * (2 if composition.transformation == &"beam_to_pulses" else 1)


static func kill_trigger(id: StringName) -> LayerDef:
	# Destruction is the catalog name for the authored kill ring.
	var definition := LayerLibrary.layer(&"nova" if id == &"on_destruction" else id)
	return definition if definition != null and definition.on_kill else null


static func impact_trigger(id: StringName, composition: Dictionary) -> LayerDef:
	# Catalog builds can attach a field to on_hit without a legacy explode pick.
	if id == &"on_hit" and composition.get("transformation") == &"explosions_to_fields":
		return LayerLibrary.layer(&"explode")
	return LayerLibrary.layer(id)


static func summary(stack: LayerStack, resolved: Dictionary) -> String:
	var owned := stack.compact() if stack != null else ""
	var delivery := _selection_name(StringName(resolved.get("delivery", &"standard")))
	var movement := _selection_name(StringName(resolved.get("movement", &"none")))
	return "%s  [Active: %s + %s]" % [owned, delivery, movement]


static func _selection_name(id: StringName) -> String:
	var definition := LayerLibrary.layer(id)
	if definition != null:
		return definition.display_name
	return String(id).capitalize()


static func arm(sim: LayerSim, shot: WeaveShot, origin: Vector2, plan: Dictionary,
		index: int, count: int, damage: float, depth: int) -> void:
	var motion := int(plan.motion)
	var dir := Vector2.RIGHT
	if (motion & LayerDef.MOTION_RADIAL) != 0:
		dir = Vector2.from_angle(TAU * float(index) / float(maxi(count, 1)))
	elif count > 1 and float(plan.spread) > 0.0:
		var span := deg_to_rad(float(plan.spread))
		var t := 0.0 if count == 1 else float(index) / float(count - 1) - 0.5
		dir = Vector2.from_angle(t * span)
	shot.pos = origin
	shot.origin = origin
	shot.dir = dir
	shot.speed = float(plan.speed)
	shot.vel = dir * shot.speed
	# Pulses trade frequency for impulse without adding another damage stream.
	shot.damage = damage * 2.0 if plan.transformation == &"beam_to_pulses" else damage
	shot.radius = float(plan.radius)
	shot.life = float(plan.life)
	shot.age = 0.0
	shot.travel = 0.0
	shot.depth = depth
	shot.pierce = int(plan.pierce)
	shot.bounces = int(plan.bounces)
	shot.homing = float(plan.homing)
	shot.split = int(plan.split)
	shot.chain = int(plan.chain)
	shot.helix = float(plan.helix)
	shot.returning = bool(plan.returning)
	shot.phase = bool(plan.phase)
	shot.phased = false
	shot.mine = (motion & LayerDef.MOTION_MINE) != 0
	shot.orbit = 3.2 if (motion & LayerDef.MOTION_ORBIT) != 0 else 0.0
	if plan.transformation == &"projectiles_to_orbiters":
		shot.orbit = TAU / shot.life
		shot.mine = false
	shot.orbit_arm = 34.0 if shot.orbit != 0.0 else 0.0
	shot.orbit_angle = TAU * float(index) / float(maxi(count, 1))
	shot.composition = plan
	shot.elements.clear()
	shot.triggers.clear()
	var element_ids: Variant = plan.get("elements", [])
	if typeof(element_ids) == TYPE_ARRAY:
		for raw_id: Variant in element_ids:
			shot.elements.append(StringName(raw_id))
	var trigger_ids: Variant = plan.get("triggers", [])
	if typeof(trigger_ids) == TYPE_ARRAY:
		for raw_id: Variant in trigger_ids:
			var id := StringName(raw_id)
			var definition := impact_trigger(id, plan)
			if definition != null and not definition.on_kill:
				shot.triggers.append(id)
	sim.max_depth_seen = maxi(sim.max_depth_seen, depth)
	if shot.mine:
		shot.vel = Vector2(minf(shot.speed, 80.0), 0.0)
