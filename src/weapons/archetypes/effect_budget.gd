class_name EffectBudget
extends RefCounted
## Fixed-step admission control for archetype effects.
## Call begin_tick(), submit effects, then drain(). Accepted secondary entities
## stay reserved until release_secondaries(); deferred work is retried next tick.

enum Result { ACCEPTED, DEFERRED, REFUSED }
const ACCEPTED := Result.ACCEPTED
const DEFERRED := Result.DEFERRED
const REFUSED := Result.REFUSED

const MAX_TRIGGER_DEPTH := 3
const PER_TICK_EVENTS := 48
const MAX_SECONDARIES := 64
const HISTORY_SIZE := 128

var max_trigger_depth: int
var per_tick_events: int
var max_secondaries: int
var history_limit: int

var current_tick := 0
var events_this_tick := 0
var secondary_count := 0
var accepted_count := 0
var deferred_count := 0
var refused_count := 0
var cosmetic_drop_count := 0
var depth_refusal_count := 0
var cycle_refusal_count := 0
var invalid_refusal_count := 0
var drained_count := 0
var max_depth_seen := 0
var peak_secondaries := 0

var _next_sequence := 0
var _ready: Array[EffectEvent] = []
var _deferred: Array[EffectEvent] = []
var _history: Array[Dictionary] = []
var _history_head := 0


func _init(trigger_depth: int = MAX_TRIGGER_DEPTH, tick_events: int = PER_TICK_EVENTS,
		secondary_cap: int = MAX_SECONDARIES, history_cap: int = HISTORY_SIZE) -> void:
	max_trigger_depth = maxi(0, trigger_depth)
	per_tick_events = maxi(0, tick_events)
	max_secondaries = maxi(0, secondary_cap)
	history_limit = maxi(0, history_cap)


## Starts a new fixed tick and admits deferred events in original (tick,
## sequence) order until a budget is reached. Use strictly increasing ticks.
func begin_tick(tick_value: int) -> void:
	current_tick = tick_value
	events_this_tick = 0
	_next_sequence = 0
	_deferred.sort_custom(_stable_before)
	var pending: Array[EffectEvent] = []
	for event in _deferred:
		match _capacity_for(event):
			Result.ACCEPTED:
				_accept(event)
			Result.REFUSED:
				_drop_cosmetic(event)
			Result.DEFERRED:
				pending.append(event)
	_deferred = pending


func submit(event: EffectEvent) -> Result:
	if event == null:
		invalid_refusal_count += 1
		refused_count += 1
		return Result.REFUSED
	_stamp_identity(event)
	if event.archetype_id == &"" or event.effect_id == &"" or event.generation < 0 \
			or event.secondary_count < 0:
		invalid_refusal_count += 1
		return _refuse(event)
	if event.generation > max_trigger_depth:
		depth_refusal_count += 1
		return _refuse(event)
	if _has_self_cycle(event):
		cycle_refusal_count += 1
		return _refuse(event)
	match _capacity_for(event):
		Result.ACCEPTED:
			_accept(event)
			return Result.ACCEPTED
		Result.REFUSED:
			_drop_cosmetic(event)
			return Result.REFUSED
	_deferred.append(event)
	deferred_count += 1
	_record(event, Result.DEFERRED)
	return Result.DEFERRED


## Returns accepted work in stable order. Draining does not release secondary
## reservations because the spawned entities can outlive this simulation tick.
func drain() -> Array[EffectEvent]:
	_ready.sort_custom(_stable_before)
	var out := _ready.duplicate()
	_ready.clear()
	drained_count += out.size()
	return out


func release_secondaries(count: int) -> void:
	secondary_count = maxi(0, secondary_count - maxi(0, count))


func pending_count() -> int:
	return _deferred.size()


func history() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _history.size() < history_limit:
		return _history.duplicate(true)
	for i in _history.size():
		out.append(_history[(_history_head + i) % _history.size()].duplicate(true))
	return out


func counters() -> Dictionary:
	return {
		"accepted": accepted_count,
		"deferred": deferred_count,
		"refused": refused_count,
		"cosmetic_dropped": cosmetic_drop_count,
		"depth_refused": depth_refusal_count,
		"cycle_refused": cycle_refusal_count,
		"invalid_refused": invalid_refusal_count,
		"drained": drained_count,
		"pending": pending_count(),
		"events_this_tick": events_this_tick,
		"secondaries": secondary_count,
		"peak_secondaries": peak_secondaries,
		"max_depth_seen": max_depth_seen,
		"history": _history.size(),
	}


func _stamp_identity(event: EffectEvent) -> void:
	if event.tick < 0:
		event.tick = current_tick
	if event.sequence < 0:
		event.sequence = _next_sequence
	_next_sequence = maxi(_next_sequence, event.sequence + 1)


func _capacity_for(event: EffectEvent) -> Result:
	if secondary_count + event.secondary_count > max_secondaries:
		return Result.REFUSED if event.cosmetic_only else Result.DEFERRED
	if events_this_tick >= per_tick_events:
		return Result.DEFERRED
	return Result.ACCEPTED


func _accept(event: EffectEvent) -> void:
	_ready.append(event)
	events_this_tick += 1
	accepted_count += 1
	secondary_count += event.secondary_count
	peak_secondaries = maxi(peak_secondaries, secondary_count)
	max_depth_seen = maxi(max_depth_seen, event.generation)
	_record(event, Result.ACCEPTED)


func _drop_cosmetic(event: EffectEvent) -> void:
	cosmetic_drop_count += 1
	_refuse(event)


func _refuse(event: EffectEvent) -> Result:
	refused_count += 1
	_record(event, Result.REFUSED)
	return Result.REFUSED


func _has_self_cycle(event: EffectEvent) -> bool:
	for pair in event.ancestry:
		if StringName(String(pair.get("archetype_id", ""))) == event.archetype_id \
				and StringName(String(pair.get("effect_id", ""))) == event.effect_id:
			return true
	return false


func _record(event: EffectEvent, result: Result) -> void:
	if history_limit <= 0:
		return
	var row := event.to_dict()
	row["result"] = result
	row["recorded_tick"] = current_tick
	if _history.size() < history_limit:
		_history.append(row)
	else:
		_history[_history_head] = row
		_history_head = (_history_head + 1) % history_limit


static func _stable_before(a: EffectEvent, b: EffectEvent) -> bool:
	if a.tick == b.tick:
		return a.sequence < b.sequence
	return a.tick < b.tick
