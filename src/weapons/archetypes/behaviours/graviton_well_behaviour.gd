class_name GravitonWellBehaviour
extends ArchetypeBehaviour
## EVO-WPN-GRAV: Graviton Well (A02) runtime behaviour.
##
## Behaviour context contract (ctx Dictionary) read by this behaviour:
##   "position": Vector2  - emitter position for on_fire
##   "aim": Vector2       - normalised firing direction (zero falls back to RIGHT)
##   "time": float        - caller-owned seconds (never read from OS clocks)
##   "tick": int          - caller-owned fixed tick index
##   "rng": RandomNumberGenerator - caller-supplied; never created or consumed here
##   "budget": EffectBudget       - admission control for every submitted event
##   "source_id": int             - attribution source for emitted events
##   "targets": Array of {id:int, pos:Vector2, hp:float}
##   "incoming": Array of {id:int, pos:Vector2, vel:Vector2, interaction:int}
##                where interaction is a ProjectileClass.Kind value.
##
## The behaviour never mutates the world. It submits attributed EffectEvents
## through budget.submit (cosmetic_only for visuals) and queues spawn/request
## dictionaries in outputs(): Array[Dictionary], each carrying at least
## {kind, pos, vel, damage, ttl}. outputs() drains and returns the pending
## requests since the previous call. Every collection and per-tick count is
## bounded by the constants below (and by EffectBudget for submitted events).
## Same inputs + seed produce identical outputs; rng is accepted but unused.
## snapshot() / restore() round-trip JSON-safe state.

const ARCHETYPE_ID: StringName = &"graviton_well"
const EVO_PERIHELION: StringName = &"perihelion_engine"
const EVO_TIDAL: StringName = &"tidal_cathedral"

const MAX_ACTIVE_WELLS := 4
const MAX_WELLS_PER_FIRE := 2
const MAX_ORBIT_CAPTURES := 6
const MAX_PENDING_OUTPUTS := 128
const MAX_TARGET_NUDGES_PER_TICK := 24
const MAX_PROJECTILE_NUDGES_PER_TICK := 16
const MAX_NUDGES_PER_TICK := 40
const MAX_EVENTS_PER_TICK := 48
const MAX_TARGETS_SCANNED := 64
const MAX_INCOMING_SCANNED := 64
const MAX_AFFECTED_TARGETS := 32
const MAX_CHARGE_ENERGY := 3

const BASE_RADIUS := 140.0
const BASE_STRENGTH := 900.0
const BASE_TTL := 1.2
const BASE_COLLAPSE_DAMAGE := 3.0
const DENSITY_DAMAGE_BONUS := 0.5
const CHARGE_RADIUS_BONUS := 0.15
const CHARGE_STRENGTH_BONUS := 0.20
const CHARGE_DAMAGE_BONUS := 0.25
const MIN_DISTANCE := 0.001
## Snapshot floats are quantised to this grid so JSON round-trips are exact.
const SNAPSHOT_SCALE := 1000000.0
const SNAPSHOT_QUANTUM := 1.0 / SNAPSHOT_SCALE
const TIDAL_HALF_SEPARATION := 80.0
const TIDAL_SHOCKWAVE_TTL := 0.6
const ORBIT_MIN_RADIUS := 12.0
const ORBIT_RELEASE_SPEED := 260.0
const ORBIT_DEFAULT_CAP := 6
const ORBIT_DEFAULT_SECONDS := 0.8
const ORBIT_DEFAULT_DAMAGE_SCALE := 0.5
const TIDAL_DEFAULT_LINK_RANGE := 240.0
const TIDAL_DEFAULT_CORRIDOR_SECONDS := 2.0
const TIDAL_DEFAULT_COLLAPSE_SCALE := 1.25

var definition: ArchetypeDef
var _evolutions: Dictionary = {}
var _next_well_id := 1
var _next_group_id := 1
var _wells: Array[Dictionary] = []
var _orbits: Array[Dictionary] = []
var _outbox: Array[Dictionary] = []
var _charge_energy := 0
var _reserved_secondaries := 0
var _nudges_this_tick := 0
var _events_this_tick := 0
var _wells_created_last_fire := 0
var _budget_ref: EffectBudget = null


func _init(p_def: ArchetypeDef = null, p_evolutions: Array = []) -> void:
	configure(p_def, p_evolutions)


func configure(p_def: ArchetypeDef = null, p_evolutions: Array = []) -> void:
	definition = p_def
	_evolutions.clear()
	for entry in p_evolutions:
		set_evolution(StringName(String(entry)))
	_reset_runtime()


## Enables or disables one evolution by id. Unknown ids are ignored.
func set_evolution(evolution_id: StringName, enabled: bool = true) -> void:
	if enabled and not _has_def_evolution(evolution_id):
		return
	if enabled:
		_evolutions[evolution_id] = true
	else:
		_evolutions.erase(evolution_id)


func clear_evolutions() -> void:
	_evolutions.clear()


func has_evolution(evolution_id: StringName) -> bool:
	return _evolutions.has(evolution_id)


func caps() -> Dictionary:
	return {
		"max_active_wells": MAX_ACTIVE_WELLS,
		"max_wells_per_fire": MAX_WELLS_PER_FIRE,
		"max_orbit_captures": MAX_ORBIT_CAPTURES,
		"max_pending_outputs": MAX_PENDING_OUTPUTS,
		"max_nudges_per_tick": MAX_NUDGES_PER_TICK,
		"max_events_per_tick": MAX_EVENTS_PER_TICK,
		"max_affected_targets": MAX_AFFECTED_TARGETS,
		"max_charge_energy": MAX_CHARGE_ENERGY,
	}


func counters() -> Dictionary:
	return {
		"active_wells": _wells.size(),
		"pending_outputs": _outbox.size(),
		"orbit_captures": _orbits.size(),
		"nudges_last_tick": _nudges_this_tick,
		"events_submitted_last_tick": _events_this_tick,
		"wells_created_last_fire": _wells_created_last_fire,
		"charge_energy": _charge_energy,
		"reserved_secondaries": _reserved_secondaries,
	}


## Returns and clears the pending spawn/request requests.
func outputs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _outbox:
		out.append(entry.duplicate(true))
	_outbox.clear()
	return out


func on_fire(ctx: Dictionary) -> void:
	_events_this_tick = 0
	_wells_created_last_fire = 0
	_budget_ref = _budget_from(ctx)
	var pos: Vector2 = _vec_from(ctx.get("position", Vector2.ZERO))
	var aim: Vector2 = _vec_from(ctx.get("aim", Vector2.RIGHT))
	if aim.length_squared() > 0.0:
		aim = aim.normalized()
	else:
		aim = Vector2.RIGHT
	var charge := clampi(_charge_energy, 0, MAX_CHARGE_ENERGY)
	var radius := _q(BASE_RADIUS * (1.0 + CHARGE_RADIUS_BONUS * float(charge)))
	var strength := _q(BASE_STRENGTH * (1.0 + CHARGE_STRENGTH_BONUS * float(charge)))
	var damage := _q(BASE_COLLAPSE_DAMAGE * (1.0 + CHARGE_DAMAGE_BONUS * float(charge)))
	var ttl := _q(BASE_TTL)
	var tidal := has_evolution(EVO_TIDAL)
	var collapse_scale := 1.0
	var group := 0
	var spawn_total := 1
	var half_sep := 0.0
	if tidal:
		var params := _evo_params(EVO_TIDAL)
		var link_range := clampf(float(params.get("link_range", TIDAL_DEFAULT_LINK_RANGE)), 1.0, 4000.0)
		ttl = _q(clampf(float(params.get("corridor_seconds", TIDAL_DEFAULT_CORRIDOR_SECONDS)), 0.05, 30.0))
		collapse_scale = _q(clampf(float(params.get("collapse_damage_scale", TIDAL_DEFAULT_COLLAPSE_SCALE)), 0.1, 5.0))
		half_sep = minf(TIDAL_HALF_SEPARATION, link_range * 0.5)
		group = _next_group_id
		_next_group_id += 1
		spawn_total = MAX_WELLS_PER_FIRE
	var free_slots := MAX_ACTIVE_WELLS - _wells.size()
	if free_slots >= spawn_total:
		for i in spawn_total:
			var offset := Vector2.ZERO
			if tidal:
				var perp := Vector2(-aim.y, aim.x)
				var side := 1.0 if i == 0 else -1.0
				offset = perp * half_sep * side
			_spawn_well(ctx, pos + offset, radius, strength, ttl, damage, group,
				collapse_scale, tidal, charge)
	_charge_energy = 0


func on_tick(dt: float, ctx: Dictionary) -> void:
	_nudges_this_tick = 0
	_events_this_tick = 0
	if dt <= 0.0:
		return
	_budget_ref = _budget_from(ctx)
	for well in _wells:
		well["ttl"] = _q(float(well["ttl"]) - dt)
		well["age"] = _q(float(well["age"]) + dt)
	_advance_orbits(dt, ctx)
	_collapse_expired(ctx)
	_pull_live_wells(dt, ctx)


func on_charge_stage(stage: int, ctx: Dictionary) -> void:
	_events_this_tick = 0
	_budget_ref = _budget_from(ctx)
	if definition != null and definition.charge_affinity == ArchetypeDef.Affinity.NONE:
		return
	if stage <= 0:
		return
	var clamped := clampi(stage, 1, MAX_CHARGE_ENERGY)
	_charge_energy = clampi(maxi(_charge_energy, clamped), 0, MAX_CHARGE_ENERGY)
	var event := _make_event(ctx, &"charge_accumulate", 0, 0.0, &"gravity")
	event.cosmetic_only = true
	event.payload = {"charge_energy": _charge_energy, "stage": stage}
	_submit(ctx, event, false)


func on_hit(_event: EffectEvent) -> void:
	pass


func on_cancel_charge(_reason: StringName, _ctx: Dictionary) -> void:
	_charge_energy = 0


func on_park(_reason: StringName) -> void:
	# Fields and captured hostile handles belong to this perspective. A new
	# perspective must never release a projectile it did not capture.
	on_swap(false)


func on_resume(budget: EffectBudget) -> void:
	_budget_ref = budget
	_charge_energy = 0
	_outbox.clear()
	# Pool serials are not persistent. Only existing fields reserve capacity.
	_orbits.clear()
	_reserved_secondaries = _wells.size()
	for well in _wells:
		_append_output({"kind": &"well_spawn", "id": well.id, "pos": well.pos,
			"radius": well.radius, "ttl": well.ttl, "restored_view": true})


func on_operation_result(request: Dictionary, accepted: bool) -> void:
	if accepted:
		return
	var kind := StringName(request.get("kind", &""))
	var id := int(request.get("id", 0))
	if kind == &"orbit_capture" or kind == &"orbit_hold":
		for index in range(_orbits.size() - 1, -1, -1):
			if int(_orbits[index]["projectile_id"]) == id:
				_orbits.remove_at(index)
				_release_secondaries({}, 1)
	elif kind == &"well_spawn":
		for index in range(_wells.size() - 1, -1, -1):
			if int(_wells[index]["id"]) == id:
				_wells.remove_at(index)
				_release_secondaries({}, 1)


func on_kill(_event: EffectEvent) -> void:
	pass


func on_reflect(_event: EffectEvent) -> void:
	pass


## False (and true) clear all live runtime state and release reserved secondaries.
func on_swap(in_or_out: bool) -> void:
	if _budget_ref != null and _reserved_secondaries > 0:
		_budget_ref.release_secondaries(_reserved_secondaries)
	if not in_or_out:
		_reset_runtime()
		return
	_reset_runtime()


func snapshot() -> Dictionary:
	var wells_data: Array[Dictionary] = []
	for well in _wells:
		wells_data.append({
			"id": int(well["id"]),
			"pos": _vec_to_data(well["pos"]),
			"radius": float(well["radius"]),
			"strength": float(well["strength"]),
			"ttl": float(well["ttl"]),
			"age": float(well["age"]),
			"damage": float(well["damage"]),
			"charge_energy": int(well["charge_energy"]),
			"link_group": int(well["link_group"]),
			"collapse_scale": float(well["collapse_scale"]),
			"tidal": bool(well["tidal"]),
		})
	var orbits_data: Array[Dictionary] = []
	for orbit in _orbits:
		orbits_data.append({
			"projectile_id": int(orbit["projectile_id"]),
			"well_id": int(orbit["well_id"]),
			"angle": float(orbit["angle"]),
			"radius": float(orbit["radius"]),
			"elapsed": float(orbit["elapsed"]),
			"duration": float(orbit["duration"]),
			"damage": float(orbit["damage"]),
		})
	var outbox_data: Array[Dictionary] = []
	for entry in _outbox:
		var safe: Variant = _json_safe(entry)
		if safe is Dictionary:
			outbox_data.append((safe as Dictionary).duplicate(true))
	var evo_list: Array[String] = []
	for id in _evolutions.keys():
		evo_list.append(String(id))
	evo_list.sort()
	return {
		"v": SNAPSHOT_VERSION,
		"evolutions": evo_list,
		"next_well_id": _next_well_id,
		"next_group_id": _next_group_id,
		"wells": wells_data,
		"orbits": orbits_data,
		"outbox": outbox_data,
		"charge_energy": _charge_energy,
		"reserved_secondaries": _reserved_secondaries,
		"nudges_last_tick": _nudges_this_tick,
		"events_last_tick": _events_this_tick,
		"wells_created_last_fire": _wells_created_last_fire,
	}


func restore(data: Dictionary) -> void:
	_reset_runtime()
	if data.has("evolutions") and data["evolutions"] is Array:
		for entry in data["evolutions"] as Array:
			_evolutions[StringName(String(entry))] = true
	_next_well_id = maxi(1, int(data.get("next_well_id", 1)))
	_next_group_id = maxi(1, int(data.get("next_group_id", 1)))
	_charge_energy = clampi(int(data.get("charge_energy", 0)), 0, MAX_CHARGE_ENERGY)
	_reserved_secondaries = maxi(0, int(data.get("reserved_secondaries", 0)))
	_nudges_this_tick = maxi(0, int(data.get("nudges_last_tick", 0)))
	_events_this_tick = maxi(0, int(data.get("events_last_tick", 0)))
	_wells_created_last_fire = maxi(0, int(data.get("wells_created_last_fire", 0)))
	var raw_wells: Variant = data.get("wells", [])
	if raw_wells is Array:
		for raw in raw_wells as Array:
			if _wells.size() >= MAX_ACTIVE_WELLS or not (raw is Dictionary):
				break
			var w: Dictionary = raw as Dictionary
			_wells.append({
				"id": maxi(1, int(w.get("id", 1))),
				"pos": _vec_from(w.get("pos", [0.0, 0.0])),
				"radius": maxf(0.0, float(w.get("radius", BASE_RADIUS))),
				"strength": maxf(0.0, float(w.get("strength", BASE_STRENGTH))),
				"ttl": float(w.get("ttl", 0.0)),
				"age": float(w.get("age", 0.0)),
				"damage": maxf(0.0, float(w.get("damage", BASE_COLLAPSE_DAMAGE))),
				"charge_energy": clampi(int(w.get("charge_energy", 0)), 0, MAX_CHARGE_ENERGY),
				"link_group": maxi(0, int(w.get("link_group", 0))),
				"collapse_scale": maxf(0.1, float(w.get("collapse_scale", 1.0))),
				"tidal": bool(w.get("tidal", false)),
			})
	var raw_orbits: Variant = data.get("orbits", [])
	if raw_orbits is Array:
		for raw in raw_orbits as Array:
			if _orbits.size() >= MAX_ORBIT_CAPTURES or not (raw is Dictionary):
				break
			var o: Dictionary = raw as Dictionary
			_orbits.append({
				"projectile_id": int(o.get("projectile_id", 0)),
				"well_id": int(o.get("well_id", 0)),
				"angle": float(o.get("angle", 0.0)),
				"radius": maxf(ORBIT_MIN_RADIUS, float(o.get("radius", ORBIT_MIN_RADIUS))),
				"elapsed": maxf(0.0, float(o.get("elapsed", 0.0))),
				"duration": maxf(0.001, float(o.get("duration", ORBIT_DEFAULT_SECONDS))),
				"damage": maxf(0.0, float(o.get("damage", 0.0))),
			})
	var raw_outbox: Variant = data.get("outbox", [])
	if raw_outbox is Array:
		for raw in raw_outbox as Array:
			if _outbox.size() >= MAX_PENDING_OUTPUTS or not (raw is Dictionary):
				break
			_outbox.append(_output_from_data(raw as Dictionary))


func _spawn_well(ctx: Dictionary, pos: Vector2, radius: float, strength: float, ttl: float,
		damage: float, group: int, collapse_scale: float, tidal: bool, charge: int) -> void:
	if _wells.size() >= MAX_ACTIVE_WELLS:
		return
	var wid := _next_well_id
	_next_well_id += 1
	var event := _make_event(ctx, &"well_spawn", 0, 0.0, &"gravity")
	event.secondary_count = 1
	event.payload = {"well_id": wid, "radius": radius, "strength": strength, "ttl": ttl}
	if not _submit(ctx, event, true):
		_next_well_id = wid
		return
	_wells.append({
		"id": wid,
		"pos": pos,
		"radius": radius,
		"strength": strength,
		"ttl": ttl,
		"age": 0.0,
		"damage": damage,
		"charge_energy": charge,
		"link_group": group,
		"collapse_scale": collapse_scale,
		"tidal": tidal,
	})
	_reserved_secondaries += 1
	_wells_created_last_fire += 1
	_append_output({
		"kind": &"well_spawn",
		"id": wid,
		"group": group,
		"pos": pos,
		"vel": Vector2.ZERO,
		"damage": damage,
		"ttl": ttl,
		"radius": radius,
		"strength": strength,
	})


func _pull_live_wells(dt: float, ctx: Dictionary) -> void:
	var targets: Array = _ctx_array(ctx, "targets")
	var incoming: Array = _ctx_array(ctx, "projectiles" if ctx.has("projectiles") else "incoming")
	for well in _wells:
		if float(well["ttl"]) <= 0.0:
			continue
		var wpos: Vector2 = well["pos"]
		var radius: float = float(well["radius"])
		var strength: float = float(well["strength"])
		var field_event := _make_event(ctx, &"pull_field", 0, 0.0, &"gravity")
		field_event.cosmetic_only = true
		field_event.payload = {"well_id": int(well["id"]), "radius": radius}
		_submit(ctx, field_event, false)
		var scanned := 0
		for raw_target in targets:
			if scanned >= MAX_TARGETS_SCANNED or _nudges_this_tick >= MAX_NUDGES_PER_TICK:
				break
			if not (raw_target is Dictionary):
				continue
			scanned += 1
			var target: Dictionary = raw_target as Dictionary
			var tpos: Vector2 = _vec_from(target.get("pos", Vector2.ZERO))
			var delta := wpos - tpos
			var dist := delta.length()
			if dist <= MIN_DISTANCE or dist > radius:
				continue
			var falloff := _q(clampf(1.0 - dist / radius, 0.0, 1.0))
			var vel := (delta / dist) * strength * falloff * dt
			_append_output({
				"kind": &"target_nudge",
				"id": int(target.get("id", 0)),
				"well_id": int(well["id"]),
				"pos": tpos,
				"vel": vel,
				"damage": 0.0,
				"ttl": 0.0,
				"falloff": falloff,
			})
			_nudges_this_tick += 1
		var peri := has_evolution(EVO_PERIHELION)
		var params := _evo_params(EVO_PERIHELION) if peri else {}
		var orbit_cap := MAX_ORBIT_CAPTURES
		var orbit_seconds := ORBIT_DEFAULT_SECONDS
		var orbit_scale := ORBIT_DEFAULT_DAMAGE_SCALE
		if peri:
			orbit_cap = clampi(int(params.get("orbit_cap", ORBIT_DEFAULT_CAP)), 0, MAX_ORBIT_CAPTURES)
			orbit_seconds = _q(clampf(float(params.get("orbit_seconds", ORBIT_DEFAULT_SECONDS)), 0.05, 5.0))
			orbit_scale = _q(clampf(float(params.get("release_damage_scale", ORBIT_DEFAULT_DAMAGE_SCALE)), 0.0, 3.0))
		var proj_scanned := 0
		for raw_proj in incoming:
			if proj_scanned >= MAX_INCOMING_SCANNED:
				break
			if not (raw_proj is Dictionary):
				continue
			proj_scanned += 1
			var proj: Dictionary = raw_proj as Dictionary
			var interaction := int(proj.get("interaction", ProjectileClass.Kind.UNREFLECTABLE))
			if not _is_compatible(interaction):
				continue
			var ppos: Vector2 = _vec_from(proj.get("pos", Vector2.ZERO))
			var pdelta := wpos - ppos
			var pdist := pdelta.length()
			if pdist <= MIN_DISTANCE or pdist > radius:
				continue
			var pid := int(proj.get("id", 0))
			if peri and _orbits.size() < orbit_cap and not _is_orbiting(pid):
				var capture_event := _make_event(ctx, &"orbit_capture", pid, 0.0, &"gravity")
				capture_event.secondary_count = 1
				capture_event.payload = {"well_id": int(well["id"]), "orbit_seconds": orbit_seconds}
				if _submit(ctx, capture_event, true):
					_reserved_secondaries += 1
					var angle := _q(pdelta.angle())
					var orbit_radius := _q(maxf(ORBIT_MIN_RADIUS, minf(pdist, radius)))
					var release_damage := _q(float(well["damage"]) * orbit_scale)
					_orbits.append({
						"projectile_id": pid,
						"well_id": int(well["id"]),
						"angle": angle,
						"radius": orbit_radius,
						"elapsed": 0.0,
						"duration": orbit_seconds,
						"damage": release_damage,
					})
					_append_output({
						"kind": &"orbit_capture",
						"id": pid,
						"well_id": int(well["id"]),
						"pos": ppos,
						"vel": Vector2.ZERO,
						"damage": release_damage,
						"ttl": orbit_seconds,
						"radius": orbit_radius,
					})
				continue
			if _nudges_this_tick >= MAX_NUDGES_PER_TICK:
				continue
			var pfalloff := _q(clampf(1.0 - pdist / radius, 0.0, 1.0))
			var pvel := (pdelta / pdist) * strength * pfalloff * dt
			_append_output({
				"kind": &"projectile_nudge",
				"id": pid,
				"well_id": int(well["id"]),
				"pos": ppos,
				"vel": pvel,
				"damage": 0.0,
				"ttl": 0.0,
				"falloff": pfalloff,
			})
			_nudges_this_tick += 1


func _advance_orbits(dt: float, ctx: Dictionary) -> void:
	if _orbits.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for orbit in _orbits:
		var elapsed := _q(float(orbit["elapsed"]) + dt)
		orbit["elapsed"] = elapsed
		var well := _find_well(int(orbit["well_id"]))
		var duration := maxf(0.001, float(orbit["duration"]))
		if well.is_empty() or float(well["ttl"]) <= 0.0 or elapsed >= duration:
			var wpos := Vector2.ZERO
			if not well.is_empty():
				wpos = well["pos"]
			var radius := float(orbit["radius"])
			var angle := float(orbit["angle"])
			var radial := Vector2.from_angle(angle)
			var out_pos := wpos + radial * radius
			var pid := int(orbit["projectile_id"])
			var dmg := float(orbit["damage"])
			_append_output({
				"kind": &"orbit_release",
				"id": pid,
				"well_id": int(orbit["well_id"]),
				"pos": out_pos,
				"vel": radial * ORBIT_RELEASE_SPEED,
				"damage": dmg,
				"ttl": 0.0,
			})
			var event := _make_event(ctx, &"orbit_release", pid, dmg, &"gravity")
			event.payload = {"proj_id": pid, "well_id": int(orbit["well_id"])}
			_submit(ctx, event, false)
			_release_secondaries(ctx, 1)
			continue
		var wpos2: Vector2 = well["pos"]
		var angle2 := _q(float(orbit["angle"]) + TAU * dt / duration)
		orbit["angle"] = angle2
		var radius2 := float(orbit["radius"])
		var radial2 := Vector2.from_angle(angle2)
		var pos2 := wpos2 + radial2 * radius2
		var tangential := radial2.orthogonal() * (radius2 * TAU / duration)
		remaining.append(orbit)
		_append_output({
			"kind": &"orbit_hold",
			"id": int(orbit["projectile_id"]),
			"well_id": int(orbit["well_id"]),
			"pos": pos2,
			"vel": tangential,
			"damage": 0.0,
			"ttl": _q(duration - elapsed),
		})
	_orbits = remaining


func _collapse_expired(ctx: Dictionary) -> void:
	if _wells.is_empty():
		return
	var expired_groups: Dictionary = {}
	var individual: Array[Dictionary] = []
	var remove_ids: Dictionary = {}
	for well in _wells:
		if float(well["ttl"]) <= 0.0:
			var group := int(well["link_group"])
			if group != 0:
				expired_groups[group] = true
			else:
				individual.append(well)
	for group_id in expired_groups.keys():
		var gid := int(group_id)
		var group_wells: Array[Dictionary] = []
		for well in _wells:
			if int(well["link_group"]) == gid:
				group_wells.append(well)
		if not group_wells.is_empty():
			_collapse_group(ctx, group_wells)
			for well in group_wells:
				remove_ids[int(well["id"])] = true
	for well in individual:
		remove_ids[int(well["id"])] = true
		_collapse_group(ctx, [well])
	var kept: Array[Dictionary] = []
	for well in _wells:
		if remove_ids.has(int(well["id"])):
			_release_secondaries(ctx, 1)
		else:
			kept.append(well)
	_wells = kept


func _collapse_group(ctx: Dictionary, group_wells: Array[Dictionary]) -> void:
	var center := Vector2.ZERO
	var max_radius := 0.0
	var base_damage := 0.0
	var collapse_scale := 1.0
	var tidal := false
	var well_id := 0
	for well in group_wells:
		center += well["pos"] as Vector2
		max_radius = maxf(max_radius, float(well["radius"]))
		base_damage = maxf(base_damage, float(well["damage"]))
		collapse_scale = maxf(collapse_scale, float(well["collapse_scale"]))
		tidal = tidal or bool(well["tidal"])
		well_id = int(well["id"])
	center = center / float(maxi(1, group_wells.size()))
	var collapse_radius := max_radius
	if group_wells.size() > 1:
		var min_x := INF
		var max_x := -INF
		var min_y := INF
		var max_y := -INF
		for well in group_wells:
			var wp: Vector2 = well["pos"]
			min_x = minf(min_x, wp.x)
			max_x = maxf(max_x, wp.x)
			min_y = minf(min_y, wp.y)
			max_y = maxf(max_y, wp.y)
		collapse_radius = max_radius + Vector2(max_x - min_x, max_y - min_y).length() * 0.5
	var affected := _targets_in_radius(ctx, center, collapse_radius)
	var count := affected.size()
	var density_mult := _q(1.0 + DENSITY_DAMAGE_BONUS * float(maxi(0, count - 1)))
	var total_damage := 0.0
	for target in affected:
		var per_target := _q(base_damage * collapse_scale * density_mult)
		total_damage = _q(total_damage + per_target)
		var tid := int((target as Dictionary).get("id", 0))
		var event := _make_event(ctx, &"well_collapse", tid, per_target, &"gravity")
		event.payload = {
			"well_id": well_id,
			"target_count": count,
			"group_targets": group_wells.size(),
			"density_mult": density_mult,
		}
		_submit(ctx, event, false)
	var collapse_out := {
		"kind": &"well_collapse",
		"id": well_id,
		"pos": center,
		"vel": Vector2.ZERO,
		"damage": total_damage,
		"ttl": 0.0,
		"radius": collapse_radius,
		"target_count": count,
	}
	if tidal and group_wells.size() > 1:
		collapse_out["paired"] = true
	_append_output(collapse_out)
	if tidal:
		_append_output({
			"kind": &"shockwave",
			"id": well_id,
			"pos": center,
			"vel": Vector2.ZERO,
			"damage": total_damage,
			"ttl": TIDAL_SHOCKWAVE_TTL,
			"radius": collapse_radius,
			"target_count": count,
		})
	var vfx := _make_event(ctx, &"collapse_vfx", 0, 0.0, &"gravity")
	vfx.cosmetic_only = true
	vfx.payload = {"well_id": well_id, "radius": collapse_radius, "target_count": count}
	_submit(ctx, vfx, false)


func _targets_in_radius(ctx: Dictionary, center: Vector2, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var targets: Array = _ctx_array(ctx, "targets")
	var seen: Dictionary = {}
	var scanned := 0
	for raw in targets:
		if scanned >= MAX_TARGETS_SCANNED or out.size() >= MAX_AFFECTED_TARGETS:
			break
		if not (raw is Dictionary):
			continue
		scanned += 1
		var target: Dictionary = raw as Dictionary
		var tid := int(target.get("id", 0))
		if seen.has(tid):
			continue
		var tpos: Vector2 = _vec_from(target.get("pos", Vector2.ZERO))
		if tpos.distance_to(center) <= radius:
			seen[tid] = true
			out.append(target)
	return out


func _find_well(well_id: int) -> Dictionary:
	for well in _wells:
		if int(well["id"]) == well_id:
			return well
	return {}


func _is_orbiting(projectile_id: int) -> bool:
	for orbit in _orbits:
		if int(orbit["projectile_id"]) == projectile_id:
			return true
	return false


func _is_compatible(interaction: int) -> bool:
	return ProjectileClass.can_cancel(interaction) or ProjectileClass.can_absorb(interaction)


func _make_event(ctx: Dictionary, effect_id: StringName, target_id: int, damage: float,
		damage_kind: StringName) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = int(ctx.get("source_id", 0))
	event.archetype_id = _archetype_id()
	event.effect_id = effect_id
	event.generation = 0
	event.target_id = target_id
	event.damage = damage
	event.damage_kind = damage_kind
	return event


func _archetype_id() -> StringName:
	if definition != null and definition.id != &"":
		return definition.id
	return ARCHETYPE_ID


func _submit(ctx: Dictionary, event: EffectEvent, needs_secondary: bool) -> bool:
	if _events_this_tick >= MAX_EVENTS_PER_TICK:
		return false
	var budget := _budget_from(ctx)
	if budget == null:
		_events_this_tick += 1
		return true
	if budget.events_this_tick >= budget.per_tick_events:
		return false
	if needs_secondary and budget.secondary_count + event.secondary_count > budget.max_secondaries:
		return false
	var result: int = budget.submit(event)
	if result == EffectBudget.ACCEPTED:
		_events_this_tick += 1
		return true
	return false


func _release_secondaries(ctx: Dictionary, count: int) -> void:
	var amount := mini(maxi(0, count), _reserved_secondaries)
	if amount <= 0:
		return
	_reserved_secondaries -= amount
	var budget := _budget_from(ctx)
	if budget == null:
		budget = _budget_ref
	if budget != null:
		budget.release_secondaries(amount)


func _append_output(entry: Dictionary) -> void:
	if _outbox.size() >= MAX_PENDING_OUTPUTS:
		return
	_outbox.append(entry)


func _budget_from(ctx: Dictionary) -> EffectBudget:
	var raw: Variant = ctx.get("budget", null)
	if raw is EffectBudget:
		return raw as EffectBudget
	return null


func _ctx_array(ctx: Dictionary, key: String) -> Array:
	var raw: Variant = ctx.get(key, [])
	if raw is Array:
		return raw as Array
	return []


func _has_def_evolution(evolution_id: StringName) -> bool:
	if definition == null:
		return false
	for entry in definition.evolutions:
		if StringName(String(entry.get("id", ""))) == evolution_id:
			return true
	return false


func _evo_params(evolution_id: StringName) -> Dictionary:
	if definition == null:
		return {}
	for entry in definition.evolutions:
		if StringName(String(entry.get("id", ""))) == evolution_id:
			var raw: Variant = entry.get("params", {})
			if raw is Dictionary:
				return raw as Dictionary
	return {}


func _reset_runtime() -> void:
	_wells.clear()
	_orbits.clear()
	_outbox.clear()
	_charge_energy = 0
	_reserved_secondaries = 0
	_nudges_this_tick = 0
	_events_this_tick = 0
	_wells_created_last_fire = 0
	_next_well_id = 1
	_next_group_id = 1
	_budget_ref = null


static func _q(value: float) -> float:
	return roundf(value * SNAPSHOT_SCALE) / SNAPSHOT_SCALE


static func _vec_from(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Array:
		var arr: Array = value as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	if value is Dictionary:
		var d: Dictionary = value as Dictionary
		return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	return Vector2.ZERO


static func _vec_to_data(value: Vector2) -> Array:
	return [value.x, value.y]


static func _json_safe(value: Variant) -> Variant:
	if value is Vector2:
		return _vec_to_data(value as Vector2)
	if value is StringName:
		return String(value)
	if value is int or value is float or value is bool or value is String:
		return value
	if value is Array:
		var out_arr: Array = []
		for item in value as Array:
			out_arr.append(_json_safe(item))
		return out_arr
	if value is Dictionary:
		var out_dict: Dictionary = {}
		for key in (value as Dictionary).keys():
			out_dict[String(key)] = _json_safe((value as Dictionary)[key])
		return out_dict
	return String(value)


static func _output_from_data(raw: Dictionary) -> Dictionary:
	var entry: Dictionary = {}
	for key in raw.keys():
		var k := String(key)
		var val: Variant = raw[key]
		if k == "kind":
			entry[k] = StringName(String(val))
		elif k == "pos" or k == "vel":
			entry[k] = _vec_from(val)
		elif k == "id" or k == "well_id" or k == "group" or k == "target_count":
			entry[k] = int(val)
		elif k == "paired" or k == "tidal":
			entry[k] = bool(val)
		elif k == "damage" or k == "ttl" or k == "radius" or k == "falloff" or k == "strength":
			entry[k] = float(val)
		else:
			entry[k] = val
	return entry
