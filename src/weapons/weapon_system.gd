class_name WeaponSystem
extends Node
## Fires the player's weapons each tick from the ship and every option.
## Which weapons are active comes from the power bar plus rule-driven slot
## wiring, so drafting "Rail Driver" turns the Laser slot into a rail gun
## without touching this code. All hits go through the CombatSpace.
##
## Fusion: guns you power past melt into the FusionCore, and every hit the
## active gun lands is reported to FusionPayloads, which fires the fused
## essences (shards, arcs, blasts...). Projectile hits are resolved by
## GameWorld and arrive through on_projectile_hit(). See docs/FUSION.md.

const CHARGE_EPSILON := 0.0001
## A gap longer than this in seconds drops the sustained-fire ramp back to cold.
const SPIN_UP_RELEASE_RESET := 0.25
## A continuous beam reports a hit on each impact spark, worth this fraction
## of its per-second damage.
const BEAM_PROC_SCALE := 0.1


## One live ripple ring. `hit` holds the entities this ring already damaged,
## so a ring hits each enemy exactly once as it expands past it.
class RippleRing:
	var origin := Vector2.ZERO
	var position := Vector2.ZERO
	var radius := 0.0
	var start_radius := 0.0
	var speed := 0.0
	var growth := 0.0
	var lifetime := 1.0
	var age := 0.0
	var damage := 0.0
	var impact_vfx: StringName = &""
	var vfx_handle := 0
	var hit: Dictionary = {}
	var cause: Dictionary = {}


var missiles: MissileSwarm
var shots_fired := 0
var hits_landed := 0
## Visual charge on guns that have no charge_time. A release does not add a shot.
var accent_model := ChargeShotModel.new()
var accent_releases := 0
var last_accent_payload: Dictionary = {}
## Mirrors a real charge_time weapon. The shot still uses WeaponDef.charge_damage_mult.
var charge_model := ChargeShotModel.new()
var last_charge_payload: Dictionary = {}
var charge_wiring := ChargeWiring.new()
var last_staged_payload: Dictionary = {}
var last_charge_cancel: Dictionary = {}
var staged_releases := 0
## Live rings, oldest first. Read by tests and the HUD; gameplay owns them.
var ripples: Array[RippleRing] = []
var fusion := FusionCore.new()
var payloads := FusionPayloads.new()
var fusion_view := FusionPresenter.new()
## Orthogonal layer weave on top of the Fusion Core. See docs/WEAVE.md.
var weave := LayerStack.new()
var weave_sim := LayerSim.new()
var weave_view := WeavePresenter.new()
## Volleys left that carry the swap-in element boost.
var swap_volleys := 0
## When set, fusion changes are copied onto the active weapon build.
var rack: WeaponRack
var archetype_executor := ArchetypeExecutor.new()
var horizontal_archetype: HorizontalArchetypeSpace
var _rack_revision := -1

var _cooldowns: Dictionary = {}
var _beam_handles: Array[int] = []
var _beam_weapon: StringName = &""
var _impact_timer := 0.0
var _chain_seed := 0
var _charging := false
var _charge := 0.0
var _charge_weapon: StringName = &""
var _charge_handle := 0
var _spin_up := 0.0
var _fire_release := 0.0
var _accent_handle := 0
## Optional (now_s) -> bool. A false result refuses the next shot. Unset means
## the gun is not heat-gated.
var heat_check: Callable = Callable()
var _intent_context := false
var _intent_charge := false
var _intent_auto_fire := true
var _intent_autopilot := false
var _charge_volley_adapter: Callable = Callable()
var _staged_heat_spend: Callable = Callable()
var _audio_plans: Array[Dictionary] = [{}, {}]
var _staged_weapon_id: StringName = &""


func bind_rack(next: WeaponRack, run_seed: int = 0) -> void:
	if rack != next:
		_audio_plans = [{}, {}]
		if charge_wiring.model.is_charging():
			cancel_charge(&"rack_bind")
	rack = next
	_rack_revision = -1
	if rack != null:
		rack.charge_cancel = Callable(self, "cancel_charge").bind(&"swap")
		archetype_executor.bind_rack(rack, run_seed)


func replace_build(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void:
	if previous != next and slot >= 0 and slot < WeaponRack.COUNT:
		_audio_plans[slot] = {}
		if rack != null and slot == rack.active:
			cancel_charge(&"replace")
	archetype_executor.replace_build(slot, previous, next)


static func supported_archetypes() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var library := ArchetypeLibrary.load_dir()
	for id: StringName in ArchetypeRuntimeCatalog.DEFINITIONS:
		if not ArchetypeAdmission.permits(id):
			continue
		var definition := library.get_def(id)
		if definition != null:
			rows.append({"id": id, "display_name": definition.display_name,
				"mechanic_summary": definition.mechanic_summary,
				"evolutions": definition.evolutions.duplicate(true)})
	return rows


func _init() -> void:
	charge_wiring.stage_changed.connect(_on_charge_stage)


func _on_charge_stage(event: Dictionary) -> void:
	var stage := int(event["stage"])
	if stage > int(event["previous_stage"]):
		EventBus.sound_requested.emit("charge_threshold", 1.0 + 0.15 * (stage - 1))
	if rack != null:
		archetype_executor.note_charge_stage(stage)


func set_charge_stages(weapon_id: StringName, definition: ChargeStageDef) -> void:
	charge_wiring.set_weapon_stages(weapon_id, definition)


func note_charge_intent(charge_held: bool, auto_fire: bool, autopilot: bool,
		volley_adapter: Callable = Callable(), heat_spend: Callable = Callable()) -> void:
	_intent_context = true
	_intent_charge = charge_held
	_intent_auto_fire = auto_fire
	_intent_autopilot = autopilot
	_charge_volley_adapter = volley_adapter
	_staged_heat_spend = heat_spend


func cancel_charge(reason: StringName) -> Dictionary:
	last_charge_cancel = charge_wiring.cancel(reason)
	_cancel_charge()
	_drop_accent()
	if rack != null:
		archetype_executor.cancel_charge(reason)
	return last_charge_cancel


func setup(spawn_root: Node2D, game: GameWorld = null) -> void:
	missiles = MissileSwarm.new()
	missiles.name = "Missiles"
	missiles.hit_reported = _on_missile_hit
	missiles.damage_applier = apply_weapon_damage
	spawn_root.add_child(missiles)
	if game != null:
		horizontal_archetype = HorizontalArchetypeSpace.new()
		horizontal_archetype.setup(game, spawn_root)
		archetype_executor.bind_space(horizontal_archetype)
		game.bullets.cause_retired = Callable(self, "retire_archetype_cause")
		game.feel.kit.reflection_reported = Callable(horizontal_archetype, "record_reflection")


func main_weapon(bar: PowerBar) -> WeaponDef:
	if rack != null and rack.current().primary_id != &"":
		var selected := WeaponLibrary.get_weapon(rack.current().primary_id)
		if selected != null:
			return selected
	return WeaponLibrary.get_weapon(bar.weapon_for_group(&"main", "shot_weapon"))


func has_archetype_main() -> bool:
	return rack != null and archetype_executor.space != null \
		and rack.current().archetype_id != &"" \
		and archetype_executor.behaviour_for(rack.active) != null \
		and not bool(ArchetypeRuntimeCatalog.spec(rack.current().archetype_id).get("augment", false))


## Side and rail use the same hold policy, but each owns its heat authority.
func tick_charge_input(wiring: ChargeWiring, dt: float, firing: bool, dedicated: bool,
		auto_mode: bool, bot: bool, stages: ChargeStageDef) -> Dictionary:
	var was_held := wiring.model.is_charging()
	if bot:
		if was_held:
			wiring.cancel(&"autopilot")
			archetype_executor.cancel_charge(&"autopilot")
		return {}
	var consumes := archetype_executor.consumes_charge()
	var separate := auto_mode or (consumes and stages == null)
	var definition := stages if stages != null else ChargeWiring.DEFAULT_STAGES if separate else null
	var mode := ChargeStageModel.Mode.AUTO_FIRE if separate else ChargeStageModel.Mode.MANUAL
	var payload := wiring.tick(dt, firing, dedicated, definition, mode,
		auto_mode and stages == null and not consumes)
	if wiring.model.is_charging():
		archetype_executor.note_charge_started()
	elif payload.get("released", false) and not payload.get("fire", false):
		archetype_executor.release_charge(payload)
	elif was_held and payload.is_empty():
		# ChargeWiring can cancel internally on a definition or mode change.
		archetype_executor.cancel_charge(&"weapon")
	return payload


## Always resolve through the same presenter as ordinary launch ownership.
## Rail can be entered before the first horizontal update has run.
func sync_identity_audio(layers: LayerStack, look: Dictionary = {}) -> void:
	weave_view._system = self
	if rack == null or rack.current().archetype_id == &"":
		return
	archetype_executor._configure(rack.active)
	var plan := weave_view.resolved_plan(layers)
	archetype_executor.launches.bind(rack.active, plan, look)
	if plan.is_empty() or is_same(plan, _audio_plans[rack.active]):
		return
	_audio_plans[rack.active] = plan
	var combo := layers.combo()
	archetype_executor.launches.select_combo(rack.active, combo.id if combo != null else &"")
	var modifiers: Array[StringName] = []
	for family in ["delivery", "movement", "transformation"]:
		var id := StringName(plan.get(family, &""))
		if id not in [&"", &"standard", &"none"]:
			modifiers.append(id)
	modifiers.append_array(plan.triggers)
	archetype_executor.set_audio_metadata(rack.active, {"signature": plan.presentation_signature,
		"element_ids": plan.elements, "modifier_ids": modifiers})


static func primary_damage(weapon: WeaponDef) -> float:
	if weapon.pattern != null and weapon.pattern.bullet != null:
		return weapon.pattern.bullet.damage
	return weapon.damage


func note_native_primary(weapon: WeaponDef, multiplier: float = 1.0) -> void:
	if rack == null or rack.current().archetype_id == &"":
		return
	var energy := weapon.kind in [WeaponDef.Kind.PROJECTILE, WeaponDef.Kind.RAIL]
	archetype_executor.note_primary_fire(primary_damage(weapon) * multiplier, energy)


func family_plan_input() -> Dictionary:
	return rack.current().family_plan_input() if rack != null else {}


func cache_family_plan(plan: Dictionary) -> void:
	if rack != null:
		rack.current().cache_family_plan(plan)


func cached_family_plan() -> Dictionary:
	return rack.current().cached_family_plan() if rack != null else {}


func active_build_revision() -> int:
	return rack.current().revision if rack != null else 0


func retire_archetype_cause(cause: Dictionary, reason: StringName) -> void:
	if not cause.is_empty():
		archetype_executor.retire_cause(int(cause.get("cause_id", 0)), reason)


func on_archetype_projectile_hit(cause: Dictionary, hitbox: Hitbox, at: Vector2,
		world: WorldContext, overdrive_active: bool) -> Dictionary:
	return archetype_executor.note_projectile_contact(cause, hitbox, at,
		world.rules, overdrive_active)


func weapon_cause(weapon: WeaponDef) -> Dictionary:
	var launch := WeaponContactFacts.launch(archetype_executor, weapon)
	var plan := weave_view.resolved_plan(weave)
	if not launch.is_empty() or not plan.triggers.is_empty() or plan.transformation == &"excess_to_delayed":
		launch.ordinary = true
		launch.plan = plan
	return launch


func apply_weapon_damage(world: WorldContext, hitbox: Hitbox, amount: float,
		at: Vector2, cause: Dictionary) -> void:
	WeaponContactFacts.apply(archetype_executor, world, hitbox, amount, at, cause, weave_sim)


## Fusion payloads ride on the gun in hand. They must not leave the player
## holding a missing def, a projectile with no damaging bullet, or a beam,
## rail, chain, missile or ripple whose own damage cannot hurt anything.
func _gun_that_fires(w: WeaponDef) -> WeaponDef:
	if _deals_damage(w):
		return w
	return WeaponLibrary.get_weapon(&"shot")


static func _deals_damage(w: WeaponDef) -> bool:
	if w == null:
		return false
	if w.kind == WeaponDef.Kind.PROJECTILE:
		return w.pattern != null and w.pattern.bullet != null and w.pattern.bullet.damage > 0.0
	return w.damage > 0.0


func missile_weapon(bar: PowerBar) -> WeaponDef:
	if rack != null and rack.current().secondary_id != &"":
		return WeaponLibrary.get_weapon(rack.current().secondary_id)
	if bar.level(&"missile") <= 0:
		return null
	return WeaponLibrary.get_weapon(StringName(bar.rules.s("missile_weapon")))


func update(dt: float, world: WorldContext, firing: bool, origins: Array[Vector2], bar: PowerBar,
		option_fire_angles: Array[float] = [], charge_held: bool = false,
		auto_fire: bool = true, autopilot: bool = false) -> void:
	if rack != null and horizontal_archetype != null and archetype_executor.space != horizontal_archetype:
		archetype_executor.bind_space(horizontal_archetype)
	for id in _cooldowns:
		_cooldowns[id] = float(_cooldowns[id]) - dt
	_tick_spin_up(dt, firing, world)
	if rack == null or rack.current().archetype_id == &"":
		_tick_ripples(dt, world)
	var main := main_weapon(bar)
	fusion_view.update(fusion, payloads, world, main, missile_weapon(bar), get_parent() as Node2D)
	if rack != null and fusion.revision != _rack_revision:
		_rack_revision = fusion.revision
		rack.current().note_bar(bar)
	weave_view.update(self, world)
	# Fusion may change the stack on this very tick. Publish the same resolved
	# plan as launch before the executor emits the first build or attack fact.
	if rack != null and horizontal_archetype != null:
		sync_identity_audio(weave)
		archetype_executor.begin_tick(dt, rack.active)
	if rack != null and rack.current().archetype_id != &"":
		_tick_ripples(dt, world)
	var gun := _gun_that_fires(main)
	if gun != null and has_archetype_main():
		archetype_executor.set_fire_damage(primary_damage(gun))
	payloads.tick(dt, world)
	var dedicated := _intent_charge if _intent_context else charge_held
	var auto_mode := _intent_auto_fire if _intent_context else auto_fire
	var bot := _intent_autopilot if _intent_context else autopilot
	_intent_context = false
	var stages := charge_wiring.stages_for(gun)
	var staged_weapon := not bot and stages != null and gun.kind != WeaponDef.Kind.BEAM
	var legacy_charge := gun != null and _supports_charge(gun) and not staged_weapon \
		and not has_archetype_main()
	if _charging and (gun == null or not legacy_charge or gun.id != _charge_weapon):
		_cancel_charge()
	var next_id := gun.id if gun != null else &""
	if _staged_weapon_id != next_id and charge_wiring.model.is_charging():
		cancel_charge(&"weapon")
	_staged_weapon_id = next_id
	var staged := tick_charge_input(charge_wiring, dt, firing, dedicated, auto_mode, bot,
		stages if staged_weapon else null)
	_release_staged(staged, gun, staged_weapon, world, origins, option_fire_angles)
	var beam_active := false
	var heat_ok := _heat_allows(world)
	if firing and gun != null:
		if has_archetype_main():
			if heat_ok and _ready_to_fire(gun, world):
				shots_fired += 1
				archetype_executor.fire_main()
				EventBus.player_fired.emit(gun.id, origins[0])
		elif gun.kind == WeaponDef.Kind.BEAM:
			if heat_ok:
				beam_active = true
				_tick_beam(dt, world, gun, _origins_for(gun, origins))
		elif legacy_charge:
			_tick_charge(dt, gun, _origins_for(gun, origins))
		elif not staged_weapon or auto_mode:
			if heat_ok and _ready_to_fire(gun, world):
				_fire(gun, world, _origins_for(gun, origins), 1.0, 1, 0.0, option_fire_angles)
		var missile := missile_weapon(bar)
		if missile and heat_ok and _ready_to_fire(missile, world):
			_fire(missile, world, [origins[0]])
	elif _charging:
		_release_charge(gun, world, _origins_for(gun, origins), option_fire_angles)
	if not beam_active:
		stop_beams()
	if missiles:
		missiles.tick(dt, world)
	_tick_accent(dt, firing, gun, origins, staged_weapon or has_archetype_main())
	if rack != null and horizontal_archetype != null:
		archetype_executor.end_tick()
	payloads.flush(world)


func _release_staged(payload: Dictionary, gun: WeaponDef, staged_weapon: bool,
		world: WorldContext, origins: Array[Vector2], option_fire_angles: Array[float]) -> void:
	if not bool(payload.get("fire", false)):
		return
	last_staged_payload = payload
	staged_releases += 1
	if archetype_executor.consumes_charge() or staged_weapon:
		var allowed := bool(_staged_heat_spend.call(payload, world.time)) \
			if _staged_heat_spend.is_valid() else _heat_allows(world)
		if archetype_executor.release_charge(payload, allowed) or not allowed:
			return
		WeaponSystemFire.fire_staged(self, gun, world, origins, payload, option_fire_angles)
		note_native_primary(gun, float(payload.get("damage_mult", 1.0)))
	elif _charge_volley_adapter.is_valid():
		var allowed := _heat_allows(world)
		_charge_volley_adapter.call(payload, origins[0], world.time)
		archetype_executor.release_charge(payload, allowed)
	else:
		var allowed := gun != null and _heat_allows(world)
		archetype_executor.release_charge(payload, allowed)
		if allowed:
			WeaponSystemFire.fire_staged(self, gun, world, origins, payload, option_fire_angles)


func stop_beams() -> void:
	for h in _beam_handles:
		VFX.stop(h)
	_beam_handles.clear()
	_beam_weapon = &""


func _origins_for(w: WeaponDef, origins: Array[Vector2]) -> Array[Vector2]:
	if w.options_fire:
		return origins
	return [origins[0]]


## Sustained-fire ramp: grows while the trigger is held, forgiving short gaps,
## and falls back to zero after SPIN_UP_RELEASE_RESET seconds of release.
func _tick_spin_up(dt: float, firing: bool, world: WorldContext) -> void:
	var max_spin := world.rules.f("spin_up_max")
	if max_spin <= 0.0:
		_spin_up = 0.0
		_fire_release = 0.0
		return
	if firing:
		_fire_release = 0.0
		_spin_up = minf(_spin_up + dt, maxf(0.0, world.rules.f("spin_up_time")))
		return
	_fire_release += dt
	if _fire_release > SPIN_UP_RELEASE_RESET:
		_spin_up = 0.0


## Cooldown multiplier from sustained fire: 1.0 at rest, 1/(1+spin_up_max) at
## full ramp. Exactly 1.0 (classic) when spin_up_max is zero.
func _cooldown_scale(world: WorldContext) -> float:
	var max_spin := world.rules.f("spin_up_max")
	if max_spin <= 0.0:
		return 1.0
	var span := world.rules.f("spin_up_time")
	var t := 1.0 if span <= 0.0 else clampf(_spin_up / span, 0.0, 1.0)
	return 1.0 / (1.0 + max_spin * t)


func _heat_allows(world: WorldContext) -> bool:
	if not heat_check.is_valid():
		return true
	return bool(heat_check.call(world.time))


func _ready_to_fire(w: WeaponDef, world: WorldContext) -> bool:
	if float(_cooldowns.get(w.id, 0.0)) > 0.0:
		return false
	var rate := world.rules.f("fire_rate_mult") * (fusion.fire_rate_mult() if w.id == fusion.primary else 1.0)
	var cooldown := w.cooldown / maxf(0.1, rate)
	_cooldowns[w.id] = cooldown * _cooldown_scale(world)
	return true


func _fire(w: WeaponDef, world: WorldContext, origins: Array[Vector2],
		damage_scale: float = 1.0, volleys: int = 1, spin_step: float = 0.0,
		option_fire_angles: Array[float] = []) -> void:
	var count := world.bullets.count(BulletField.Team.PLAYER) if world.bullets != null else 0
	WeaponSystemFire.fire(self, w, world, origins, damage_scale, volleys, spin_step,
		option_fire_angles)
	if w.kind != WeaponDef.Kind.MISSILE and (w.kind != WeaponDef.Kind.PROJECTILE \
			or (world.bullets != null and world.bullets.count(BulletField.Team.PLAYER) > count)):
		note_native_primary(w, damage_scale)


# --- Charge ----------------------------------------------------------------

func _supports_charge(w: WeaponDef) -> bool:
	return w.charge_time > 0.0 and w.kind != WeaponDef.Kind.BEAM


func _tick_charge(dt: float, w: WeaponDef, origins: Array[Vector2]) -> void:
	if not _charging or _charge_weapon != w.id:
		_cancel_charge()
		_charging = true
		_charge_weapon = w.id
		if w.charge_vfx != &"":
			_charge_handle = VFX.play(w.charge_vfx, origins[0])
	_charge = minf(_charge + dt, w.charge_time)
	var scale := ChargeShotModel.MAX_CHARGE_S / maxf(w.charge_time, 0.0001)
	charge_model.hold(dt * scale)
	if _charge_handle > 0:
		VFX.set_param(_charge_handle, &"position", origins[0])


func _release_charge(w: WeaponDef, world: WorldContext, origins: Array[Vector2],
		option_fire_angles: Array[float] = []) -> void:
	var full := w != null and _charge >= w.charge_time - CHARGE_EPSILON
	if full and charge_model.is_charging():
		last_charge_payload = charge_model.release()
	else:
		charge_model.cancel()
	_cancel_charge()
	if full and w != null and _heat_allows(world):
		_fire(w, world, origins, w.charge_damage_mult, maxi(1, w.charge_pattern_mult), w.charge_spread_deg,
			option_fire_angles)


func _cancel_charge() -> void:
	if _charge_handle > 0:
		VFX.stop(_charge_handle)
	_charge_handle = 0
	_charging = false
	_charge = 0.0
	_charge_weapon = &""
	charge_model.cancel()


## A full accent orb on a normal gun. Releasing it never increments shots_fired.
func _tick_accent(dt: float, firing: bool, w: WeaponDef, origins: Array[Vector2],
		staged_weapon: bool = false) -> void:
	if staged_weapon or w == null or w.kind == WeaponDef.Kind.BEAM or _supports_charge(w) or not firing:
		_drop_accent()
		return
	accent_model.hold(dt)
	if origins.is_empty():
		return
	if _accent_handle <= 0:
		_accent_handle = VFX.play(&"ripple_charge", origins[0])
	else:
		VFX.set_param(_accent_handle, &"position", origins[0])
	if accent_model.is_charged():
		last_accent_payload = accent_model.release()
		accent_releases += 1
		if _accent_handle > 0:
			VFX.stop(_accent_handle)
		_accent_handle = 0


func _drop_accent() -> void:
	if accent_model.is_charging():
		accent_model.cancel()
	if _accent_handle > 0:
		VFX.stop(_accent_handle)
	_accent_handle = 0


# --- Ripple ----------------------------------------------------------------

func _tick_ripples(dt: float, world: WorldContext) -> void:
	if ripples.is_empty():
		return
	var alive: Array[RippleRing] = []
	for ring in ripples:
		ring.age += dt
		ring.position += Vector2.RIGHT * ring.speed * dt
		var travelled := ring.position.distance_to(ring.origin)
		ring.radius = ring.start_radius + ring.growth * travelled
		if ring.vfx_handle > 0:
			VFX.set_param(ring.vfx_handle, &"position", ring.position)
		_damage_ripple(ring, world)
		if ring.age < ring.lifetime and world.on_screen(ring.position):
			alive.append(ring)
	ripples = alive


func _damage_ripple(ring: RippleRing, world: WorldContext) -> void:
	if world.combat == null:
		return
	for hit in world.combat.overlap_circle(ring.position, ring.radius, CombatSpace.Layer.ENEMY_HURT):
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb == null or not hb.is_damageable():
			continue
		var e := hb.entity()
		if e == null:
			continue
		var key := e.serial
		if ring.hit.has(key):
			continue
		ring.hit[key] = true
		var at := hb.global_position
		apply_weapon_damage(world, hb, ring.damage * world.rules.f("damage_mult") * hb.damage_mult,
			at, ring.cause)
		hits_landed += 1
		payloads.report(hb, at, ring.damage, &"wave")
		if ring.impact_vfx != &"":
			VFX.play(ring.impact_vfx, at)


# --- Beam ------------------------------------------------------------------

func _tick_beam(dt: float, world: WorldContext, w: WeaponDef, origins: Array[Vector2]) -> void:
	WeaponSystemFire.tick_beam(self, dt, world, w, origins)


# --- Fusion ----------------------------------------------------------------

## GameWorld resolves player-bullet hits and reports them here.
func on_projectile_hit(hb: Hitbox, at: Vector2, damage: float) -> void:
	payloads.report(hb, at, damage, FusionCore.essence_of(fusion.primary))


## An elite's Essence Orb was collected: its essence goes straight into the
## core. FusionPresenter picks the change up on the next update.
func infuse(essence_id: StringName) -> void:
	fusion.infuse(essence_id)
	if rack != null:
		rack.note_fusion(fusion)


func _on_missile_hit(hb: Hitbox, at: Vector2, damage: float, essence: StringName) -> void:
	payloads.report(hb, at, damage, essence)


## The core empties with the power bar unless keep_power_on_death holds.
func on_power_lost(rules: RuleSet) -> void:
	cancel_charge(&"death")
	if rules != null and rules.b("keep_power_on_death"):
		return
	fusion.clear()
	if rack != null:
		rack.note_fusion(fusion)
	payloads.clear()
	weave_sim.reset()
	weave_view.on_power_lost(false)


func _exit_tree() -> void:
	charge_wiring.cancel(&"exit")
	_cancel_charge()
	_drop_accent()
	archetype_executor.close(&"exit")
	stop_beams()
	fusion_view.stop()
	payloads.clear()
