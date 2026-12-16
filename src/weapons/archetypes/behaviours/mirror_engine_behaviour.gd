class_name MirrorEngineBehaviour
extends ArchetypeBehaviour
## Behaviour context (never GameWorld): position:Vector2, aim:Vector2 (normalised),
## time:float seconds, tick:int, rng:RandomNumberGenerator (caller-owned), budget:
## EffectBudget, source_id:int, targets:Array[{id:int,pos:Vector2,hp:float}], and
## incoming:Array[{id:int,pos:Vector2,vel:Vector2,interaction:ProjectileClass.Kind}].
## Time, rng and targets are accepted but unused by this deterministic mechanic.
## Captures occur in on_tick; on_fire releases accepted work and outputs() drains
## spawn dictionaries {kind,pos,vel,damage,ttl,source_id,archetype_id,piercing}.
## Capture families are projectile interaction classes. Store/seen/output caps are
## 8/64/64, incoming scratches cap at 64/tick, stored energy caps at 64, echoes cap
## at 3, and charge stages cap at 3.

const ARCHETYPE_ID: StringName = &"mirror_engine"
const PARALLAX_CHOIR: StringName = &"parallax_choir"
const SILVER_EVENTIDE: StringName = &"silver_eventide"
const BASE_CAPTURE_CAP := 6
const MAX_CAPTURE_CAP := 8
const MAX_TRACKED_IDS := 64
const MAX_INCOMING_PER_TICK := 64
const MAX_PENDING_OUTPUTS := 64
const MAX_STORED_ENERGY := 64.0
const BASE_CAPTURE_ENERGY := 1.0
const REFLECT_ENERGY_MULT := 1.5
const DAMAGE_PER_ENERGY := 6.0
const COUNTER_SPEED := 420.0
const COUNTER_TTL_S := 2.0
const MAX_CHARGE_STAGE := 3
const CHARGE_ENERGY_MULT := [1.0, 1.5, 2.0, 3.0]
const MAX_ECHO_CAP := 3
const DEFAULT_ECHO_DAMAGE_SCALE := 0.35
const ECHO_OFFSET_PX := 24.0
const DEFAULT_LANCE_WIDTH := 28.0
const MAX_LANCE_WIDTH := 64.0
const DEFAULT_LANCE_DAMAGE_SCALE := 1.4
const MAX_LANCE_DAMAGE_SCALE := 4.0
const LANCE_PIERCE_COUNT := 64

var definition: ArchetypeDef
var evolution_id: StringName = &""
var _store: Array[Dictionary] = []
var _seen_ids: Array[int] = []
var _outputs: Array[Dictionary] = []
var _charge_stage := 0


func _init(p_definition: ArchetypeDef = null, p_evolution_id: StringName = &"") -> void:
	configure(p_definition, p_evolution_id)


func configure(p_definition: ArchetypeDef = null, p_evolution_id: StringName = &"") -> void:
	definition = p_definition
	if definition == null:
		definition = ArchetypeLibrary.load_dir().get_def(ARCHETYPE_ID)
	evolution_id = _valid_evolution(p_evolution_id)
	_reset()


func set_evolution(p_evolution_id: StringName) -> void:
	var next := _valid_evolution(p_evolution_id)
	if next == evolution_id:
		return
	evolution_id = next
	_reset()


func on_tick(_dt: float, ctx: Dictionary) -> void:
	var budget := _context_budget(ctx)
	var rows: Array[Dictionary] = []
	var incoming: Variant = ctx.get("incoming", [])
	if incoming is Array:
		for value: Variant in incoming:
			if rows.size() >= MAX_INCOMING_PER_TICK:
				break
			if value is Dictionary:
				rows.append(value)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("id", 0)) < int(b.get("id", 0)))
	for projectile in rows:
		if _store.size() >= _capture_cap():
			break
		var interaction := int(projectile.get("interaction", -1))
		if not ProjectileClass.can_absorb(interaction):
			continue
		var projectile_id := int(projectile.get("id", 0))
		if _seen_ids.has(projectile_id):
			continue
		if _seen_ids.size() >= MAX_TRACKED_IDS:
			continue
		var energy := minf(_capture_energy(), MAX_STORED_ENERGY - stored_energy())
		if energy <= 0.0:
			continue
		_store.append({
			"id": projectile_id,
			"family": ProjectileClass.label(interaction),
			"energy": energy,
		})
		_seen_ids.append(projectile_id)
		_submit_capture_visual(ctx, budget, projectile)


func on_fire(ctx: Dictionary) -> void:
	if _store.is_empty():
		return
	var budget := _context_budget(ctx)
	if budget == null:
		return
	var shots := _build_volley(ctx)
	if shots.is_empty() or _outputs.size() + shots.size() > MAX_PENDING_OUTPUTS:
		return
	if not _has_budget_room(budget, shots.size()):
		return
	var event := EffectEvent.new()
	event.source_id = int(ctx.get("source_id", 0))
	event.archetype_id = ARCHETYPE_ID
	event.effect_id = &"mirror_counter_volley"
	event.damage = _volley_damage(shots)
	event.damage_kind = &"mirror"
	event.secondary_count = shots.size()
	event.payload = {
		"evolution": String(evolution_id),
		"captured": _store.size(),
		"projectiles": shots.size(),
	}
	if budget.submit(event) != EffectBudget.ACCEPTED:
		return
	for shot in shots:
		_outputs.append(shot)
	_store.clear()
	_seen_ids.clear()


func on_reflect(_event: EffectEvent) -> void:
	if definition == null or definition.reflect_affinity == ArchetypeDef.Affinity.NONE:
		return
	var energy := stored_energy()
	if energy <= 0.0:
		return
	var scale := minf(REFLECT_ENERGY_MULT, MAX_STORED_ENERGY / energy)
	for captured in _store:
		captured["energy"] = float(captured["energy"]) * scale


func on_charge_stage(stage: int, _ctx: Dictionary) -> void:
	if definition == null or definition.charge_affinity == ArchetypeDef.Affinity.NONE:
		_charge_stage = 0
		return
	_charge_stage = clampi(stage, 0, MAX_CHARGE_STAGE)


func on_park(reason: StringName) -> void:
	_outputs.clear()
	_charge_stage = 0
	if reason != &"swap":
		_seen_ids.clear()


func on_resume(_budget: EffectBudget) -> void:
	on_park(&"restore")


func on_swap(_in_or_out: bool) -> void:
	_reset()


func outputs() -> Array[Dictionary]:
	var out := _outputs.duplicate(true)
	_outputs.clear()
	return out


func stored_energy() -> float:
	var total := 0.0
	for captured in _store:
		total += float(captured["energy"])
	return total


func counters() -> Dictionary:
	return {
		"stored": _store.size(),
		"capture_cap": _capture_cap(),
		"seen_ids": _seen_ids.size(),
		"seen_cap": MAX_TRACKED_IDS,
		"pending_outputs": _outputs.size(),
		"output_cap": MAX_PENDING_OUTPUTS,
		"stored_energy": stored_energy(),
		"energy_cap": MAX_STORED_ENERGY,
		"charge_stage": _charge_stage,
		"max_charge_stage": MAX_CHARGE_STAGE,
	}


func snapshot() -> Dictionary:
	var packed_outputs: Array[Dictionary] = []
	for output in _outputs:
		packed_outputs.append(_pack_output(output))
	return {
		"v": SNAPSHOT_VERSION,
		"evolution": String(evolution_id),
		"store": _store.duplicate(true),
		"seen_ids": _seen_ids.duplicate(),
		"charge_stage": _charge_stage,
		"outputs": packed_outputs,
	}


func restore(data: Dictionary) -> void:
	if int(data.get("v", 0)) != SNAPSHOT_VERSION:
		return
	evolution_id = _valid_evolution(StringName(String(data.get("evolution", ""))))
	_reset()
	_charge_stage = clampi(int(data.get("charge_stage", 0)), 0, MAX_CHARGE_STAGE)
	var stored: Variant = data.get("store", [])
	if stored is Array:
		for value: Variant in stored:
			if not value is Dictionary or _store.size() >= _capture_cap():
				continue
			var energy := minf(float(value.get("energy", 0.0)), MAX_STORED_ENERGY - stored_energy())
			if energy > 0.0:
				_store.append({"id": int(value.get("id", 0)),
					"family": String(value.get("family", "")), "energy": energy})
	var seen: Variant = data.get("seen_ids", [])
	if seen is Array:
		for value: Variant in seen:
			if _seen_ids.size() < MAX_TRACKED_IDS:
				_seen_ids.append(int(value))
	var pending: Variant = data.get("outputs", [])
	if pending is Array:
		for value: Variant in pending:
			if value is Dictionary and _outputs.size() < MAX_PENDING_OUTPUTS:
				_outputs.append(_unpack_output(value))


func _reset() -> void:
	_store.clear()
	_seen_ids.clear()
	_outputs.clear()
	_charge_stage = 0


func _valid_evolution(id: StringName) -> StringName:
	if definition != null:
		for evolution in definition.evolutions:
			if StringName(String(evolution.get("id", ""))) == id:
				return id
	return &""


func _params() -> Dictionary:
	if definition != null:
		for evolution in definition.evolutions:
			if StringName(String(evolution.get("id", ""))) == evolution_id:
				var params: Variant = evolution.get("params", {})
				if params is Dictionary:
					return params
	return {}


func _capture_cap() -> int:
	return clampi(int(_params().get("capture_cap", BASE_CAPTURE_CAP)), 1, MAX_CAPTURE_CAP)


func _capture_energy() -> float:
	if definition == null or definition.charge_affinity == ArchetypeDef.Affinity.NONE:
		return BASE_CAPTURE_ENERGY
	return BASE_CAPTURE_ENERGY * float(CHARGE_ENERGY_MULT[_charge_stage])


func _context_budget(ctx: Dictionary) -> EffectBudget:
	var budget := ctx.get("budget") as EffectBudget
	if budget != null:
		var tick := int(ctx.get("rack_tick", ctx.get("tick", budget.current_tick)))
		if tick != budget.current_tick:
			budget.begin_tick(tick)
	return budget


func _has_budget_room(budget: EffectBudget, secondaries: int) -> bool:
	return budget.events_this_tick < budget.per_tick_events \
		and budget.secondary_count + secondaries <= budget.max_secondaries


func _submit_capture_visual(ctx: Dictionary, budget: EffectBudget, projectile: Dictionary) -> void:
	if budget == null or budget.events_this_tick + 1 >= budget.per_tick_events:
		return
	var event := EffectEvent.new()
	event.source_id = int(ctx.get("source_id", 0))
	event.archetype_id = ARCHETYPE_ID
	event.effect_id = &"mirror_capture"
	event.cosmetic_only = true
	event.payload = {"projectile_id": int(projectile.get("id", 0)),
		"family": ProjectileClass.label(int(projectile.get("interaction", -1)))}
	budget.submit(event)


func _build_volley(ctx: Dictionary) -> Array[Dictionary]:
	var position: Vector2 = ctx.get("position", Vector2.ZERO)
	var aim: Vector2 = ctx.get("aim", Vector2.RIGHT)
	aim = aim.normalized() if aim.length_squared() > 0.0 else Vector2.RIGHT
	var source_id := int(ctx.get("source_id", 0))
	var shots: Array[Dictionary] = []
	if evolution_id == SILVER_EVENTIDE and _store.size() == _capture_cap():
		var damage := stored_energy() * DAMAGE_PER_ENERGY * clampf(
			float(_params().get("damage_scale", DEFAULT_LANCE_DAMAGE_SCALE)), 0.0, MAX_LANCE_DAMAGE_SCALE)
		shots.append(_shot(&"mirror_lance", position, aim, damage, source_id, true))
		shots[0]["width"] = clampf(float(_params().get("lance_width", DEFAULT_LANCE_WIDTH)),
			0.0, MAX_LANCE_WIDTH)
		shots[0]["pierce"] = LANCE_PIERCE_COUNT
		return shots
	for captured in _store:
		shots.append(_shot(&"mirror_counter", position, aim,
			float(captured["energy"]) * DAMAGE_PER_ENERGY, source_id, false))
	if evolution_id == PARALLAX_CHOIR:
		_add_echoes(shots, position, aim, source_id)
	return shots


func _add_echoes(shots: Array[Dictionary], position: Vector2, aim: Vector2, source_id: int) -> void:
	var families: Array[String] = []
	for captured in _store:
		var family := String(captured["family"])
		if not families.has(family):
			families.append(family)
	families.sort()
	var echo_cap := clampi(int(_params().get("echo_cap", MAX_ECHO_CAP)), 0, MAX_ECHO_CAP)
	var scale := clampf(float(_params().get("echo_damage_scale", DEFAULT_ECHO_DAMAGE_SCALE)),
		0.0, MAX_LANCE_DAMAGE_SCALE)
	for index in mini(echo_cap, families.size()):
		var family := families[index]
		var energy := 0.0
		for captured in _store:
			if String(captured["family"]) == family:
				energy += float(captured["energy"])
		var side := -1.0 if index % 2 == 0 else 1.0
		var offset := Vector2(-aim.y, aim.x) * ECHO_OFFSET_PX * side * float(index + 1)
		var echo := _shot(&"mirror_echo", position + offset, aim,
			energy * DAMAGE_PER_ENERGY * scale, source_id, false)
		echo["family"] = family
		shots.append(echo)


func _shot(kind: StringName, position: Vector2, aim: Vector2, damage: float,
		source_id: int, piercing: bool) -> Dictionary:
	return {"kind": kind, "pos": position, "vel": aim * COUNTER_SPEED, "damage": damage,
		"ttl": COUNTER_TTL_S, "source_id": source_id, "archetype_id": ARCHETYPE_ID,
		"piercing": piercing}


func _volley_damage(shots: Array[Dictionary]) -> float:
	var total := 0.0
	for shot in shots:
		total += float(shot["damage"])
	return total


func _pack_output(output: Dictionary) -> Dictionary:
	var packed := output.duplicate(true)
	var position: Vector2 = output["pos"]
	var velocity: Vector2 = output["vel"]
	packed["pos"] = [position.x, position.y]
	packed["vel"] = [velocity.x, velocity.y]
	packed["kind"] = String(output["kind"])
	packed["archetype_id"] = String(output["archetype_id"])
	return packed


func _unpack_output(packed: Dictionary) -> Dictionary:
	var output := packed.duplicate(true)
	var position: Array = packed.get("pos", [0.0, 0.0])
	var velocity: Array = packed.get("vel", [0.0, 0.0])
	output["pos"] = Vector2(float(position[0]), float(position[1]))
	output["vel"] = Vector2(float(velocity[0]), float(velocity[1]))
	output["kind"] = StringName(String(packed.get("kind", "")))
	output["archetype_id"] = StringName(String(packed.get("archetype_id", "")))
	output["source_id"] = int(packed.get("source_id", 0))
	return output
