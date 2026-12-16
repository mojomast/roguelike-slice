class_name RailWeaponLayerFx
extends RefCounted
## Rail-local element racks and triggers; all numbers come from LayerLibrary.
var racks: Dictionary = {}
var marked: Dictionary = {}
var leech := 0.0
var health_cap := 0.0


func clear() -> void:
	racks.clear()
	marked.clear()
	leech = 0.0


func copy_scale(stack: LayerStack, id: StringName, composition: Dictionary = {}) -> float:
	var copies := ResolvedWeave.copy_count(composition, stack, id)
	return 1.0 + 0.35 * maxi(0, copies - 1)


func rack(id: int) -> Dictionary:
	if not racks.has(id):
		racks[id] = {"amp": 1.0, "dots": {}, "present": {}, "cooldowns": {}}
	return racks[id]


func tick(r: RailWeapons, sim: RailWeaponLayers, dt: float) -> void:
	for id: int in racks.keys():
		if not r.space.exists(id):
			racks.erase(id)
			marked.erase(id)
			continue
		var state: Dictionary = racks[id]
		for element: StringName in state.dots:
			var dot: Dictionary = state.dots[element]
			var left := float(dot.left)
			if left > 0.0:
				sim.hurt(r, id, float(dot.dps) * minf(dt, left) * float(state.amp),
					r.space.position(id), dot.plan, dot.look, dot.root)
				dot.left = maxf(0.0, left - dt)
		for key: StringName in state.cooldowns:
			state.cooldowns[key] = maxf(0.0, float(state.cooldowns[key]) - dt)
	for id: int in marked.keys():
		if not r.space.exists(id):
			marked.erase(id)


func elements(r: RailWeapons, sim: RailWeaponLayers, p: Dictionary, id: int,
		amount: float, at: Vector3) -> void:
	# Campaign damage removes lethal victims synchronously. The contact still
	# owns its elemental payload, including chains/reactions around that point.
	var composition: Dictionary = p.get("composition", {})
	var state := rack(id)
	for key: StringName in p.elements:
		var definition := LayerLibrary.layer(key)
		if definition.mode == LayerDef.AMP:
			state.amp = maxf(float(state.amp), definition.damage_scale)
		state.present[key] = true
	for key: StringName in p.elements:
		var definition := LayerLibrary.layer(key)
		if definition.mode == LayerDef.AMP:
			continue
		var scaled := amount * definition.damage_scale * float(p.element_scale) * \
			copy_scale(p.stack, key, composition)
		if definition.mode == LayerDef.DOT:
			state.dots[key] = {"dps": scaled, "left": definition.duration,
				"plan": composition, "look": p.look, "root": int(p.depth) == 0}
		else:
			sim.hurt(r, id, scaled * float(state.amp), at, composition, p.look, int(p.depth) == 0)
			if definition.count > 0:
				chain(r, sim, at, id, scaled, mini(definition.count, LayerBalance.MAX_CHAIN),
					definition.color, p.look)
	_reactions(r, sim, state, amount * float(state.amp), at, int(p.depth), p.look, composition)
	if not r.space.exists(id):
		racks.erase(id)
		marked.erase(id)


func trigger(r: RailWeapons, sim: RailWeaponLayers, definition: LayerDef,
		stack: LayerStack, at: Vector3, amount: float, depth: int, look: Dictionary = {},
		composition: Dictionary = {}, selected_id: StringName = &"") -> void:
	if sim.budget <= 0 and not definition.on_kill:
		return
	amount *= copy_scale(stack, definition.id if selected_id == &"" else selected_id, composition)
	match definition.mode:
		LayerDef.EXPLODE:
			sim.explode(r, at, maxf(definition.radius, 24.0) * r.UNITS,
				amount * maxf(definition.damage_scale, 0.2), definition.color, look, composition)
		LayerDef.SPAWN, LayerDef.NOVA:
			var cap := LayerBalance.MAX_VOLLEY if definition.mode == LayerDef.NOVA else 4
			var count := mini(definition.count, cap)
			fan(r, sim, at, count, amount * definition.damage_scale, depth, definition.color, look,
				composition)
		LayerDef.LIGHTNING:
			chain(r, sim, at, -1, amount * definition.damage_scale, definition.count, definition.color, look)
		LayerDef.LEECH:
			var gain := maxf(amount, 0.0) * definition.damage_scale
			leech += gain
			if r.mode.current_health() > 0.0:
				r.mode._health_current = minf(health_cap, r.mode._health_current + gain)
				r.mode._health_state["current"] = r.mode._health_current
		LayerDef.MARK:
			var id := r.space.nearest(at, 280.0 * r.UNITS, r.space.empty)
			if id >= 0:
				marked[id] = definition.damage_scale * copy_scale(stack, definition.id, composition)


func chain(r: RailWeapons, sim: RailWeaponLayers, at: Vector3, skip: int,
		amount: float, hops: int, color: Color, look: Dictionary = {}) -> void:
	var visited := {skip: true}
	var points := PackedVector3Array([at])
	var cursor := at
	for _i in mini(hops, LayerBalance.MAX_CHAIN):
		if sim.budget <= 0 or amount <= 0.05:
			break
		var id := r.space.nearest(cursor, 280.0 * r.UNITS, visited, -INF, true)
		if id < 0:
			break
		# Side woven chains exclude only the last hop; base CHAIN guns have a
		# separate all-visited policy. Sparse encounters may bounce A-B-A.
		visited.clear()
		visited[id] = true
		cursor = r.space.position(id)
		points.append(cursor)
		sim.hurt(r, id, amount, cursor)
		amount *= 0.65
	if points.size() > 1:
		var p := RailWeaponFire.line(r, &"arc", at, cursor, 0.08, &"chain_arc", color, look)
		if not p.is_empty():
			p.points = points
			p.color = color


func fan(r: RailWeapons, sim: RailWeaponLayers, at: Vector3, count: int,
		amount: float, depth: int, color: Color, look: Dictionary = {},
		composition: Dictionary = {}) -> void:
	if depth >= LayerBalance.MAX_RECURSION:
		return
	for i in maxi(0, count):
		var angle := TAU * i / maxi(1, count)
		var velocity := Vector3(sin(angle), 0, cos(angle)) * 420.0 * r.UNITS
		sim.child(r, {}, at, velocity, amount, depth + 1, 0, look, composition)
	RailWeaponFire.burst(r, at, &"hit_spark", color, 0.25, &"burst", look)


func _reactions(r: RailWeapons, sim: RailWeaponLayers, state: Dictionary,
		amount: float, at: Vector3, depth: int, look: Dictionary, composition: Dictionary) -> void:
	for a: StringName in state.present:
		for b: StringName in state.present:
			if String(a) >= String(b):
				continue
			var reaction := LayerLibrary.reaction_for(a, b)
			if reaction == null or float(state.cooldowns.get(reaction.id, 0.0)) > 0.0:
				continue
			state.cooldowns[reaction.id] = 0.45
			if not sim.reaction_ids.has(reaction.id):
				sim.reaction_ids.append(reaction.id)
			sim.explode(r, at, reaction.radius * r.UNITS, amount * reaction.damage_scale,
				reaction.color, look, composition)
			fan(r, sim, at, mini(reaction.spawn, 4), amount * 0.35, depth, reaction.color, look,
				composition)
