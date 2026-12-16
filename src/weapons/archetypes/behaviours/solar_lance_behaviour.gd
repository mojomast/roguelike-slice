class_name SolarLanceBehaviour
extends ArchetypeBehaviour
## Context keys: position/aim (Vector2), time (float seconds), tick (int), rng
## (caller-seeded RandomNumberGenerator), budget (EffectBudget), source_id (int),
## targets (Array of {id:int, pos:Vector2, hp:float}), and incoming (Array of
## {id:int, pos:Vector2, vel:Vector2, interaction:ProjectileClass.Kind}). Solar
## Lance has no reflection affinity, so incoming is counted but never mutated.
## The caller owns the clock and RNG; this behaviour uses neither wall time nor
## global randomness. It submits attributed damage through budget and drains no
## budget events. outputs() drains bounded spawn requests for the WIRE layer.
## A request contains kind, pos, vel, direction, damage/damage_per_tick, ttl,
## length, width, tick_interval, stage and source_id. Full commitment means the
## ChargeStageDef overload stage. Heliocentric Oath leaves a generation-1
## sunline; Corona Requiem widens once on an attributed kill during that stage.
## Caps: 1 beam, 4 active + 4 pending sunlines, 8 pending outputs, 64 targets and
## 64 incoming inspected per tick, and 24 budget submissions per tick. counters()
## exposes only these live gauges, not unbounded cumulative totals.

const ARCHETYPE_ID: StringName = &"solar_lance"
const BEAM_EFFECT: StringName = &"beam"
const SUNLINE_EFFECT: StringName = &"sunline"
const BEAM_DAMAGE: StringName = &"solar_lance_beam"
const SUNLINE_DAMAGE: StringName = &"solar_sunline"
const HELIOCENTRIC_OATH: StringName = &"heliocentric_oath"
const CORONA_REQUIEM: StringName = &"corona_requiem"

const BASE_LENGTH := 480.0
const BASE_WIDTH := 8.0
const BASE_DAMAGE_PER_TICK := 7.0
const BASE_BEAM_SECONDS := 0.65
const OVERLOAD_BEAM_SECONDS := 0.9
const DAMAGE_TICK_SECONDS := 0.1
const BASE_COOLDOWN_SECONDS := 0.1
const OVERLOAD_COOLDOWN_SECONDS := 1.8
const AIM_SPEED_RADIANS_PER_SECOND := 1.25
const DEFAULT_SUNLINE_SECONDS := 1.5
const DEFAULT_REPEAT_DAMAGE_SCALE := 0.25
const DEFAULT_REPEAT_DEPTH := 1
const DEFAULT_CORONA_COMMIT_SECONDS := 1.2
const DEFAULT_WIDTH_PER_KILL := 4.0
const DEFAULT_WIDTH_BONUS_CAP := 24.0
const EPSILON := 0.000001
const VALUE_QUANTUM := 0.000001

const MAX_TARGETS_PER_TICK := 64
const MAX_INCOMING_PER_TICK := 64
const MAX_SUBMISSIONS_PER_TICK := 24
const MAX_PENDING_OUTPUTS := 8
const MAX_ACTIVE_SUNLINES := 4
const MAX_PENDING_SUNLINES := 4

var _definition: ArchetypeDef
var _charge_definition: ChargeStageDef
var _evolution_id: StringName = &""
var _budget: EffectBudget
var _beam: Dictionary = {}
var _sunlines: Array[Dictionary] = []
var _pending_sunlines: Array[Dictionary] = []
var _outputs: Array[Dictionary] = []
var _charge_stage := 0
var _charging := false
var _charge_aim := Vector2.RIGHT
var _cooldown_until := 0.0
var _now := 0.0
var _last_tick := -1
var _submitted_this_tick := 0
var _targets_seen := 0
var _incoming_seen := 0


func _init(p_definition: ArchetypeDef = null, p_evolution_id: StringName = &"") -> void:
	_charge_definition = ChargeStageDef.new()
	configure(p_definition)
	set_evolution(p_evolution_id)


func configure(p_definition: ArchetypeDef) -> void:
	if p_definition == null:
		_definition = ArchetypeDef.new()
		_definition.id = ARCHETYPE_ID
		_definition.charge_affinity = ArchetypeDef.Affinity.TRANSFORMS
	else:
		_definition = p_definition
	_evolution_id = &""
	_reset_runtime()


func configure_charge_stages(p_definition: ChargeStageDef) -> void:
	if p_definition != null:
		_charge_definition = p_definition


func set_evolution(p_evolution_id: StringName) -> bool:
	if p_evolution_id == &"":
		_evolution_id = &""
		return true
	for evolution in _definition.evolutions:
		if StringName(String(evolution.get("id", ""))) == p_evolution_id:
			_evolution_id = p_evolution_id
			return true
	return false


func evolution_id() -> StringName:
	return _evolution_id


func on_charge_stage(stage: int, ctx: Dictionary) -> void:
	_bind_context(ctx)
	if _definition.charge_affinity == ArchetypeDef.Affinity.NONE:
		return
	var next_stage := clampi(stage, 0, _charge_definition.stage_count() - 1)
	if not _charging or next_stage == 0:
		_charge_aim = _context_aim(ctx)
	_charging = next_stage > 0
	_charge_stage = next_stage


func on_fire(ctx: Dictionary) -> void:
	_bind_context(ctx)
	_expire_beam()
	if not _beam.is_empty() or _now + EPSILON < _cooldown_until \
			or _outputs.size() >= MAX_PENDING_OUTPUTS:
		return
	var stage := _charge_stage
	if _definition.charge_affinity == ArchetypeDef.Affinity.NONE:
		stage = 0
	stage = clampi(stage, 0, _charge_definition.stage_count() - 1)
	var aim := _charge_aim if _charging else _context_aim(ctx)
	var values := _charge_definition.values_for(stage)
	var geometry_scale := maxf(0.0, float(values["radius_mult"]))
	var overload := stage == _charge_definition.overload_stage() and stage > 0
	var duration := OVERLOAD_BEAM_SECONDS if overload else BASE_BEAM_SECONDS
	if overload and _evolution_id == CORONA_REQUIEM:
		duration = maxf(duration, _evolution_number(CORONA_REQUIEM, "commit_seconds", DEFAULT_CORONA_COMMIT_SECONDS))
	_beam = {
		"pos": _context_position(ctx),
		"aim": aim,
		"length": snappedf(BASE_LENGTH * geometry_scale, VALUE_QUANTUM),
		"width": snappedf(BASE_WIDTH * geometry_scale, VALUE_QUANTUM),
		"damage": snappedf(BASE_DAMAGE_PER_TICK * float(values["damage_mult"]), VALUE_QUANTUM),
		"stage": stage,
		"source_id": int(ctx.get("source_id", 0)),
		"until": _now + duration,
		"next_tick": _now + DAMAGE_TICK_SECONDS,
		"tick_interval": DAMAGE_TICK_SECONDS,
		"overload": overload,
		"corona_used": false,
	}
	_cooldown_until = _now + duration + (OVERLOAD_COOLDOWN_SECONDS if overload else BASE_COOLDOWN_SECONDS)
	_queue_output(_request(BEAM_EFFECT, _beam))
	if overload and _evolution_id == HELIOCENTRIC_OATH:
		_queue_sunline()
	_charging = false
	_charge_stage = 0


func on_tick(dt: float, ctx: Dictionary) -> void:
	_bind_context(ctx, dt)
	_targets_seen = mini((ctx.get("targets", []) as Array).size(), MAX_TARGETS_PER_TICK)
	_incoming_seen = mini((ctx.get("incoming", []) as Array).size(), MAX_INCOMING_PER_TICK)
	_expire_beam()
	_expire_sunlines()
	if not _beam.is_empty():
		_beam["pos"] = _context_position(ctx)
		if not bool(_beam["overload"]):
			_beam["aim"] = _rotate_toward(_beam["aim"] as Vector2, _context_aim(ctx), AIM_SPEED_RADIANS_PER_SECOND * maxf(0.0, dt))
		if _now + EPSILON >= float(_beam["next_tick"]):
			_emit_hits(_beam, BEAM_EFFECT, BEAM_DAMAGE, ctx)
			_beam["next_tick"] = _now + float(_beam["tick_interval"])
	_admit_sunlines()
	for line in _sunlines:
		if _now + EPSILON >= float(line["next_tick"]):
			_emit_hits(line, SUNLINE_EFFECT, SUNLINE_DAMAGE, ctx)
			line["next_tick"] = _now + float(line["tick_interval"])


func on_kill(event: EffectEvent) -> void:
	if event == null or _beam.is_empty() or not bool(_beam["overload"]) \
			or _evolution_id != CORONA_REQUIEM or bool(_beam["corona_used"]):
		return
	if event.source_id != int(_beam["source_id"]) or event.archetype_id != _definition.id:
		return
	var cap := maxf(0.0, _evolution_number(CORONA_REQUIEM, "width_bonus_cap", DEFAULT_WIDTH_BONUS_CAP))
	var bonus := minf(cap, maxf(0.0, _evolution_number(CORONA_REQUIEM, "width_per_kill", DEFAULT_WIDTH_PER_KILL)))
	_beam["width"] = snappedf(float(_beam["width"]) + bonus, VALUE_QUANTUM)
	_beam["corona_used"] = true


func on_park(_reason: StringName) -> void:
	if _budget != null:
		_budget.release_secondaries(_sunlines.size())
	_beam.clear()
	_sunlines.clear()
	_pending_sunlines.clear()
	_outputs.clear()
	_charge_stage = 0
	_charging = false
	_charge_aim = Vector2.RIGHT


func on_resume(budget: EffectBudget) -> void:
	_budget = budget
	_outputs.clear()
	_charging = false
	_charge_stage = 0
	# Recreate views only. The next damage deadlines remain authoritative.
	if not _beam.is_empty():
		var beam := _request(BEAM_EFFECT, _beam)
		beam["restored_view"] = true
		_queue_output(beam)
	for line in _sunlines:
		var view := _request(SUNLINE_EFFECT, line)
		view["restored_view"] = true
		_queue_output(view)


func on_swap(in_or_out: bool) -> void:
	_reset_runtime()
	if in_or_out:
		_charge_aim = Vector2.RIGHT


func outputs() -> Array[Dictionary]:
	var out := _outputs.duplicate(true)
	_outputs.clear()
	return out


func counters() -> Dictionary:
	return {
		"active_beams": 0 if _beam.is_empty() else 1,
		"active_sunlines": _sunlines.size(),
		"pending_sunlines": _pending_sunlines.size(),
		"pending_outputs": _outputs.size(),
		"submitted_this_tick": _submitted_this_tick,
		"targets_seen": _targets_seen,
		"incoming_seen": _incoming_seen,
	}


func snapshot() -> Dictionary:
	var state := {
		"v": SNAPSHOT_VERSION,
		"archetype": String(_definition.id),
		"evolution": String(_evolution_id),
		"beam": _beam,
		"sunlines": _sunlines,
		"pending_sunlines": _pending_sunlines,
		"outputs": _outputs,
		"charge_stage": _charge_stage,
		"charging": _charging,
		"charge_aim": _charge_aim,
		"cooldown_until": _cooldown_until,
		"now": _now,
		"last_tick": _last_tick,
		"submitted_this_tick": _submitted_this_tick,
		"targets_seen": _targets_seen,
		"incoming_seen": _incoming_seen,
	}
	return _encode(state) as Dictionary


func restore(data: Dictionary) -> void:
	var decoded := _decode(data) as Dictionary
	_beam = (decoded.get("beam", {}) as Dictionary).duplicate(true)
	_sunlines = _dictionary_array(decoded.get("sunlines", []), MAX_ACTIVE_SUNLINES)
	_pending_sunlines = _dictionary_array(decoded.get("pending_sunlines", []), MAX_PENDING_SUNLINES)
	_outputs = _dictionary_array(decoded.get("outputs", []), MAX_PENDING_OUTPUTS)
	_normalize_line(_beam)
	for line in _sunlines:
		_normalize_line(line)
	for line in _pending_sunlines:
		_normalize_line(line)
	for request in _outputs:
		_normalize_request(request)
	_charge_stage = clampi(int(decoded.get("charge_stage", 0)), 0, _charge_definition.stage_count() - 1)
	_charging = bool(decoded.get("charging", false))
	_charge_aim = decoded.get("charge_aim", Vector2.RIGHT) as Vector2
	_cooldown_until = float(decoded.get("cooldown_until", 0.0))
	_now = float(decoded.get("now", 0.0))
	_last_tick = int(decoded.get("last_tick", -1))
	_submitted_this_tick = clampi(int(decoded.get("submitted_this_tick", 0)), 0, MAX_SUBMISSIONS_PER_TICK)
	_targets_seen = mini(int(decoded.get("targets_seen", 0)), MAX_TARGETS_PER_TICK)
	_incoming_seen = mini(int(decoded.get("incoming_seen", 0)), MAX_INCOMING_PER_TICK)
	_evolution_id = StringName(String(decoded.get("evolution", "")))


func _bind_context(ctx: Dictionary, dt: float = 0.0) -> void:
	var budget_value: Variant = ctx.get("budget")
	if budget_value is EffectBudget:
		_budget = budget_value as EffectBudget
	var tick := int(ctx.get("tick", _last_tick + 1))
	if tick != _last_tick:
		_last_tick = tick
		_submitted_this_tick = 0
	_now = float(ctx.get("time", _now + maxf(0.0, dt)))


func _context_position(ctx: Dictionary) -> Vector2:
	return ctx.get("position", Vector2.ZERO) as Vector2


func _context_aim(ctx: Dictionary) -> Vector2:
	var aim := (ctx.get("aim", Vector2.RIGHT) as Vector2)
	return aim.normalized() if aim.length_squared() > EPSILON else Vector2.RIGHT


func _rotate_toward(current: Vector2, desired: Vector2, max_radians: float) -> Vector2:
	var delta := clampf(current.angle_to(desired), -max_radians, max_radians)
	return current.rotated(delta).normalized()


func _request(kind: StringName, line: Dictionary) -> Dictionary:
	return {
		"kind": kind,
		"pos": line["pos"],
		"vel": Vector2.ZERO,
		"direction": line["aim"],
		"damage": snappedf(float(line["damage"]), VALUE_QUANTUM),
		"damage_per_tick": snappedf(float(line["damage"]), VALUE_QUANTUM),
		"ttl": snappedf(maxf(0.0, float(line["until"]) - _now), VALUE_QUANTUM),
		"length": snappedf(float(line["length"]), VALUE_QUANTUM),
		"width": snappedf(float(line["width"]), VALUE_QUANTUM),
		"tick_interval": snappedf(float(line["tick_interval"]), VALUE_QUANTUM),
		"stage": int(line["stage"]),
		"source_id": int(line["source_id"]),
		"overload": bool(line["overload"]),
		"evolution": _evolution_id,
	}


static func _normalize_line(line: Dictionary) -> void:
	if line.is_empty():
		return
	line["stage"] = int(line.get("stage", 0))
	line["source_id"] = int(line.get("source_id", 0))
	line["generation"] = int(line.get("generation", 0))
	line["overload"] = bool(line.get("overload", false))
	for key in ["damage", "length", "width", "until", "next_tick", "tick_interval"]:
		line[key] = snappedf(float(line.get(key, 0.0)), VALUE_QUANTUM)


static func _normalize_request(request: Dictionary) -> void:
	request["kind"] = StringName(String(request.get("kind", "")))
	request["evolution"] = StringName(String(request.get("evolution", "")))
	request["stage"] = int(request.get("stage", 0))
	request["source_id"] = int(request.get("source_id", 0))
	request["overload"] = bool(request.get("overload", false))
	for key in ["damage", "damage_per_tick", "ttl", "length", "width", "tick_interval"]:
		request[key] = snappedf(float(request.get(key, 0.0)), VALUE_QUANTUM)


func _queue_output(request: Dictionary) -> void:
	if _outputs.size() < MAX_PENDING_OUTPUTS:
		_outputs.append(request)


func _queue_sunline() -> void:
	if _pending_sunlines.size() >= MAX_PENDING_SUNLINES \
			or _pending_sunlines.size() + _sunlines.size() >= MAX_ACTIVE_SUNLINES:
		return
	var params := _evolution_params(HELIOCENTRIC_OATH)
	var line := _beam.duplicate(true)
	line["damage"] = snappedf(float(_beam["damage"]) * maxf(0.0, float(params.get("repeat_damage_scale", DEFAULT_REPEAT_DAMAGE_SCALE))), VALUE_QUANTUM)
	line["until"] = _now + maxf(0.0, float(params.get("sunline_seconds", DEFAULT_SUNLINE_SECONDS)))
	line["generation"] = clampi(int(params.get("repeat_depth", DEFAULT_REPEAT_DEPTH)), 0, EffectBudget.MAX_TRIGGER_DEPTH)
	_pending_sunlines.append(line)


func _admit_sunlines() -> void:
	if _budget == null:
		return
	for i in range(_pending_sunlines.size() - 1, -1, -1):
		var line := _pending_sunlines[i]
		if _now + EPSILON >= float(line["until"]):
			_pending_sunlines.remove_at(i)
			continue
		if _sunlines.size() >= mini(MAX_ACTIVE_SUNLINES, _budget.max_secondaries) \
				or _outputs.size() >= MAX_PENDING_OUTPUTS or not _capacity_available(1):
			continue
		var event := _event(line, SUNLINE_EFFECT, SUNLINE_DAMAGE, 0.0, 0)
		event.secondary_count = 1
		_submitted_this_tick += 1
		if _budget.submit(event) == EffectBudget.ACCEPTED:
			_sunlines.append(line)
			_queue_output(_request(SUNLINE_EFFECT, line))
		_pending_sunlines.remove_at(i)


func _emit_hits(line: Dictionary, effect_id: StringName, damage_kind: StringName, ctx: Dictionary) -> void:
	if _budget == null:
		return
	var targets := ctx.get("targets", []) as Array
	for i in mini(targets.size(), MAX_TARGETS_PER_TICK):
		if _submitted_this_tick >= MAX_SUBMISSIONS_PER_TICK:
			return
		var target := targets[i] as Dictionary
		if float(target.get("hp", 0.0)) <= 0.0:
			continue
		var target_pos := target.get("pos", Vector2.ZERO) as Vector2
		if not _segment_hits(line, target_pos):
			continue
		var event := _event(line, effect_id, damage_kind, float(line["damage"]), int(target.get("id", 0)))
		_submitted_this_tick += 1
		_budget.submit(event)


func _event(line: Dictionary, effect_id: StringName, damage_kind: StringName, damage: float, target_id: int) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = int(line["source_id"])
	event.archetype_id = _definition.id
	event.effect_id = effect_id
	event.target_id = target_id
	event.damage = snappedf(damage, VALUE_QUANTUM)
	event.damage_kind = damage_kind
	event.payload = {
		"length": snappedf(float(line["length"]), VALUE_QUANTUM),
		"width": snappedf(float(line["width"]), VALUE_QUANTUM),
		"stage": int(line["stage"]),
	}
	if effect_id == SUNLINE_EFFECT:
		event.generation = int(line.get("generation", 1))
		event.ancestry = [{"archetype_id": _definition.id, "effect_id": BEAM_EFFECT}]
	return event


func _capacity_available(secondaries: int) -> bool:
	return _submitted_this_tick < MAX_SUBMISSIONS_PER_TICK \
		and _budget.events_this_tick < _budget.per_tick_events \
		and _budget.secondary_count + secondaries <= _budget.max_secondaries


func _segment_hits(line: Dictionary, point: Vector2) -> bool:
	var origin := line["pos"] as Vector2
	var direction := (line["aim"] as Vector2).normalized()
	var length := maxf(0.0, float(line["length"]))
	var along := clampf((point - origin).dot(direction), 0.0, length)
	var closest := origin + direction * along
	var radius := maxf(0.0, float(line["width"])) * 0.5
	return point.distance_squared_to(closest) <= radius * radius + EPSILON


func _expire_beam() -> void:
	if not _beam.is_empty() and _now + EPSILON >= float(_beam["until"]):
		_beam.clear()


func _expire_sunlines() -> void:
	for i in range(_sunlines.size() - 1, -1, -1):
		if _now + EPSILON >= float(_sunlines[i]["until"]):
			_sunlines.remove_at(i)
			if _budget != null:
				_budget.release_secondaries(1)


func _evolution_params(id: StringName) -> Dictionary:
	for evolution in _definition.evolutions:
		if StringName(String(evolution.get("id", ""))) == id:
			return evolution.get("params", {}) as Dictionary
	return {}


func _evolution_number(id: StringName, key: String, fallback: float) -> float:
	return float(_evolution_params(id).get(key, fallback))


func _reset_runtime() -> void:
	if _budget != null:
		_budget.release_secondaries(_sunlines.size())
	_beam.clear()
	_sunlines.clear()
	_pending_sunlines.clear()
	_outputs.clear()
	_charge_stage = 0
	_charging = false
	_charge_aim = Vector2.RIGHT
	_cooldown_until = 0.0
	_now = 0.0
	_last_tick = -1
	_submitted_this_tick = 0
	_targets_seen = 0
	_incoming_seen = 0
	_budget = null


static func _dictionary_array(value: Variant, cap: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if value is Array:
		for entry in value as Array:
			if entry is Dictionary and out.size() < cap:
				out.append((entry as Dictionary).duplicate(true))
	return out


static func _encode(value: Variant) -> Variant:
	if value is Vector2:
		var vector := value as Vector2
		return {"__v2": [vector.x, vector.y]}
	if value is StringName:
		return String(value)
	if value is Array:
		var array: Array = []
		for entry in value as Array:
			array.append(_encode(entry))
		return array
	if value is Dictionary:
		var dictionary := {}
		for key in value as Dictionary:
			dictionary[String(key)] = _encode((value as Dictionary)[key])
		return dictionary
	return value


static func _decode(value: Variant) -> Variant:
	if value is Array:
		var array: Array = []
		for entry in value as Array:
			array.append(_decode(entry))
		return array
	if value is Dictionary:
		var dictionary := value as Dictionary
		if dictionary.size() == 1 and dictionary.has("__v2"):
			var coordinates := dictionary["__v2"] as Array
			if coordinates.size() == 2:
				return Vector2(float(coordinates[0]), float(coordinates[1]))
		var out := {}
		for key in dictionary:
			out[key] = _decode(dictionary[key])
		return out
	return value
