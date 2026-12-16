class_name RailWeapons
extends RefCounted
## Native rail simulation. Only damage_target writes campaign combat state.
## See docs/progress/BB-rail-runtime.md for the read-only primitive schema.

const UNITS := RailWeaponSpace.UNITS
const BULLET_CAP := 256
const EFFECT_CAP := 128
const OPTION_CAP := 8

var world: GameWorld
var mode: RearViewMode
var rules: RuleSet
var main: WeaponDef
var missile: WeaponDef
var fusion := FusionCore.new()
var weave := LayerStack.new()
var clock := 0.0
var tick := 0
var shots_fired := 0
var hits_landed := 0
var damage_dealt := 0.0
## Published records are reused. Do not retain or mutate them.
var primitives: Array[Dictionary] = []
var bullets := RailWeaponPool.new(BULLET_CAP)
var missiles := RailWeaponPool.new(MissileSwarm.POOL)
var ripples := RailWeaponPool.new(FusionPayloads.MAX_RINGS)
var woven := RailWeaponPool.new(LayerBalance.MAX_PROJECTILES)
var effects := RailWeaponPool.new(EFFECT_CAP)
var options := RailWeaponPool.new(OPTION_CAP)
var charges := RailWeaponPool.new(1)
var space := RailWeaponSpace.new()
var archetype := RailArchetypeSpace.new()
var style := RailWeaponStyle.new()
var pattern: RailWeaponPattern
var charge_wiring := ChargeWiring.new()
var heat := HeatGauge.new()
var payloads := RailWeaponFusion.new()
var layers := RailWeaponLayers.new()
var statuses := RailWeaponStatus.new()
var companions := RailWeaponOptions.new()
var origins: Array[Vector3] = []
var option_angles: Array[float] = []
var cooldowns: Dictionary = {}
var weave_gap := 0.0
var beam_gap := 0.0
## The real swap transaction grants this counter; both firing paths spend it.
var swap_volleys: int:
	get:
		return world.controller.weapons.swap_volleys if world != null and world.controller != null else 0
	set(value):
		if world != null and world.controller != null:
			world.controller.weapons.swap_volleys = value
var _composition := WeavePresenter.new()
var _revision := -1
var _mod_signature := ""
var _slot := -1
var _weapon_id: StringName = &""
var _spin := 0.0
var _released := 0.0
var _legacy_charge := 0.0
var _closed := true
var motion_launch: Dictionary = {}
var _fire_launch: Dictionary = {}


func _init() -> void:
	for pool in [bullets, missiles, ripples, woven, effects, options, charges]:
		pool.cause_retired = Callable(self, "_retire_archetype_cause")


func bind(next_world: GameWorld, next_mode: RearViewMode) -> void:
	close()
	for pool: RailWeaponPool in [bullets, missiles, ripples]:
		pool.launch_source = _launch_source
	for pool in [bullets, missiles, ripples, woven, effects, options, charges]:
		pool.cause_retired = Callable(self, "_retire_archetype_cause")
	world = next_world
	mode = next_mode
	space.mode = mode
	_closed = world == null or mode == null or world.controller == null
	if _closed:
		return
	clock = 0.0
	tick = 0
	shots_fired = 0
	hits_landed = 0
	damage_dealt = 0.0
	style.tint.reset()
	charge_wiring = ChargeWiring.new()
	heat = HeatGauge.new()
	if world.feel != null and world.feel.kit != null:
		heat.from_dict(world.feel.kit.heat.to_dict())
		heat.last_fire_s -= world.ctx.time
		heat.overheat_start_s -= world.ctx.time
	_revision = -1
	_slot = -1
	_weapon_id = &""
	pattern = RailWeaponPattern.new()
	pattern.runtime = self
	cooldowns = world.controller.weapons._cooldowns.duplicate()
	_spin = world.controller.weapons._spin_up
	_released = world.controller.weapons._fire_release
	_composition._read_cli()
	charge_wiring.weapon_definitions = \
		world.controller.weapons.charge_wiring.weapon_definitions.duplicate()
	charge_wiring.stage_changed.connect(Callable(world.controller.weapons, "_on_charge_stage"))
	if mode.flight != null:
		mode.flight.reflection_reported = Callable(archetype, "record_reflection")
	archetype.setup(self)
	var executor := world.controller.weapons.archetype_executor
	if executor.space != null and executor.space != archetype:
		executor.park_active(&"tunnel")
	executor.bind_space(archetype)
	companions.reset(mode.player_position)
	layers.fx.health_cap = mode.current_health()
	_sync_loadout()
	space.refresh()
	space.remember()


func step(intent: PlayerIntent, dt: float) -> void:
	if _closed or absf(dt - RailSpace.FIXED_DT) > RailSpace.FIXED_DT_EPSILON:
		return
	if mode.transition.phase != RearTransition.Phase.ACTIVE:
		cancel_charge(&"transition")
		_clear_beams()
		_publish()
		return
	clock += dt
	tick += 1
	heat.tick(clock, dt)
	if world.weapon_rack != null:
		world.weapon_rack.tick(dt)
	if intent.swap:
		EventBus.weapon_swap_requested.emit()
	_sync_loadout()
	space.refresh()
	weave_gap = maxf(0.0, weave_gap - dt)
	beam_gap = maxf(0.0, beam_gap - dt)
	for id: StringName in cooldowns:
		cooldowns[id] = maxf(0.0, float(cooldowns[id]) - dt)
	if intent.fire:
		_released = 0.0
		_spin += dt
	else:
		_released += dt
		if _released > WeaponSystem.SPIN_UP_RELEASE_RESET:
			_spin = 0.0
	style.tint.advance(dt)
	_clear_beams()
	RailWeaponFire.age_effects(self, dt)
	companions.step(self, dt)
	payloads.begin_tick(self)
	layers.begin_tick(self, dt)
	statuses.tick(self, dt)
	var executor := world.controller.weapons.archetype_executor
	if executor.space != archetype:
		executor.bind_space(archetype)
	executor.begin_tick(dt, world.weapon_rack.active if world.weapon_rack != null else 0)
	RailWeaponMotion.step(self, dt)
	_fire_intent(intent, dt)
	archetype.sync()
	executor.end_tick()
	payloads.flush(self)
	space.remember()
	_publish()


func _sync_loadout() -> void:
	var side := world.controller.weapons
	var bar := world.controller.receiver.bar
	rules = world.ctx.rules if world.ctx.rules != null else bar.rules
	main = side.main_weapon(bar)
	missile = side.missile_weapon(bar)
	var slot := world.weapon_rack.active if world.weapon_rack != null else 0
	var changed := side.fusion.revision != _revision or slot != _slot
	if changed:
		fusion.adopt(side.fusion.absorbed, side.fusion.infused)
		_revision = side.fusion.revision
		if _slot >= 0 and slot != _slot:
			cancel_charge(&"swap")
		_slot = slot
	if main == null:
		return
	changed = fusion.observe(main.id, missile.id if missile != null else &"",
		rules.i("fusion_slots")) or changed
	var mod_signature := _composition._mod_signature()
	if changed or mod_signature != _mod_signature:
		weave = _composition._build(fusion)
		# commit_swap reads this live summary. Firing clocks/sims stay suspended.
		side.weave = weave
		if _composition._signature != weave.signature():
			_composition._signature = weave.signature()
			var combo := weave.combo()
			EventBus.weave_changed.emit(WeaveVolley.summary(weave,
				side.weave_view.resolved_plan(weave)), PackedStringArray(weave.ids()),
				combo.id if combo != null else &"")
		_mod_signature = mod_signature
		style.tint.set_recipe(fusion.recipe.id if fusion.recipe != null else &"")
	if _weapon_id != main.id:
		cancel_charge(&"weapon")
		_weapon_id = main.id


func _fire_intent(intent: PlayerIntent, dt: float) -> void:
	if main == null or origins.is_empty():
		return
	var side := world.controller.weapons
	var archetype_main := side.has_archetype_main() and side.archetype_executor.space == archetype
	var executor := side.archetype_executor
	var consumes := executor.consumes_charge()
	var base_damage := main.damage
	if main.pattern != null and main.pattern.bullet != null:
		base_damage = main.pattern.bullet.damage
	executor.set_fire_damage(base_damage)
	var bot := world.controller.intent_source is Autopilot
	var auto_fire := ChargeWiring.intent_auto_fire(world.controller.intent_source)
	var stages := charge_wiring.stages_for(main)
	var staged := not bot and stages != null and main.kind != WeaponDef.Kind.BEAM
	if not bot:
		var dedicated := auto_fire or (consumes and not staged)
		var definition := stages if staged else ChargeWiring.DEFAULT_STAGES if dedicated else null
		var charge_mode := ChargeStageModel.Mode.AUTO_FIRE if dedicated else ChargeStageModel.Mode.MANUAL
		var payload := charge_wiring.tick(dt, intent.fire, intent.charge,
			definition, charge_mode, auto_fire and not staged and not consumes)
		if bool(payload.get("fire", false)):
			if consumes:
				var allowed := not heat.is_overheated(clock)
				if float(payload.get("heat_cost", 0.0)) > 0.0:
					var cost := heat.heat_per_shot
					heat.heat_per_shot = maxf(0.0, float(payload.get("heat_cost", 0.0)))
					allowed = heat.try_fire(clock)
					heat.heat_per_shot = cost
				executor.release_charge(payload, allowed)
			elif staged:
				var cost := heat.heat_per_shot
				heat.heat_per_shot = maxf(0.0, float(payload.get("heat_cost", 0.0)))
				if heat.try_fire(clock):
					_fire_native(main, payload)
				heat.heat_per_shot = cost
				executor.release_charge(payload)
			else:
				_fire_launch = _native_launch(main)
				RailWeaponFire.charge_volley(self, payload)
				_stamp_bullets()
				executor.release_charge(payload)
	var legacy := not archetype_main and main.charge_time > 0.0 \
		and main.kind != WeaponDef.Kind.BEAM and not staged
	var heat_ok := not heat.is_overheated(clock)
	if intent.fire:
		if archetype_main:
			if heat_ok and ready(main):
				shots_fired += 1
				side.archetype_executor.fire_main()
		elif main.kind == WeaponDef.Kind.BEAM:
			if heat_ok:
				_fire_launch = _native_launch(main)
				if beam_gap <= 0.0:
					executor.fire_main()
				RailWeaponFire.beam(self, main, dt)
				_fire_launch = {}
		elif legacy:
			_legacy_charge = minf(main.charge_time, _legacy_charge + dt)
		elif (not staged or auto_fire) and heat_ok and ready(main):
			_fire_native(main)
		if missile != null and heat_ok and ready(missile):
			_fire_native(missile, {}, true)
	elif _legacy_charge > 0.0:
		if heat_ok and _legacy_charge >= main.charge_time - WeaponSystem.CHARGE_EPSILON:
			_fire_native(main, {"damage_mult": main.charge_damage_mult,
				"projectile_mult": main.charge_pattern_mult})
		_legacy_charge = 0.0
	charges.clear()
	var held := charge_wiring.model.is_charging() or _legacy_charge > 0.0
	if held:
		var p := charges.acquire(&"charge", origins[0])
		p.progress = clampf(charge_wiring.model.held_time() /
			maxf(0.0001, charge_wiring.model.definition.last_threshold_s()), 0.0, 1.0)
		if legacy:
			p.progress = _legacy_charge / maxf(main.charge_time, 0.0001)
		p.radius = lerpf(0.10, 0.45, float(p.progress))
		style.apply(p, main.charge_vfx if main.charge_vfx != &"" else &"ripple_charge",
			style.weapon_color(main))
		p.look = style.weapon_look(self, main.id)


func _launch_source() -> Dictionary:
	return motion_launch if not motion_launch.is_empty() else _fire_launch


func _native_launch(weapon: WeaponDef) -> Dictionary:
	var side := world.controller.weapons
	var launch := WeaponContactFacts.launch(side.archetype_executor, weapon)
	if not launch.is_empty():
		# Keep the resolved plan out of EffectEvent's serializable payload. It
		# follows the pooled launch, even across a loadout replacement.
		launch.plan = side.weave_view.resolved_plan(weave)
		launch.look = style.weapon_look(self, weapon.id)
	return launch


func _fire_native(weapon: WeaponDef, payload: Dictionary = {}, auxiliary := false) -> void:
	var side := world.controller.weapons
	_fire_launch = _native_launch(weapon)
	if not auxiliary and not side.has_archetype_main():
		side.archetype_executor.fire_main()
	RailWeaponFire.fire(self, weapon, payload, auxiliary)
	_stamp_bullets()


func _stamp_bullets() -> void:
	# PatternRunner finalizes damage after pool acquisition (including delay,
	# staged scaling and option patterns). Only seal this volley's new records.
	if not _fire_launch.is_empty():
		for i in range(bullets.live.size() - 1, -1, -1):
			var p := bullets.live[i]
			if not is_same(p.launch, _fire_launch):
				break
			p.cause = _fire_launch.duplicate()
			p.cause.damage = p.damage
			p.cause.essence = p.essence
	_fire_launch = {}


func ready(w: WeaponDef) -> bool:
	if float(cooldowns.get(w.id, 0.0)) > 0.000001:
		return false
	var rate := rules.f("fire_rate_mult") * \
		(fusion.fire_rate_mult() if w.id == fusion.primary else 1.0)
	var span := rules.f("spin_up_time")
	var ramp := 1.0 if span <= 0.0 else clampf(_spin / span, 0.0, 1.0)
	cooldowns[w.id] = w.cooldown / maxf(0.1, rate) / (1.0 + maxf(0.0, rules.f("spin_up_max")) * ramp)
	return true


func hurt(id: int, amount: float, at: Vector3, essence: StringName = &"", depth: int = -1,
		launch: Dictionary = {}) -> bool:
	if amount <= 0.0 or not space.damageable(id) or mode.flight == null:
		return false
	var position := space.position(id)
	var before := float(mode.flight.target_hp.get(id, 0.0))
	var dealt: bool = mode.flight.damage_target(mode, id, amount)
	if not dealt:
		return false
	var after := float(mode.flight.target_hp.get(id, 0.0))
	var effective := before - after
	hits_landed += 1
	damage_dealt += effective if before > 0.0 else amount
	if launch.is_empty() and (depth == 0 or not _fire_launch.is_empty()):
		launch = _launch_source()
	var original := launch.get("event") as EffectEvent
	if original != null and effective > 0.0:
		var event := EffectEvent.from_dict(original.to_dict())
		event.target_id = id
		event.damage = amount
		event.payload["position"] = archetype._flatten(position)
		event.payload["death_pos"] = event.payload.position
		event.payload["contact_pos"] = archetype._flatten(at)
		world.controller.weapons.archetype_executor.note_accepted_contact(int(launch.slot), event,
			{"accepted": true, "damage": effective, "killed": after <= 0.0,
			"overkill": maxf(0.0, amount - before)})
	if depth >= 0:
		payloads.report(self, id, at, amount / maxf(rules.f("damage_mult"), 0.0001), essence, depth)
	if not space.exists(id):
		layers.note_kill(self, at)
	return true


func cancel_charge(reason: StringName) -> void:
	charge_wiring.cancel(reason)
	_legacy_charge = 0.0
	charges.clear()
	if world != null and world.controller != null:
		var executor := world.controller.weapons.archetype_executor
		if executor.space == archetype:
			executor.cancel_charge(reason)
			if reason == &"pause":
				executor.park_active(reason)


func _clear_beams() -> void:
	for i in range(effects.live.size() - 1, -1, -1):
		if bool(effects.live[i].continuous) and (effects.live[i].get("cause", {}) as Dictionary).is_empty():
			effects.release(i)


func _publish() -> void:
	primitives.clear()
	for pool in [bullets, missiles, ripples, woven, effects, options, charges]:
		primitives.append_array(pool.live)


func archetype_contact(cause: Dictionary, target_id: int, at: Vector3) -> Dictionary:
	var original := cause.get("event") as EffectEvent
	if original == null or world == null or world.controller == null \
			or world.controller.weapons.archetype_executor.space != archetype:
		return {"accepted": false, "killed": false, "contact": false,
			"damage": 0.0, "overkill": 0.0, "target_id": target_id}
	if bool(cause.get("ordinary", false)):
		var accepted := hurt(target_id, float(cause.damage) * rules.f("damage_mult"), at,
			cause.essence, 0, cause)
		return {"accepted": accepted, "killed": accepted and not space.exists(target_id)}
	var executor := world.controller.weapons.archetype_executor
	var slot := int(cause.get("slot", 0))
	if slot < 0 or slot >= WeaponRack.COUNT or not executor._owner_event_is_current(slot, original):
		return {"accepted": false, "killed": false}
	var event := EffectEvent.from_dict(original.to_dict())
	event.target_id = target_id
	event.payload["contact"] = archetype._flatten(at)
	var result := archetype.apply_damage(event)
	executor.note_accepted_contact(slot, event, result)
	return result


func _retire_archetype_cause(cause: Dictionary, reason: StringName) -> void:
	if world != null and world.controller != null and not cause.is_empty():
		world.controller.weapons.archetype_executor.retire_cause(
			int(cause.get("cause_id", 0)), reason)


func close() -> void:
	_closed = true
	style.reset_audio()
	cancel_charge(&"close")
	# Pool retirement below releases rail-owned causes only. Side-world shots
	# keep their original executor causes across the perspective round trip.
	if mode != null and mode.flight != null \
			and mode.flight.reflection_reported.get_object() == archetype:
		mode.flight.reflection_reported = Callable()
	archetype.close(&"close")
	for pool in [bullets, missiles, ripples, woven, effects, options, charges]:
		pool.clear(&"close")
		pool.cause_retired = Callable()
		pool.launch_source = Callable()
	motion_launch = {}
	_fire_launch = {}
	primitives.clear()
	cooldowns = {}
	space.previous.clear()
	payloads.clear()
	layers.clear()
	statuses.clear()
	if pattern != null:
		pattern.runtime = null
		pattern.free()
		pattern = null
	_spin = 0.0
	_released = 0.0
	weave_gap = 0.0
	beam_gap = 0.0
	world = null
	mode = null
	space.mode = null
	archetype._r = null
