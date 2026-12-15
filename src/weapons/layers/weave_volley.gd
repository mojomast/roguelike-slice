class_name WeaveVolley
extends RefCounted
## Turns a LayerStack into one volley plan, then arms a pooled shot from it.
## Patterns take the max of count, speed and spread and OR their motion bits.
## Behaviors stack by mode. The plan is data; LayerSim owns the pool.

static func plan(stack: LayerStack) -> Dictionary:
	var count := 1
	var speed := 480.0
	var life := 0.75
	var radius := LayerSim.SHOT_RADIUS
	var spread := 0.0
	var motion := 0
	var pierce := 0
	var bounces := 0
	var homing := 0.0
	var split := 0
	var chain := 0
	var helix := 0.0
	var returning := false
	var phase := false
	for id in stack.ids_of(LayerDef.Kind.PATTERN):
		var def := LayerLibrary.layer(id)
		var copies := stack.stacks_of(id)
		motion |= def.motion
		count = maxi(count, def.count + maxi(0, copies - 1))
		speed = maxf(speed, def.speed)
		life = maxf(life, def.duration)
		radius = maxf(radius, def.radius)
		spread = maxf(spread, def.spread_deg * (1.0 + 0.12 * float(maxi(0, copies - 1))))
		if (def.motion & LayerDef.MOTION_HELIX) != 0:
			helix = maxf(helix, 18.0)
		if (def.motion & LayerDef.MOTION_RETURN) != 0:
			returning = true
	for id in stack.ids_of(LayerDef.Kind.BEHAVIOR):
		var def := LayerLibrary.layer(id)
		var copies := stack.stacks_of(id)
		var n := def.count * copies
		match def.mode:
			LayerDef.PIERCE:
				pierce += n
			LayerDef.BOUNCE:
				bounces += n
			LayerDef.HOMING:
				homing = maxf(homing, maxf(def.speed, 4.0))
			LayerDef.SPLIT:
				split += n
			LayerDef.CHAIN:
				chain += n
			LayerDef.RETURN:
				returning = true
			LayerDef.PHASE:
				phase = true
			LayerDef.FORK:
				count += n
	count = clampi(count, 1, LayerBalance.MAX_VOLLEY)
	return {
		"count": count, "speed": speed, "life": life, "radius": radius,
		"spread": spread, "motion": motion, "pierce": pierce, "bounces": bounces,
		"homing": homing, "split": mini(split, 3), "chain": mini(chain, LayerBalance.MAX_CHAIN),
		"helix": helix, "returning": returning, "phase": phase,
	}


static func arm(sim: LayerSim, shot: WeaveShot, origin: Vector2, plan: Dictionary, index: int, count: int, damage: float, depth: int) -> void:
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
	shot.damage = damage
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
	shot.orbit_arm = 34.0 if shot.orbit != 0.0 else 0.0
	shot.orbit_angle = TAU * float(index) / float(maxi(count, 1))
	shot.elements.clear()
	shot.triggers.clear()
	if sim._stack != null:
		for element_id in sim._stack.ids_of(LayerDef.Kind.ELEMENT):
			shot.elements.append(element_id)
	if sim._stack != null:
		for id in sim._stack.ids_of(LayerDef.Kind.TRIGGER):
			var def := LayerLibrary.layer(id)
			if def != null and not def.on_kill:
				shot.triggers.append(id)
	sim.max_depth_seen = maxi(sim.max_depth_seen, depth)
	if shot.mine:
		shot.vel = Vector2(minf(shot.speed, 80.0), 0.0)


