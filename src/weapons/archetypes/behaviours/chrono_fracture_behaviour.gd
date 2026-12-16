class_name ChronoFractureBehaviour
extends ArchetypeBehaviour
## Chrono Fracture (A10): records a bounded ring buffer of recent fire events
## and replays them after a fixed tick delay as attributed echoes.
##
## Behaviour context contract (never a GameWorld):
##   "position"  Vector2  - muzzle position of the firing event
##   "aim"       Vector2  - firing direction (normalised on read)
##   "time"      float    - presentation seconds, read-only
##   "tick"      int      - fixed simulation tick
##   "rng"       RandomNumberGenerator supplied by the caller; never created here
##   "budget"    EffectBudget for accepted secondary effect events
##   "source_id" int      - original source attribution preserved on echoes
##   "targets"   Array    - [{id:int, pos:Vector2, hp:float}]
##   "incoming"  Array    - [{id:int, pos:Vector2, vel:Vector2, interaction:int}]
##   "damage"    float    - optional fire damage (defaults to DEFAULT_FIRE_DAMAGE)
##   "charge_stage" int   - optional per-fire charge tier
##   "echo"      bool     - true marks an echo and is never recorded
##
## The behaviour never mutates the world. It submits attributed EffectEvents
## through ctx["budget"] and buffers spawn requests in outputs(), each bounded
## by the constants below. Echo events are generation-1 children of a record
## root and carry payload.echo = true; submitting an echo recursively is refused
## by EffectBudget's self-cycle check. State is deterministic and JSON-safe
## through snapshot()/restore().

const ARCHETYPE_ID: StringName = &"chrono_fracture"
const RECORD_EFFECT_ID: StringName = &"chrono_record"
const ECHO_EFFECT_ID: StringName = &"chrono_echo_spawn"
const ECHO_KIND: StringName = &"echo_shot"
const ECHO_DAMAGE_KIND: StringName = &"chrono_echo"

const DEFAULT_HISTORY_EVENTS := 8
const MAX_HISTORY_EVENTS := 24
const CHARGE_WINDOW_BONUS := 2
const MAX_CHARGE_STAGE := 8

const DEFAULT_REPLAY_DELAY_TICKS := 24
const MAX_REPLAY_DELAY_TICKS := 120

const DEFAULT_ECHO_DAMAGE_SCALE := 0.5
const DEFAULT_FIRE_DAMAGE := 10.0
const ECHO_SPEED := 640.0
const ECHO_TTL := 1.5
const MAX_OUTPUTS := 32

const PALIMPSEST_ID: StringName = &"palimpsest_protocol"
const LAST_TUESDAY_ID: StringName = &"last_tuesday_paradox"
const PALIMPSEST_HISTORY_EVENTS := 16
const PALIMPSEST_OVERWRITE_SCALE := 0.6
const PALIMPSEST_REPLAY_DELAY_TICKS := 45
const LAST_TUESDAY_HISTORY_EVENTS := 12
const LAST_TUESDAY_ECHO_SCALE := 0.45
const LAST_TUESDAY_ADVANCE_CAP := 1

var _def: ArchetypeDef
var _archetype_id: StringName = ARCHETYPE_ID
var _evolutions: Array[StringName] = []
var _history: Array[Dictionary] = []
var _outputs: Array[Dictionary] = []
var _stamp: Dictionary = {}
var _has_stamp := false
var _charge_stage := 0
var _sequence := 0
var _advances_this_replay := 0
var _last_tick := 0

var _fire_seen := 0
var _recorded_total := 0
var _overwritten_total := 0
var _echo_inputs_rejected := 0
var _echo_emitted_total := 0
var _outputs_dropped_total := 0
var _budget_rejected_total := 0
var _stamps_set_total := 0
var _stamps_applied_total := 0
var _kills_seen_total := 0
var _echo_kills_total := 0
var _advances_total := 0
var _max_history_seen := 0
var _max_outputs_seen := 0


func _init(p_def: ArchetypeDef = null) -> void:
	_def = p_def
	if _def == null:
		_def = ArchetypeLibrary.load_dir().get_def(ARCHETYPE_ID)
	if _def != null and _def.id != &"":
		_archetype_id = _def.id


func archetype_id() -> StringName:
	return _archetype_id


func definition() -> ArchetypeDef:
	return _def


func active_evolutions() -> Array[StringName]:
	return _evolutions.duplicate()


func set_evolution(evolution_id: StringName, enabled: bool = true) -> bool:
	if not _is_known_evolution(evolution_id):
		return false
	if enabled:
		if not _evolutions.has(evolution_id):
			_evolutions.append(evolution_id)
	else:
		_evolutions.erase(evolution_id)
	_trim_history()
	return true


func select_evolutions(ids: Array[StringName]) -> void:
	_evolutions.clear()
	for evolution_id in ids:
		if _is_known_evolution(evolution_id) and not _evolutions.has(evolution_id):
			_evolutions.append(evolution_id)
	_trim_history()


func clear_evolutions() -> void:
	_evolutions.clear()
	_trim_history()


func has_evolution(evolution_id: StringName) -> bool:
	return _evolutions.has(evolution_id)


func on_fire(ctx: Dictionary) -> void:
	_fire_seen += 1
	if bool(ctx.get("echo", false)) or bool(ctx.get("is_echo", false)):
		_echo_inputs_rejected += 1
		return
	var tick: int = int(ctx.get("tick", 0))
	_last_tick = tick
	var pos: Vector2 = _read_vec2(ctx.get("position", Vector2.ZERO))
	var aim: Vector2 = _read_aim(ctx.get("aim", Vector2.RIGHT))
	var source_id: int = int(ctx.get("source_id", 0))
	var damage: float = maxf(0.0, float(ctx.get("damage", DEFAULT_FIRE_DAMAGE)))
	var charge_stage: int = maxi(0, int(ctx.get("charge_stage", _charge_stage)))
	var target_id: int = _nearest_target_id(pos, ctx.get("targets", []))
	if has_evolution(PALIMPSEST_ID) and charge_stage > 0:
		_stamp = {
			"pos": [pos.x, pos.y],
			"aim": [aim.x, aim.y],
			"tick": tick,
			"due_tick": tick + _replay_delay_ticks(),
			"played": false,
			"damage": damage * _overwrite_damage_scale(),
			"charge_stage": charge_stage,
			"source_id": source_id,
			"target_id": target_id,
			"sequence": _sequence,
		}
		_has_stamp = true
		_stamps_set_total += 1
		return
	_sequence += 1
	var entry: Dictionary = {
		"pos": [pos.x, pos.y],
		"aim": [aim.x, aim.y],
		"tick": tick,
		"due_tick": tick + _replay_delay_ticks(),
		"played": false,
		"damage": damage,
		"charge_stage": charge_stage,
		"source_id": source_id,
		"target_id": target_id,
		"sequence": _sequence,
	}
	_history.append(entry)
	_recorded_total += 1
	_trim_history()
	_max_history_seen = maxi(_max_history_seen, _history.size())


func on_tick(_dt: float, ctx: Dictionary) -> void:
	var tick: int = int(ctx.get("tick", 0))
	_last_tick = tick
	var budget: EffectBudget = ctx.get("budget", null) as EffectBudget
	var due: Array[Dictionary] = []
	for entry in _history:
		if not bool(entry.get("played", false)) and int(entry.get("due_tick", 0)) <= tick:
			due.append(entry)
	if due.is_empty():
		return
	due.sort_custom(_entry_before)
	var stamp_applied := false
	for entry in due:
		entry["played"] = true
		if _has_stamp and not stamp_applied:
			_emit_echo(_stamp, tick, budget, true)
			_has_stamp = false
			_stamp = {}
			_stamps_applied_total += 1
			stamp_applied = true
		else:
			_emit_echo(entry, tick, budget, false)
	_advances_this_replay = 0


func on_kill(event: EffectEvent) -> void:
	if event == null:
		return
	_kills_seen_total += 1
	var is_echo: bool = bool(event.payload.get("echo", false)) or event.effect_id == ECHO_EFFECT_ID
	if not is_echo:
		return
	_echo_kills_total += 1
	if not has_evolution(LAST_TUESDAY_ID):
		return
	if _advances_this_replay >= _advance_cap():
		return
	var oldest: Dictionary = {}
	for entry in _history:
		if bool(entry.get("played", false)):
			continue
		if oldest.is_empty():
			oldest = entry
			continue
		var entry_due: int = int(entry.get("due_tick", 0))
		var oldest_due: int = int(oldest.get("due_tick", 0))
		if entry_due < oldest_due or (entry_due == oldest_due \
				and int(entry.get("sequence", 0)) < int(oldest.get("sequence", 0))):
			oldest = entry
	if oldest.is_empty():
		return
	var event_tick: int = event.tick if event.tick >= 0 else _last_tick
	var next_tick: int = maxi(0, event_tick) + 1
	if next_tick < int(oldest.get("due_tick", 0)):
		oldest["due_tick"] = next_tick
	_advances_this_replay += 1
	_advances_total += 1


func on_charge_stage(stage: int, _ctx: Dictionary) -> void:
	if _def != null and _def.charge_affinity == ArchetypeDef.Affinity.NONE:
		return
	_charge_stage = clampi(stage, 0, MAX_CHARGE_STAGE)
	_trim_history()


func on_park(reason: StringName) -> void:
	_outputs.clear()
	_charge_stage = 0
	if reason != &"swap":
		# Recorded lanes cannot be fired in another coordinate system.
		_history.clear()
		_stamp.clear()
		_has_stamp = false
		_advances_this_replay = 0


func on_resume(_budget: EffectBudget) -> void:
	on_park(&"swap")


func on_swap(in_or_out: bool) -> void:
	_clear_runtime()
	if in_or_out:
		_last_tick = 0


func outputs() -> Array[Dictionary]:
	return _outputs.duplicate()


func clear_outputs() -> void:
	_outputs.clear()


func history_size() -> int:
	return _history.size()


func pending_echo_count() -> int:
	var count := 0
	for entry in _history:
		if not bool(entry.get("played", false)):
			count += 1
	return count


func effective_history_cap() -> int:
	return clampi(_base_history_cap() + _charge_stage * CHARGE_WINDOW_BONUS,
		1, MAX_HISTORY_EVENTS)


func current_charge_stage() -> int:
	return _charge_stage


func has_pending_stamp() -> bool:
	return _has_stamp


func counters() -> Dictionary:
	return {
		"history_size": _history.size(),
		"pending_echoes": pending_echo_count(),
		"outputs": _outputs.size(),
		"pending_stamps": 1 if _has_stamp else 0,
		"max_history_seen": _max_history_seen,
		"max_outputs_seen": _max_outputs_seen,
		"fire_seen": _fire_seen,
		"recorded_total": _recorded_total,
		"overwritten_total": _overwritten_total,
		"echo_inputs_rejected": _echo_inputs_rejected,
		"echo_emitted_total": _echo_emitted_total,
		"outputs_dropped_total": _outputs_dropped_total,
		"budget_rejected_total": _budget_rejected_total,
		"stamps_set_total": _stamps_set_total,
		"stamps_applied_total": _stamps_applied_total,
		"kills_seen_total": _kills_seen_total,
		"echo_kills_total": _echo_kills_total,
		"advances_total": _advances_total,
		"advances_this_replay": _advances_this_replay,
		"charge_stage": _charge_stage,
		"effective_history_cap": effective_history_cap(),
	}


func snapshot() -> Dictionary:
	var history_rows: Array = []
	for entry in _history:
		history_rows.append(_entry_to_snapshot(entry))
	var output_rows: Array = []
	for output in _outputs:
		output_rows.append({
			"kind": String(output.get("kind", ECHO_KIND)),
			"pos": _vec2_to_list(output.get("pos", Vector2.ZERO)),
			"vel": _vec2_to_list(output.get("vel", Vector2.ZERO)),
			"damage": float(output.get("damage", 0.0)),
			"ttl": float(output.get("ttl", ECHO_TTL)),
			"echo": bool(output.get("echo", true)),
			"source_id": int(output.get("source_id", 0)),
			"target_id": int(output.get("target_id", 0)),
			"origin_tick": int(output.get("origin_tick", 0)),
			"charge_stage": int(output.get("charge_stage", 0)),
		})
	var evolution_rows: Array = []
	for evolution_id in _evolutions:
		evolution_rows.append(String(evolution_id))
	return {
		"v": SNAPSHOT_VERSION,
		"archetype_id": String(_archetype_id),
		"active_evolutions": evolution_rows,
		"charge_stage": _charge_stage,
		"sequence": _sequence,
		"advances_this_replay": _advances_this_replay,
		"last_tick": _last_tick,
		"history": history_rows,
		"stamp": _entry_to_snapshot(_stamp) if _has_stamp else null,
		"outputs": output_rows,
		"counters": counters(),
	}


func restore(data: Dictionary) -> void:
	_clear_runtime()
	_evolutions.clear()
	if data.is_empty():
		return
	var version: int = int(data.get("v", 0))
	if version != SNAPSHOT_VERSION:
		return
	if data.has("archetype_id"):
		_archetype_id = StringName(String(data.get("archetype_id", String(ARCHETYPE_ID))))
	var evolutions_value: Variant = data.get("active_evolutions", [])
	if typeof(evolutions_value) == TYPE_ARRAY:
		for raw in (evolutions_value as Array):
			var evolution_id := StringName(String(raw))
			if _is_known_evolution(evolution_id) and not _evolutions.has(evolution_id):
				_evolutions.append(evolution_id)
	_charge_stage = clampi(int(data.get("charge_stage", 0)), 0, MAX_CHARGE_STAGE)
	_sequence = maxi(0, int(data.get("sequence", 0)))
	_advances_this_replay = maxi(0, int(data.get("advances_this_replay", 0)))
	_last_tick = int(data.get("last_tick", 0))
	var history_value: Variant = data.get("history", [])
	if typeof(history_value) == TYPE_ARRAY:
		for raw in (history_value as Array):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			if _history.size() >= MAX_HISTORY_EVENTS:
				break
			_history.append(_entry_from_snapshot(raw as Dictionary))
	_trim_history()
	var stamp_value: Variant = data.get("stamp", null)
	if typeof(stamp_value) == TYPE_DICTIONARY:
		_stamp = _entry_from_snapshot(stamp_value as Dictionary)
		_has_stamp = true
	var outputs_value: Variant = data.get("outputs", [])
	if typeof(outputs_value) == TYPE_ARRAY:
		for raw in (outputs_value as Array):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			if _outputs.size() >= MAX_OUTPUTS:
				break
			_outputs.append(_output_from_snapshot(raw as Dictionary))
	var counters_value: Variant = data.get("counters", {})
	if typeof(counters_value) == TYPE_DICTIONARY:
		_restore_counters(counters_value as Dictionary)
	_max_history_seen = maxi(_max_history_seen, _history.size())
	_max_outputs_seen = maxi(_max_outputs_seen, _outputs.size())


func _emit_echo(entry: Dictionary, tick: int, budget: EffectBudget, stamped: bool) -> void:
	var pos: Vector2 = _read_vec2(entry.get("pos", Vector2.ZERO))
	var aim: Vector2 = _read_aim(entry.get("aim", Vector2.RIGHT))
	var source_id: int = int(entry.get("source_id", 0))
	var target_id: int = int(entry.get("target_id", 0))
	var origin_tick: int = int(entry.get("tick", 0))
	var charge_stage: int = int(entry.get("charge_stage", 0))
	var base_damage: float = maxf(0.0, float(entry.get("damage", 0.0)))
	var echo_damage: float = base_damage if stamped else base_damage * _echo_damage_scale()
	var output: Dictionary = {
		"kind": ECHO_KIND,
		"pos": pos,
		"vel": aim * ECHO_SPEED,
		"damage": echo_damage,
		"ttl": ECHO_TTL,
		"echo": true,
		"source_id": source_id,
		"target_id": target_id,
		"origin_tick": origin_tick,
		"charge_stage": charge_stage,
	}
	if _outputs.size() >= MAX_OUTPUTS:
		_outputs.pop_front()
		_outputs_dropped_total += 1
	_outputs.append(output)
	_max_outputs_seen = maxi(_max_outputs_seen, _outputs.size())
	_echo_emitted_total += 1
	var event := EffectEvent.new()
	event.source_id = source_id
	event.archetype_id = _archetype_id
	event.effect_id = ECHO_EFFECT_ID
	event.generation = 1
	event.target_id = target_id
	event.damage = echo_damage
	event.damage_kind = ECHO_DAMAGE_KIND
	event.secondary_count = 1
	event.cosmetic_only = false
	event.ancestry = [{"archetype_id": _archetype_id, "effect_id": RECORD_EFFECT_ID}]
	event.payload = {
		"echo": true,
		"pos_x": pos.x,
		"pos_y": pos.y,
		"aim_x": aim.x,
		"aim_y": aim.y,
		"origin_tick": origin_tick,
		"spawn_tick": tick,
		"ttl": ECHO_TTL,
		"charge_stage": charge_stage,
		"stamped": stamped,
	}
	if budget != null:
		var result: EffectBudget.Result = budget.submit(event)
		if result != EffectBudget.ACCEPTED:
			_budget_rejected_total += 1


func _clear_runtime() -> void:
	_history.clear()
	_outputs.clear()
	_stamp = {}
	_has_stamp = false
	_charge_stage = 0
	_sequence = 0
	_advances_this_replay = 0
	_last_tick = 0
	_fire_seen = 0
	_recorded_total = 0
	_overwritten_total = 0
	_echo_inputs_rejected = 0
	_echo_emitted_total = 0
	_outputs_dropped_total = 0
	_budget_rejected_total = 0
	_stamps_set_total = 0
	_stamps_applied_total = 0
	_kills_seen_total = 0
	_echo_kills_total = 0
	_advances_total = 0
	_max_history_seen = 0
	_max_outputs_seen = 0


func _trim_history() -> void:
	var cap: int = effective_history_cap()
	while _history.size() > cap:
		_history.pop_front()
		_overwritten_total += 1


func _is_known_evolution(evolution_id: StringName) -> bool:
	if _def != null:
		for evolution in _def.evolutions:
			if StringName(String(evolution.get("id", ""))) == evolution_id:
				return true
		return false
	return evolution_id == PALIMPSEST_ID or evolution_id == LAST_TUESDAY_ID


func _evolution_params(evolution_id: StringName) -> Dictionary:
	if _def == null:
		return {}
	for evolution in _def.evolutions:
		if StringName(String(evolution.get("id", ""))) != evolution_id:
			continue
		var params_value: Variant = evolution.get("params", {})
		if typeof(params_value) == TYPE_DICTIONARY:
			return params_value as Dictionary
	return {}


func _base_history_cap() -> int:
	var cap: int = DEFAULT_HISTORY_EVENTS
	if has_evolution(PALIMPSEST_ID):
		cap = maxi(cap, int(_evolution_params(PALIMPSEST_ID).get(
			"history_events", PALIMPSEST_HISTORY_EVENTS)))
	if has_evolution(LAST_TUESDAY_ID):
		cap = maxi(cap, int(_evolution_params(LAST_TUESDAY_ID).get(
			"history_events", LAST_TUESDAY_HISTORY_EVENTS)))
	return clampi(cap, 1, MAX_HISTORY_EVENTS)


func _replay_delay_ticks() -> int:
	var delay: int = DEFAULT_REPLAY_DELAY_TICKS
	if has_evolution(PALIMPSEST_ID):
		delay = int(_evolution_params(PALIMPSEST_ID).get(
			"replay_delay_ticks", PALIMPSEST_REPLAY_DELAY_TICKS))
	return clampi(delay, 1, MAX_REPLAY_DELAY_TICKS)


func _echo_damage_scale() -> float:
	if has_evolution(LAST_TUESDAY_ID):
		return maxf(0.0, float(_evolution_params(LAST_TUESDAY_ID).get(
			"echo_damage_scale", LAST_TUESDAY_ECHO_SCALE)))
	return DEFAULT_ECHO_DAMAGE_SCALE


func _overwrite_damage_scale() -> float:
	return maxf(0.0, float(_evolution_params(PALIMPSEST_ID).get(
		"overwrite_damage_scale", PALIMPSEST_OVERWRITE_SCALE)))


func _advance_cap() -> int:
	if has_evolution(LAST_TUESDAY_ID):
		return maxi(0, int(_evolution_params(LAST_TUESDAY_ID).get(
			"advance_cap", LAST_TUESDAY_ADVANCE_CAP)))
	return 0


func _nearest_target_id(pos: Vector2, targets_value: Variant) -> int:
	if typeof(targets_value) != TYPE_ARRAY:
		return 0
	var best_id := 0
	var best_distance := INF
	for raw in (targets_value as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var target: Dictionary = raw as Dictionary
		var target_pos: Vector2 = _read_vec2(target.get("pos", Vector2.ZERO))
		var distance: float = pos.distance_squared_to(target_pos)
		if distance < best_distance:
			best_distance = distance
			best_id = int(target.get("id", 0))
	return best_id


func _entry_to_snapshot(entry: Dictionary) -> Dictionary:
	return {
		"pos": _vec2_to_list(entry.get("pos", Vector2.ZERO)),
		"aim": _vec2_to_list(entry.get("aim", Vector2.RIGHT)),
		"tick": int(entry.get("tick", 0)),
		"due_tick": int(entry.get("due_tick", 0)),
		"played": bool(entry.get("played", false)),
		"damage": float(entry.get("damage", 0.0)),
		"charge_stage": int(entry.get("charge_stage", 0)),
		"source_id": int(entry.get("source_id", 0)),
		"target_id": int(entry.get("target_id", 0)),
		"sequence": int(entry.get("sequence", 0)),
	}


func _entry_from_snapshot(raw: Dictionary) -> Dictionary:
	return {
		"pos": _list_to_vec2(raw.get("pos", null)),
		"aim": _list_to_vec2(raw.get("aim", null)),
		"tick": int(raw.get("tick", 0)),
		"due_tick": int(raw.get("due_tick", 0)),
		"played": bool(raw.get("played", false)),
		"damage": maxf(0.0, float(raw.get("damage", 0.0))),
		"charge_stage": maxi(0, int(raw.get("charge_stage", 0))),
		"source_id": int(raw.get("source_id", 0)),
		"target_id": int(raw.get("target_id", 0)),
		"sequence": int(raw.get("sequence", 0)),
	}


func _output_from_snapshot(raw: Dictionary) -> Dictionary:
	return {
		"kind": StringName(String(raw.get("kind", String(ECHO_KIND)))),
		"pos": _list_to_vec2(raw.get("pos", null)),
		"vel": _list_to_vec2(raw.get("vel", null)),
		"damage": maxf(0.0, float(raw.get("damage", 0.0))),
		"ttl": maxf(0.0, float(raw.get("ttl", ECHO_TTL))),
		"echo": bool(raw.get("echo", true)),
		"source_id": int(raw.get("source_id", 0)),
		"target_id": int(raw.get("target_id", 0)),
		"origin_tick": int(raw.get("origin_tick", 0)),
		"charge_stage": maxi(0, int(raw.get("charge_stage", 0))),
	}


func _restore_counters(raw: Dictionary) -> void:
	_fire_seen = maxi(0, int(raw.get("fire_seen", 0)))
	_recorded_total = maxi(0, int(raw.get("recorded_total", 0)))
	_overwritten_total = maxi(0, int(raw.get("overwritten_total", 0)))
	_echo_inputs_rejected = maxi(0, int(raw.get("echo_inputs_rejected", 0)))
	_echo_emitted_total = maxi(0, int(raw.get("echo_emitted_total", 0)))
	_outputs_dropped_total = maxi(0, int(raw.get("outputs_dropped_total", 0)))
	_budget_rejected_total = maxi(0, int(raw.get("budget_rejected_total", 0)))
	_stamps_set_total = maxi(0, int(raw.get("stamps_set_total", 0)))
	_stamps_applied_total = maxi(0, int(raw.get("stamps_applied_total", 0)))
	_kills_seen_total = maxi(0, int(raw.get("kills_seen_total", 0)))
	_echo_kills_total = maxi(0, int(raw.get("echo_kills_total", 0)))
	_advances_total = maxi(0, int(raw.get("advances_total", 0)))
	_max_history_seen = maxi(0, int(raw.get("max_history_seen", 0)))
	_max_outputs_seen = maxi(0, int(raw.get("max_outputs_seen", 0)))


static func _entry_before(a: Dictionary, b: Dictionary) -> bool:
	var a_due: int = int(a.get("due_tick", 0))
	var b_due: int = int(b.get("due_tick", 0))
	if a_due == b_due:
		return int(a.get("sequence", 0)) < int(b.get("sequence", 0))
	return a_due < b_due


static func _read_vec2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if typeof(value) == TYPE_ARRAY:
		var array: Array = value as Array
		if array.size() >= 2:
			return Vector2(float(array[0]), float(array[1]))
	if typeof(value) == TYPE_DICTIONARY:
		var dict: Dictionary = value as Dictionary
		return Vector2(float(dict.get("x", 0.0)), float(dict.get("y", 0.0)))
	return Vector2.ZERO


static func _read_aim(value: Variant) -> Vector2:
	var vector: Vector2 = _read_vec2(value)
	if vector.length_squared() <= 0.000001:
		return Vector2.RIGHT
	return vector.normalized()


static func _vec2_to_list(value: Variant) -> Array:
	var vector: Vector2 = _read_vec2(value)
	return [vector.x, vector.y]


static func _list_to_vec2(value: Variant) -> Vector2:
	if typeof(value) == TYPE_ARRAY:
		var array: Array = value as Array
		if array.size() >= 2:
			return Vector2(float(array[0]), float(array[1]))
	return Vector2.ZERO
