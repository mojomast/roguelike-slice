class_name PendingBehaviour
extends ArchetypeBehaviour
## Common C2 plumbing for standalone cards. The caller begins and drains the
## budget. Outputs mirror immediately accepted events; deferred events belong
## to the budget alone. Spatial state is stored as JSON number pairs.

const MAX_OUTPUTS := 32
const MAX_INPUTS := 64
const MAX_RECORDS := 12

var _def: ArchetypeDef
var _enabled: Array[StringName] = []
var _outputs: Array[Dictionary] = []
var _records: Array[Dictionary] = []
var _meter := 0
var _next_tick := 0
var _limit := MAX_RECORDS


func _setup(id: StringName, supplied: ArchetypeDef, capacity: int) -> void:
	_def = supplied if supplied != null else ArchetypeLibrary.load_dir().get_def(id)
	if _def == null:
		_def = load("res://data/archetypes_pending/%s.tres" % id)
	assert(_def.id == id)
	_limit = mini(capacity, MAX_RECORDS)


func definition() -> ArchetypeDef:
	return _def


func archetype_id() -> StringName:
	return _def.id


func set_evolution(id: StringName, enabled: bool = true) -> bool:
	for row in _def.evolutions:
		if row.id == id:
			if not enabled:
				_enabled.erase(id)
			elif not _enabled.has(id):
				_enabled.append(id)
			return true
	return false


func has_evolution(id: StringName) -> bool:
	return id in _enabled


func _bonus(key: String, fallback: float = 0.0) -> float:
	for row in _def.evolutions:
		if has_evolution(row.id) and row.params.has(key):
			return float(row.params[key])
	return fallback


func _remember(row: Dictionary) -> void:
	if _records.size() >= _limit:
		_records.pop_front()
	_records.append(row)


func _expire(tick: int) -> void:
	for i in range(_records.size() - 1, -1, -1):
		if int(_records[i].until) <= tick:
			_records.remove_at(i)


static func _pair(pos: Vector2) -> Array:
	return [pos.x, pos.y]


static func _vec(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


## Targets are supplied in stable encounter order, each with id, pos and optional hp.
static func _near(ctx: Dictionary, pos: Vector2, radius: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var targets: Array = ctx.get("targets", [])
	for i in mini(targets.size(), MAX_INPUTS):
		var target: Dictionary = targets[i]
		if float(target.get("hp", 1)) > 0 and pos.distance_to(target.pos) <= radius:
			found.append(target)
	return found


## Capture only causal identity, never the caller's payload or context.
static func _cause(event: EffectEvent) -> Dictionary:
	var chain: Array[Dictionary] = []
	for i in mini(event.ancestry.size(), EffectBudget.MAX_TRIGGER_DEPTH):
		var row := event.ancestry[i]
		chain.append({"archetype_id": String(row.archetype_id), "effect_id": String(row.effect_id)})
	chain.append({"archetype_id": String(event.archetype_id), "effect_id": String(event.effect_id)})
	return {"source_id": event.source_id, "generation": event.generation + 1, "chain": chain}


func _submit(ctx: Dictionary, kind: StringName, target: int, damage: float,
		payload: Dictionary, origin: Dictionary = {}) -> bool:
	var budget := ctx.get("budget") as EffectBudget
	if budget == null or _outputs.size() >= MAX_OUTPUTS or budget.pending_count() >= MAX_INPUTS:
		return false
	var event := EffectEvent.new()
	event.archetype_id = _def.id
	event.effect_id = kind
	event.damage_kind = StringName(payload.get("element", _def.element))
	event.tick = int(ctx.get("rack_tick", ctx.tick))
	event.source_id = int(origin.get("source_id", ctx.get("source_id", 0)))
	event.target_id = target
	event.damage = maxf(0, damage)
	event.generation = int(origin.get("generation", 1))
	event.ancestry.assign(origin.get("chain", [{"archetype_id": _def.id, "effect_id": &"cast"}]))
	event.payload = payload
	if budget.submit(event) != EffectBudget.ACCEPTED:
		return false
	_outputs.append(event.to_dict())
	return true


func outputs() -> Array[Dictionary]:
	return _outputs.duplicate(true)


func clear_outputs() -> void:
	_outputs.clear()


func on_park(reason: StringName) -> void:
	_outputs.clear()
	if reason != &"swap":
		_records.clear()
		_next_tick = 0


func on_resume(_budget: EffectBudget) -> void:
	_outputs.clear()


func on_swap(incoming: bool) -> void:
	if not incoming:
		_records.clear()
		_outputs.clear()
		_meter = 0
		_next_tick = 0


func snapshot() -> Dictionary:
	return {"v": SNAPSHOT_VERSION, "id": String(_def.id), "enabled": _enabled.duplicate(),
		"records": _records.duplicate(true), "meter": _meter, "next_tick": _next_tick,
		"outputs": outputs()}


func restore(data: Dictionary) -> void:
	if int(data.get("v", -1)) != SNAPSHOT_VERSION or data.get("id", "") != String(_def.id):
		return
	on_swap(false)
	_enabled.clear()
	for id in data.get("enabled", []):
		set_evolution(StringName(id))
	_meter = int(data.get("meter", 0))
	_next_tick = int(data.get("next_tick", 0))
	for row in data.get("records", []).slice(0, _limit):
		_records.append(row.duplicate(true))
	for row in data.get("outputs", []).slice(0, MAX_OUTPUTS):
		_outputs.append(row.duplicate(true))
