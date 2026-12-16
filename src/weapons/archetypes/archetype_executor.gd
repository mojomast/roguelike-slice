class_name ArchetypeExecutor
extends RefCounted
## One behaviour runtime per WeaponBuild, one rack clock and one effect budget.
## Spaces supply facts and authorities; this class never clones a mechanic.

const SNAPSHOT_VERSION := 1
const MAX_CAUSES := 64
const MAX_REFLECTION_IDS := 128

var rack: WeaponRack:
	get:
		return _rack_ref.get_ref() as WeaponRack if _rack_ref != null else null
	set(value):
		_rack_ref = weakref(value) if value != null else null
var space: ArchetypeSpace
var budget := EffectBudget.new()
var _rack_ref: WeakRef
var _behaviours: Array[ArchetypeBehaviour] = [null, null]
var _configured_ids: Array[StringName] = [&"", &""]
var _configured_revisions: Array[int] = [-1, -1]
var _needs_restore: Array[bool] = [false, false]
var _rngs: Array[RandomNumberGenerator] = []
var _contexts: Array[Dictionary] = [{}, {}]
var _charge_stages: Array[int] = [0, 0]
var _charging := false
var _release_tick := -1
# Elapsed active portions of the single rack clock. Budget timestamps and
# launch ownership always use the unpaused rack tick.
var _ages: Array[int] = [0, 0]
var _seconds: Array[float] = [0.0, 0.0]
var _audio := ArchetypeAudioFacts.new()
var launches := IdentityLaunch.new()
var _tick_slots: Dictionary = {}
var _causes: Dictionary = {}
var _next_cause := 1
var _active_slot := 0
var _contact_dirty := false
var _perfect_ids: Array[int] = []
var _reflection_ids: Array[int] = []
var _impact_keys: Dictionary = {}
var _counter_keys: Dictionary = {}
var _configured_builds: Array[WeaponBuild] = [null, null]
var route_refusals := 0
var last_route_refusal := ""
var _owner_serials: Array[int] = [1, 1]
var _owner_ticks: Dictionary = {}


func _init() -> void:
	for slot in WeaponRack.COUNT:
		_rngs.append(RandomNumberGenerator.new())


func bind_rack(next: WeaponRack, run_seed: int) -> void:
	if rack == next and next != null:
		next.executor_snapshot_handler = Callable(self, "snapshot")
		return
	if rack != null:
		if rack.executor_snapshot_handler.get_object() == self:
			rack.executor_snapshot_handler = Callable()
		close(&"rack_bind")
	_reset_for_rack_bind()
	rack = next
	if rack == null:
		return
	rack.executor_snapshot_handler = Callable(self, "snapshot")
	_active_slot = rack.active
	for slot in WeaponRack.COUNT:
		_rngs[slot].seed = SeededRng.derive(run_seed, "archetype:%d" % slot)
		_needs_restore[slot] = true
	if int(rack.executor_state.get("v", 0)) == SNAPSHOT_VERSION:
		restore(rack.executor_state)
	else:
		for slot in WeaponRack.COUNT:
			_configure(slot)
		_reconcile_secondaries()


func _reset_for_rack_bind() -> void:
	_behaviours = [null, null]
	_configured_ids = [&"", &""]
	_configured_revisions = [-1, -1]
	_needs_restore = [false, false]
	_contexts = [{}, {}]
	_charge_stages = [0, 0]
	_charging = false
	_release_tick = -1
	_ages = [0, 0]
	_seconds = [0.0, 0.0]
	_audio = ArchetypeAudioFacts.new()
	launches = IdentityLaunch.new()
	_tick_slots.clear()
	_causes.clear()
	_next_cause = 1
	_active_slot = 0
	_contact_dirty = false
	_perfect_ids.clear()
	_reflection_ids.clear()
	_impact_keys.clear()
	_counter_keys.clear()
	_configured_builds = [null, null]
	_owner_serials = [1, 1]
	_owner_ticks.clear()
	route_refusals = 0
	last_route_refusal = ""
	budget = EffectBudget.new()


func bind_space(next: ArchetypeSpace) -> void:
	if space == next:
		return
	if space != null:
		park_active(&"transition")
		space.close(&"bind")
	space = next
	if space != null:
		space.reset_context()


func replace_build(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void:
	if rack == null or slot < 0 or slot >= WeaponRack.COUNT or previous == next:
		return
	_retire_owner(slot)
	_configured_ids[slot] = &""
	_configured_revisions[slot] = -1
	_needs_restore[slot] = true
	_configure(slot)
	_reconcile_secondaries()


func _retire_owner(slot: int) -> void:
	if slot == _active_slot:
		_stop_hold(&"replace")
	if _behaviours[slot] != null:
		_behaviours[slot].on_park(&"replace")
	_behaviours[slot] = null
	_audio.reset_slot(slot)
	launches.reset(slot)
	budget.retire_events(Callable(self, "_event_belongs_to_slot").bind(slot))
	for cause_id in _causes.keys():
		var cause := _causes[cause_id] as Dictionary
		if int(cause["slot"]) == slot:
			retire_cause(int(cause_id), &"replace")
	_owner_serials[slot] += 1
	if _owner_ticks.has(rack.mechanic_tick):
		var owners := _owner_ticks[rack.mechanic_tick] as Dictionary
		owners[slot] = _owner_serials[slot]
	_contexts[slot].clear()
	_configured_builds[slot] = null
	_charge_stages[slot] = 0


func begin_tick(dt: float, active_slot: int) -> void:
	if rack == null or space == null or dt <= 0.0:
		return
	_active_slot = clampi(active_slot, 0, WeaponRack.COUNT - 1)
	rack.advance_mechanics(dt)
	_ages[_active_slot] += 1
	_seconds[_active_slot] += dt
	_tick_slots[rack.mechanic_tick] = _active_slot
	launches.ticks[rack.mechanic_tick] = launches.slots[_active_slot]
	_owner_ticks[rack.mechanic_tick] = {_active_slot: _owner_serials[_active_slot]}
	budget.owner_slot = _active_slot
	budget.owner_serial = _owner_serials[_active_slot]
	budget.owner_slots = _tick_slots
	budget.owner_serials = _owner_serials
	_prune_ticks()
	budget.begin_tick(rack.mechanic_tick)
	_expire_causes()
	_impact_keys.clear()
	_counter_keys.clear()
	_contact_dirty = false
	space.tick(dt)
	_configure(_active_slot)
	var context := _context(_active_slot, true)
	var behaviour := _behaviours[_active_slot]
	if behaviour != null:
		_audio.begin_tick(rack, _active_slot)
		launches.announce(rack, _active_slot)
		behaviour.on_tick(dt, context)
		for fact in context["incoming"] as Array:
			_note_reflection(fact as Dictionary, behaviour)


func set_audio_metadata(slot: int, metadata: Dictionary) -> void:
	_audio.set_metadata(slot, metadata)


func note_audio_phase(phase: StringName) -> void:
	if phase in [&"overdrive", &"synergy"] and behaviour_for(_active_slot) != null:
		_audio.cue(rack, _active_slot, phase)


func note_charge_started() -> void:
	if _charging or rack == null or space == null or behaviour_for(_active_slot) == null:
		return
	_charging = true
	_audio.cue(rack, _active_slot, &"charge_start")
	_audio.cue(rack, _active_slot, &"charge_sustain")


func note_charge_stage(stage: int) -> void:
	if rack == null or space == null:
		return
	_configure(_active_slot)
	var behaviour := _behaviours[_active_slot]
	stage = clampi(stage, 0, 3)
	if behaviour == null or _charge_stages[_active_slot] == stage:
		return
	_charge_stages[_active_slot] = stage
	if stage > 0:
		note_charge_started()
		_audio.cue(rack, _active_slot, &"charge_threshold", {"stage": stage})
	behaviour.on_charge_stage(_charge_stages[_active_slot], _context(_active_slot))
	var id := rack.current().archetype_id
	var view := StringName(ArchetypeRuntimeCatalog.spec(id).get("charge_view", &""))
	if view != &"" and space != null:
		var event := _semantic_event(id, view)
		event.payload["stage"] = _charge_stages[_active_slot]
		space.present(event)


func release_charge(payload: Dictionary, allowed: bool = true) -> bool:
	if rack == null or space == null:
		return false
	var consumes := consumes_charge()
	# ChargeWiring releases belong to an accepted hold. Stage-only callers are
	# the original public executor API and have no wiring lifecycle to consume.
	if payload.has("released") and not _charging:
		return consumes
	if not allowed or not payload.get("released", true) or not payload.get("fire", true):
		cancel_charge(&"release_refused")
		return consumes
	if behaviour_for(_active_slot) == null or _release_tick == rack.mechanic_tick:
		return consumes
	_release_tick = rack.mechanic_tick
	var stage := int(payload.get("stage", 0))
	note_charge_stage(stage)
	if consumes:
		fire_main(true)
	_audio.cue(rack, _active_slot, &"release", {"stage": stage, "perfect": bool(payload.get("perfect", false))})
	_charging = false
	note_charge_stage(0)
	return consumes


func consumes_charge() -> bool:
	return rack != null and behaviour_for(_active_slot) != null \
		and bool(ArchetypeRuntimeCatalog.spec(_configured_ids[_active_slot]).get("charge", false))


func note_primary_fire(damage: float, energy: bool = true) -> void:
	if rack == null or space == null or damage <= 0.0 or behaviour_for(_active_slot) == null:
		return
	var policy := ArchetypeRuntimeCatalog.spec(_configured_ids[_active_slot])
	if not policy.get("augment", false):
		return
	_audio.cue(rack, _active_slot, &"attack")
	if energy and policy.get("primary", false):
		set_fire_damage(damage)
		fire_main()


func fire_main(force: bool = false) -> bool:
	if rack == null or space == null:
		return false
	_configure(_active_slot)
	var behaviour := _behaviours[_active_slot]
	if behaviour == null:
		return false
	var policy := ArchetypeRuntimeCatalog.spec(_configured_ids[_active_slot])
	if not force and policy.get("release_only", false):
		return false
	if not force and consumes_charge() and _charging and not policy.get("primary", false):
		return true
	var context := _context(_active_slot)
	var action := String(policy.get("context_action", "")) if force else ""
	if not action.is_empty():
		context[action] = true
	behaviour.on_fire(context)
	if not action.is_empty():
		context.erase(action)
	return true


func set_fire_damage(damage: float) -> void:
	_contexts[_active_slot]["damage"] = maxf(0.0, damage)


func end_tick() -> void:
	if rack == null or space == null:
		return
	_drain_work()
	if _contact_dirty:
		_contact_dirty = false
		_drain_work()
	var behaviour := behaviour_for(_active_slot)
	if behaviour != null:
		ArchetypeRequests.sync_constructs(self, _active_slot,
			behaviour.constructs(_context(_active_slot)))


func park_active(reason: StringName) -> void:
	if rack == null:
		return
	_stop_hold(reason)
	var swapping := reason == &"swap"
	var hard := reason in [&"death", &"sector", &"exit", &"rack_bind"]
	for slot in WeaponRack.COUNT:
		if swapping and slot != _active_slot:
			continue
		if _behaviours[slot] != null:
			_behaviours[slot].on_park(reason)
			if reason == &"death":
				_behaviours[slot].on_swap(false)
		_charge_stages[slot] = 0
		_contexts[slot].clear()
		if not swapping:
			budget.retire_events(Callable(self, "_event_belongs_to_slot").bind(slot))
	if not swapping:
		_perfect_ids.clear()
		_reflection_ids.clear()
	if space != null:
		space.reset_context()
	for cause_id in _causes.keys():
		var cause := _causes[cause_id] as Dictionary
		if swapping and int(cause["slot"]) != _active_slot:
			continue
		if hard or (int(cause["release"]) == 0 and not bool(cause.get("persistent", false))):
			retire_cause(int(cause_id), reason)
	_reconcile_secondaries()


func _stop_hold(reason: StringName) -> void:
	if _charging:
		_audio.cue(rack, _active_slot, &"cancel", {"reason": reason})
	_charging = false


func cancel_charge(reason: StringName) -> void:
	if reason in [&"swap", &"transition", &"tunnel", &"close", &"sector", &"death", &"exit"]:
		park_active(reason)
	elif rack != null:
		_stop_hold(reason)
		var behaviour := behaviour_for(_active_slot)
		if behaviour != null and space != null:
			behaviour.on_cancel_charge(reason, _context(_active_slot))
		note_charge_stage(0)


func retire_cause(cause_id: int, reason: StringName) -> void:
	if not _causes.has(cause_id):
		return
	var cause := _causes[cause_id] as Dictionary
	_causes.erase(cause_id)
	budget.release_secondaries(int(cause.get("release", 0)))
	var owner_ref := cause.get("space") as WeakRef
	var owner_space := owner_ref.get_ref() as ArchetypeSpace if owner_ref != null else space
	if owner_space != null:
		owner_space.erase_output(cause_id, reason)


func note_projectile_contact(cause: Dictionary, hitbox: Hitbox, at: Vector2,
		_rules: RuleSet, _overdrive: bool) -> Dictionary:
	var original := cause.get("event") as EffectEvent
	if original == null or hitbox == null or space == null:
		return _rejected(0)
	var slot := int(cause.get("slot", 0))
	if slot < 0 or slot >= WeaponRack.COUNT or not _owner_event_is_current(slot, original):
		return _rejected(hitbox.get_instance_id())
	var event := EffectEvent.from_dict(original.to_dict())
	event.target_id = hitbox.get_instance_id()
	event.payload["contact"] = at
	var result := space.apply_damage(event)
	note_accepted_contact(slot, event, result, cause)
	return result


func close(reason: StringName) -> void:
	park_active(reason)
	for cause_id in _causes.keys():
		retire_cause(int(cause_id), reason)
	if space != null:
		space.close(reason)
	budget.secondary_count = 0


func snapshot() -> Dictionary:
	var states: Array[Dictionary] = []
	var rng_states: Array = []
	for slot in WeaponRack.COUNT:
		_configure(slot)
		if _behaviours[slot] != null:
			var state := _behaviours[slot].snapshot()
			state.erase("outputs")
			state.erase("outbox")
			rack.slots[slot].mechanic_state = state
		states.append(rack.slots[slot].mechanic_state.duplicate(true))
		# JSON numbers are doubles; decimal text preserves the full int64 state.
		rng_states.append(str(_rngs[slot].state))
	var saved := budget.snapshot()
	saved.erase("ready")
	saved.erase("deferred")
	return {"v": SNAPSHOT_VERSION, "tick": rack.mechanic_tick,
		"ages": _ages.duplicate(), "seconds": _seconds.duplicate(),
		"time": rack.mechanic_time, "budget": saved,
		"tick_slots": _tick_slots.duplicate(true), "states": states,
		"rng_states": rng_states, "next_cause": _next_cause,
		"owner_serials": _owner_serials.duplicate(), "owner_ticks": _owner_ticks.duplicate(true)}


func restore(data: Dictionary) -> void:
	if rack == null or data.is_empty() or int(data.get("v", 0)) != SNAPSHOT_VERSION:
		return
	if space != null:
		park_active(&"sector")
	_release_tick = -1
	_active_slot = rack.active
	rack.restore_executor(data)
	var ages: Array = data.get("ages", [])
	var seconds: Array = data.get("seconds", [])
	for slot in WeaponRack.COUNT:
		_ages[slot] = int(ages[slot]) if ages.size() > slot else rack.mechanic_tick
		_seconds[slot] = float(seconds[slot]) if seconds.size() > slot else rack.mechanic_time
		_needs_restore[slot] = true
		_configured_revisions[slot] = -1
	var saved_budget: Variant = data.get("budget", {})
	if saved_budget is Dictionary:
		budget.restore(saved_budget as Dictionary)
		budget.retire_events(func(_event: EffectEvent) -> bool: return true)
	_tick_slots.clear()
	var saved_ticks: Variant = data.get("tick_slots", {})
	if saved_ticks is Dictionary:
		for key: Variant in saved_ticks:
			_tick_slots[int(key)] = int((saved_ticks as Dictionary)[key])
	_next_cause = maxi(1, int(data.get("next_cause", 1)))
	var saved_owners: Variant = data.get("owner_serials", [])
	if saved_owners is Array:
		for slot in mini(saved_owners.size(), _owner_serials.size()):
			_owner_serials[slot] = maxi(1, int(saved_owners[slot]))
	_owner_ticks.clear()
	var saved_owner_ticks: Variant = data.get("owner_ticks", {})
	if saved_owner_ticks is Dictionary:
		for tick: Variant in saved_owner_ticks:
			var owners: Variant = (saved_owner_ticks as Dictionary)[tick]
			if owners is Dictionary:
				var restored_owners := {}
				for slot: Variant in owners:
					restored_owners[int(slot)] = int((owners as Dictionary)[slot])
				_owner_ticks[int(tick)] = restored_owners
	var rng_states: Variant = data.get("rng_states", [])
	if rng_states is Array:
		for slot in mini(rng_states.size(), _rngs.size()):
			var saved_state: Variant = rng_states[slot]
			if saved_state is String:
				var text := saved_state as String
				if text.is_valid_int():
					_rngs[slot].state = text.to_int()
			else:
				# Early v1 snapshots used numbers; accept them without changing old defaults.
				_rngs[slot].state = int(saved_state)
	for slot in WeaponRack.COUNT:
		_configure(slot)
	_reconcile_secondaries()


func _reconcile_secondaries() -> void:
	# Live side/rail pools are transient. Keep only reservations backed by
	# serialized behaviour work, never a second copy of an already-launched shot.
	var reserved := 0
	for slot in WeaponRack.COUNT:
		reserved += ArchetypeRuntimeCatalog.reserved(_configured_ids[slot], _behaviours[slot])
	for cause: Dictionary in _causes.values():
		reserved += int(cause.get("release", 0))
	for event in budget._ready:
		if ArchetypeRuntimeCatalog.route(event.archetype_id, event.effect_id).get("op") == &"echo_projectile":
			reserved += event.secondary_count
	budget.secondary_count = clampi(reserved, 0, budget.max_secondaries)
	budget.peak_secondaries = maxi(budget.peak_secondaries, budget.secondary_count)


func _event_belongs_to_slot(event: EffectEvent, slot: int) -> bool:
	return int(event.payload.get("slot", _tick_slots.get(event.tick, _active_slot))) == slot


func behaviour_for(slot: int) -> ArchetypeBehaviour:
	return _behaviours[slot] if slot >= 0 and slot < _behaviours.size() else null


func _configure(slot: int) -> void:
	if rack == null or slot < 0 or slot >= WeaponRack.COUNT:
		return
	var build := rack.slots[slot]
	_configured_builds[slot] = build
	if _configured_revisions[slot] == build.identity_revision \
			and _configured_ids[slot] == build.archetype_id:
		return
	var previous := _configured_ids[slot]
	if previous != build.archetype_id:
		if _behaviours[slot] != null:
			_retire_owner(slot)
			_reconcile_secondaries()
		_behaviours[slot] = _make_behaviour(build.archetype_id)
		_configured_ids[slot] = build.archetype_id
	var behaviour := _behaviours[slot]
	if behaviour == null:
		_configured_revisions[slot] = build.identity_revision
		return
	ArchetypeRuntimeCatalog.configure_evolutions(behaviour,
		ArchetypeLibrary.load_dir().get_def(build.archetype_id), build.evolution_ids)
	if _needs_restore[slot] and not build.mechanic_state.is_empty() \
			and ArchetypeRuntimeCatalog.snapshot_evolutions_match(build.archetype_id,
				build.mechanic_state, build.evolution_ids):
		behaviour.restore(build.mechanic_state)
		behaviour.on_resume(budget)
	_needs_restore[slot] = false
	_configured_revisions[slot] = build.identity_revision


static func _make_behaviour(id: StringName) -> ArchetypeBehaviour:
	if not ArchetypeRuntimeCatalog.admitted(id):
		return null
	return ArchetypeRuntimeCatalog.instantiate(ArchetypeLibrary.load_dir().get_def(id))


func _context(slot: int, refresh: bool = false) -> Dictionary:
	var context := _contexts[slot]
	context["position"] = space.origin()
	context["aim"] = space.aim()
	context["time"] = _seconds[slot]
	context["tick"] = _ages[slot]
	context["rack_tick"] = rack.mechanic_tick
	context["rng"] = _rngs[slot]
	context["budget"] = budget
	context["source_id"] = space.source_id()
	context["charge_stage"] = _charge_stages[slot]
	if refresh:
		context.merge(space.context_facts(), true)
		context["targets"] = space.targets()
		context["incoming"] = space.take_incoming()
		if bool(ArchetypeRuntimeCatalog.spec(_configured_ids[slot]).get("live_projectiles", false)):
			context["projectiles"] = space.projectiles()
		context["grazes"] = space.take_graze_facts()
	elif not context.has("targets"):
		context["targets"] = []
		context["incoming"] = []
	return context


func _note_reflection(fact: Dictionary, behaviour: ArchetypeBehaviour) -> void:
	var id := _configured_ids[_active_slot]
	var policy := ArchetypeRuntimeCatalog.spec(id)
	if bool(policy.get("perfect_reflect_only", false)) and not bool(fact.get("perfect", false)):
		return
	var projectile_id := int(fact.get("id", 0))
	if _reflection_ids.has(projectile_id):
		return
	_reflection_ids.append(projectile_id)
	if _reflection_ids.size() > MAX_REFLECTION_IDS:
		_reflection_ids.pop_front()
	if bool(fact.get("perfect", false)):
		_perfect_ids.append(projectile_id)
		if _perfect_ids.size() > MAX_REFLECTION_IDS:
			_perfect_ids.pop_front()
	var event := _semantic_event(id, StringName(policy.get("reflect_event", &"reflect")))
	event.tick = _ages[_active_slot]
	event.target_id = projectile_id
	event.payload["perfect"] = bool(fact.get("perfect", false))
	behaviour.on_reflect(event)
	_audio.cue(rack, _active_slot, &"reflect", {"perfect": event.payload.perfect})


func _drain_work() -> void:
	for slot in WeaponRack.COUNT:
		var behaviour := _behaviours[slot]
		if behaviour == null or slot != _active_slot:
			continue
		var value: Variant = behaviour.call("outputs")
		if behaviour.has_method("clear_outputs"):
			behaviour.call("clear_outputs")
		# PendingBehaviour outputs mirror accepted budget events; routing both
		# copies would duplicate their damage. They are drained, not replayed.
		if ArchetypeRuntimeCatalog.spec(_configured_ids[slot]).get("outputs", &"") == &"events":
			continue
		if value is Array:
			for output: Variant in value:
				if output is Dictionary:
					var request := output as Dictionary
					var route := ArchetypeRuntimeCatalog.route(_configured_ids[slot],
						StringName(request.get("kind", &"")), true)
					if route.get("op", &"") in [&"projectile", &"view"]:
						_spawn(slot, request)
					else:
						ArchetypeRequests.route(self, slot, request, route)
	for event in budget.drain():
		_route_event(event)


func _spawn(slot: int, output: Dictionary, original: EffectEvent = null) -> void:
	var id := StringName(output.get("archetype_id", _configured_ids[slot]))
	var route := ArchetypeRuntimeCatalog.route(id, StringName(output.get("kind", &"")), true)
	if route.is_empty():
		_refuse_route(id, StringName(output.get("kind", &"")))
		return
	var release := int(route.get("release", 0))
	if _causes.size() >= MAX_CAUSES:
		budget.release_secondaries(release)
		return
	var event := _output_event(slot, output) if original == null else EffectEvent.from_dict(original.to_dict())
	var cause_id := _next_cause
	_next_cause += 1
	var ttl := maxf(0.0, float(output.get("ttl", 0.0)))
	# Pools retire projectiles even when their perspective is suspended. Views
	# expire on the mechanic clock; each cause retains its original adapter.
	var expires := rack.mechanic_time + ttl if route["op"] == &"view" else INF
	_causes[cause_id] = {"slot": slot, "release": release,
		"expires": expires, "event": event, "space": weakref(space)}
	var launch := launches.at_tick(slot, event.tick)
	IdentityLaunch.attach(_causes[cause_id], launch)
	if not launch.is_empty():
		output = output.duplicate()
		IdentityLaunch.attach(output, launch)
	if not space.spawn_output(output, event, cause_id):
		retire_cause(cause_id, &"spawn_refused")
		return
	if output.get("restored_view", false):
		return
	_audio.cue(rack, slot, &"attack")
	var hook := String(route.get("overload_sound", route.get("sound", ""))) \
		if bool(output.get("overload", false)) else String(route.get("sound", ""))
	if not hook.is_empty():
		_sound_once(_counter_keys, "%d:%d:%s" % [rack.mechanic_tick, slot, hook], hook, 1.0)


func _route_event(event: EffectEvent) -> void:
	var slot := int(event.payload.get("slot", _tick_slots.get(event.tick, _active_slot)))
	if slot < 0 or slot >= WeaponRack.COUNT:
		budget.release_secondaries(event.secondary_count)
		_refuse_route(event.archetype_id, event.effect_id)
		return
	if not event.payload.has("owner"):
		var owners := _owner_ticks.get(event.tick, {}) as Dictionary
		event.payload["owner"] = int(owners.get(slot, _owner_serials[slot]))
	if not _owner_event_is_current(slot, event):
		budget.release_secondaries(event.secondary_count)
		return
	var route := ArchetypeRuntimeCatalog.route(event.archetype_id, event.effect_id)
	if route.is_empty():
		budget.release_secondaries(event.secondary_count)
		_refuse_route(event.archetype_id, event.effect_id)
		return
	if event.cosmetic_only or route["op"] == &"present":
		space.present(event)
		var hook := String(route.get("sound", ""))
		if not hook.is_empty():
			var projectile_id := int(event.payload.get("projectile_id", 0))
			var perfect := bool(route.get("perfect_pitch", false)) and _perfect_ids.has(projectile_id)
			EventBus.sound_requested.emit(hook, 1.15 if perfect else 1.0)
		return
	if event.target_id == 0 and event.secondary_count > 0 and bool(route.get("reservation", false)):
		return
	if route["op"] == &"damage" and event.target_id > 0 and event.damage > 0.0:
		var result := space.apply_damage(event)
		note_accepted_contact(slot, event, result, launches.at_tick(slot, event.tick))
		return
	match route["op"]:
		&"region":
			for result in space.apply_region_damage(event, StringName(route.get("shape", &""))):
				var contact := result.get("event") as EffectEvent
				if contact != null:
					note_accepted_contact(slot, contact, result, launches.at_tick(slot, event.tick))
			return
		&"heal":
			space.heal_player(event)
			return
		&"intercept":
			space.remove_projectile(event.target_id, &"intercept")
			return
		&"echo_projectile":
			var payload := event.payload
			var at := Vector2(float(payload.get("pos_x", 0.0)), float(payload.get("pos_y", 0.0)))
			var direction := Vector2(float(payload.get("aim_x", 1.0)), float(payload.get("aim_y", 0.0))).normalized()
			_spawn(slot, {"kind": &"echo_shot", "archetype_id": event.archetype_id,
				"pos": at, "vel": direction * 640.0, "damage": event.damage,
				"ttl": float(payload.get("ttl", 1.5))}, event)
			return
	_refuse_route(event.archetype_id, event.effect_id)


func _refuse_route(id: StringName, effect: StringName) -> void:
	route_refusals += 1
	last_route_refusal = "%s/%s" % [id, effect]


func _owner_event_is_current(slot: int, event: EffectEvent) -> bool:
	if event == null:
		return false
	if event.payload.has("build_identity") and rack != null \
			and StringName(event.payload["build_identity"]) != rack.slots[slot].archetype_id:
		return false
	# v1 facts without an owner predate replacement tracking and remain valid.
	return not event.payload.has("owner") \
		or int(event.payload.get("owner", _owner_serials[slot])) == _owner_serials[slot]


func note_accepted_contact(slot: int, event: EffectEvent, result: Dictionary,
		launch: Dictionary = {}) -> void:
	if slot < 0 or slot >= WeaponRack.COUNT or not _owner_event_is_current(slot, event):
		return
	if result.get("accepted", false) and float(result.get("damage", 0.0)) > 0.0:
		IdentityLaunch.lethal(space, event, result, launch)
	_note_contact(slot, event, result)


func _note_contact(slot: int, event: EffectEvent, result: Dictionary) -> void:
	if slot < 0 or slot >= WeaponRack.COUNT or not _owner_event_is_current(slot, event) \
			or not bool(result.get("accepted", false)):
		return
	event = EffectEvent.from_dict(event.to_dict())
	event.payload["submitted_damage"] = event.damage
	event.tick = _ages[slot]
	event.damage = maxf(0.0, float(result.get("damage", 0.0)))
	if event.damage <= 0.0:
		return
	_contact_dirty = true
	event.payload["accepted_damage"] = event.damage
	event.payload["overkill"] = maxf(0.0, float(result.get("overkill", 0.0)))
	var behaviour := behaviour_for(slot)
	if behaviour != null:
		if event.archetype_id == _configured_ids[slot] and not event.payload.get("echo", false) \
				and ArchetypeRuntimeCatalog.route(event.archetype_id, event.effect_id).get("op") in [&"damage", &"region"]:
			_audio.cue(rack, slot, &"attack")
		_audio.cue(rack, slot, &"impact")
		behaviour.on_hit(event)
		if bool(result.get("killed", false)):
			behaviour.on_kill(event)
	var hook := String(ArchetypeRuntimeCatalog.spec(event.archetype_id).get("impact_sound", ""))
	if not hook.is_empty():
		_sound_once(_impact_keys, "%d:%s" % [rack.mechanic_tick, event.archetype_id], hook, 1.0)


func _output_event(slot: int, output: Dictionary) -> EffectEvent:
	var event := _semantic_event(StringName(String(output.get("archetype_id", _configured_ids[slot]))),
		StringName(String(output.get("kind", ""))))
	event.source_id = int(output.get("source_id", space.source_id()))
	event.damage = maxf(0.0, float(output.get("damage", 0.0)))
	event.damage_kind = event.effect_id
	event.payload["slot"] = slot
	event.payload["owner"] = _owner_serials[slot]
	return event


func _semantic_event(archetype_id: StringName, effect_id: StringName) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = space.source_id()
	event.archetype_id = archetype_id
	event.effect_id = effect_id
	event.tick = rack.mechanic_tick
	event.payload["slot"] = _active_slot
	event.payload["owner"] = _owner_serials[_active_slot]
	return event


func _expire_causes() -> void:
	for cause_id in _causes.keys():
		var cause := _causes[cause_id] as Dictionary
		if float(cause["expires"]) <= rack.mechanic_time:
			retire_cause(int(cause_id), &"expired")


func _prune_ticks() -> void:
	for tick in _tick_slots.keys():
		if int(tick) < rack.mechanic_tick - 128:
			_tick_slots.erase(tick)
			_owner_ticks.erase(tick)
			launches.ticks.erase(tick)


func _sound_once(keys: Dictionary, key: String, hook: String, pitch: float) -> void:
	if keys.has(key):
		return
	keys[key] = true
	EventBus.sound_requested.emit(hook, pitch)


static func _rejected(target_id: int) -> Dictionary:
	return {"accepted": false, "killed": false, "contact": false,
		"damage": 0.0, "overkill": 0.0, "target_id": target_id}
