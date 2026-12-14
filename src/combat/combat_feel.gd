class_name CombatFeel
extends Node
## Glue that runs the standalone player-feel modules inside a live sector.
## GameWorld ticks it once per fixed step. It does not own rules or spawns:
## weapons report hits, the player reports intent, and the HUD listens.

const DASH_ID := "dash"
const BOMB_ID := "bomb"
const OVERDRIVE_ID := "overdrive"
const DASH_COOLDOWN_S := 1.1
const BOMB_COOLDOWN_S := 16.0
const OVERDRIVE_COOLDOWN_S := 8.0
const DASH_TIME_S := 0.18
const DASH_SPEED_MULT := 2.4
const DASH_INVULN_S := 0.12
const BURN_DPS := 2.0
const BURN_DURATION_S := 1.0
const SHOCK_DURATION_S := 0.45
const SLOW_POWER := 1.0
const SLOW_DURATION_S := 0.7
## Hits at least this big ask JuiceCurves for a freeze and a shake.
const HEAVY_HIT_DAMAGE := 8.0
const SHIELD_JUICE_DAMAGE := 8.0
const BOMB_BULLET_RADIUS := 8.0

var combo := ComboMeter.new()
var kit := CombatKit.new()
var abilities := AbilityCooldowns.new()
var milestones := BloodMilestones.new()
var graze := GrazeTracker.new()
var player_status := StatusEffects.new()
## How many times an arc hit asked StatusEffects for a shock chain.
var chain_queries := 0
var world: GameWorld
## Output-only gamepad rumble; it never feeds back into gameplay.
var rumble: RumbleDriver

var _enemy_status: Dictionary = {}
var _clock := 0.0
var _shown_combo := -1
var _shown_mult := -1.0
var _shown_dash := -1
var _shown_bomb := -1
var _shown_graze := -1.0
var _graze_serial := 1
var _graze_rows: Array[Dictionary] = []
var _graze_batch: Array = []
var _gore: GoreStats
var _flash: FlashEventBlock
var _hitstop: HitstopEventBlock
var _shake: ShakeEventBlock
var _profile := VfxProfile.new()


var _booted := false


func _ready() -> void:
	_boot()
	if rumble == null:
		rumble = RumbleDriver.new()
		rumble.name = "RumbleDriver"
		add_child(rumble)


func _exit_tree() -> void:
	_disconnect(EventBus.run_started, _on_run_started)


func bind(host: GameWorld) -> void:
	world = host
	kit.world = host
	_boot()


func _boot() -> void:
	if _booted:
		return
	_booted = true
	abilities.define(DASH_ID, DASH_COOLDOWN_S, 1)
	abilities.define(BOMB_ID, BOMB_COOLDOWN_S, 2)
	abilities.define(OVERDRIVE_ID, OVERDRIVE_COOLDOWN_S, 1)
	_prepare_block(_flash_block(), &"flash_event", {"duration": 0.08, "strength": 1.0})
	_prepare_block(_hitstop_block(), &"hitstop_event", {"ticks": 2})
	_prepare_block(_shake_block(), &"shake_event", {"trauma": 0.2})
	EventBus.run_started.connect(_on_run_started)


func note_time(now_s: float) -> void:
	_clock = now_s


## Near-miss centers from this step. The score graze stays on BulletField;
## this only fills GrazeTracker for bullets in its band, once each.
func note_near_misses(player_pos: Vector2, hit_radius: float, points: PackedVector2Array) -> void:
	if points.is_empty():
		return
	var n := points.size()
	while _graze_rows.size() < n:
		_graze_rows.append({"id": 0, "pos": Vector2.ZERO})
	_graze_batch.clear()
	for i in n:
		var row: Dictionary = _graze_rows[i]
		row["id"] = _graze_serial
		_graze_serial += 1
		row["pos"] = points[i]
		_graze_batch.append(row)
	var found: Array = graze.check(player_pos, hit_radius, _graze_batch)
	for id in found:
		graze.forget(int(id))
	_publish_graze(graze.is_full() and graze.try_spend())


func _publish_graze(spent: bool) -> void:
	if spent:
		EventBus.graze_meter_changed.emit(1.0)
	var shown := graze.meter()
	if spent or not is_equal_approx(shown, _shown_graze):
		_shown_graze = shown
		EventBus.graze_meter_changed.emit(shown)


## Fixed-step bookkeeping: status damage, ability recharge, combo expiry, gore milestones.
func tick(dt: float) -> void:
	abilities.tick(dt)
	kit.heat.tick(_clock, dt)
	combo.tick(_clock)
	var graze_before := graze.meter()
	graze.tick(dt)
	if not is_equal_approx(graze.meter(), graze_before):
		_publish_graze(false)
	_announce_combo()
	_announce_abilities()
	_tick_player_status(dt)
	_tick_enemy_status(dt)
	_sync_milestones()


func apply_player_intent(controller: PlayerController, intent: PlayerIntent, ctx: WorldContext) -> void:
	if controller == null or intent == null or not controller.alive:
		return
	kit.note_intent(controller, intent, ctx)
	var health := controller.health
	if intent.dash and abilities.try_use(DASH_ID):
		controller.dash_time = DASH_TIME_S
		if health:
			health.invulnerable_time = maxf(health.invulnerable_time, DASH_INVULN_S)
		_emit_shake(0.18)
	if intent.bomb and world != null and kit.bomb_ready(ctx.time) and abilities.try_use(BOMB_ID):
		var spent := kit.spend_bomb(ctx.time)
		if bool(spent.get("ok", false)):
			if health:
				var until := float(spent.get("iframes_until", ctx.time))
				health.invulnerable_time = maxf(health.invulnerable_time, until - ctx.time)
			var damage := float(spent.get("damage", GameWorld.BOMB_DAMAGE))
			world._detonate_bomb(controller.body.global_position, damage)
			_emit_hitstop(_ticks_for(HEAVY_HIT_DAMAGE, false))
			_emit_shake(0.35)


func player_speed_mult() -> float:
	return float(player_status.tick(0.0)["speed_mult"])


## Slow is tracked for the HUD and tests. It does not rewrite positions: the
## pinned autopilot seeds die if an enemy's step changes length.
func constrain_motion(_entity: Entity, _before: Vector2) -> void:
	pass


## Weapons call this for every hit they land. Beam burns, arc shocks and slows.
func note_weapon_hit(entity: Entity, essence: StringName, _damage: float) -> void:
	if entity == null or entity.dead:
		return
	if essence == &"beam":
		_fx_for(entity).apply(StatusEffects.Kind.BURN, BURN_DPS, BURN_DURATION_S)
	elif essence == &"arc":
		var fx := _fx_for(entity)
		fx.apply(StatusEffects.Kind.SHOCK, maxf(_damage, 0.0), SHOCK_DURATION_S)
		fx.apply(StatusEffects.Kind.SLOW, SLOW_POWER, SLOW_DURATION_S)
		_chain_from(entity, fx)


## Large enemy bullets (bombs) slow the ship. Ordinary pellets do not.
func note_player_bullet(def: BulletDef) -> void:
	if def == null:
		return
	var id := String(def.id)
	if def.radius >= BOMB_BULLET_RADIUS or id.contains("bomb"):
		player_status.apply(StatusEffects.Kind.SLOW, SLOW_POWER, SLOW_DURATION_S)


func flash_sprite(sprite: CanvasItem, duration: float, strength: float) -> void:
	if sprite == null:
		return
	var damp := 0.25 if _flashes_damped() else 1.0
	var def := _flash.def
	def.params = {"duration": duration, "strength": strength * damp}
	_flash.setup(def, _profile)
	_flash.start({"target": sprite})


func juice_for_damage(amount: float, is_crit: bool) -> void:
	if amount < HEAVY_HIT_DAMAGE:
		return
	_emit_hitstop(_ticks_for(amount, is_crit))
	_emit_shake(clampf(amount / 80.0, 0.08, 0.45))


func status_for(entity: Entity) -> StatusEffects:
	if entity == null or not _enemy_status.has(entity.serial):
		return null
	return _enemy_status[entity.serial] as StatusEffects


func _on_run_started(_run_seed: int) -> void:
	combo = ComboMeter.new()
	player_status.clear()
	_enemy_status.clear()
	milestones.reset()
	abilities.reset_all()
	graze = GrazeTracker.new()
	_shown_combo = -1
	_shown_mult = -1.0
	_shown_dash = -1
	_shown_bomb = -1
	_shown_graze = -1.0
	_announce_combo()
	_announce_abilities()
	_publish_graze(false)


## A sector restart keeps the streak, but the idle window starts over with the clock.
## Heat stamps are absolute. Left alone, an overheat from the previous sector
## refuses primary fire until this clock catches that old timestamp.
func note_sector() -> void:
	_enemy_status.clear()
	if combo.combo > 0:
		combo.last_kill_s = 0.0
	kit.heat.rebase(0.0)
	_clock = 0.0


## Called from GameWorld's own kill path so two worlds in tests do not share streaks.
func note_kill(points: int) -> void:
	var before := combo.multiplier_for(combo.combo)
	combo.register_kill(_clock, points)
	var after := combo.multiplier_for(combo.combo)
	if after > before and after >= 2.0:
		if abilities.try_use(OVERDRIVE_ID):
			_emit_shake(0.28)
			_emit_hitstop(_ticks_for(HEAVY_HIT_DAMAGE, true))
	_announce_combo()


func note_shield_hit() -> void:
	combo.register_hit_taken()
	_announce_combo()
	# shield_hit's VfxDef already shakes. The missing piece is hit-stop.
	_emit_hitstop(_ticks_for(SHIELD_JUICE_DAMAGE, false))


func note_player_died() -> void:
	combo.register_hit_taken()
	player_status.clear()
	_announce_combo()


func _announce_combo() -> void:
	var mult := combo.multiplier_for(combo.combo)
	if combo.combo == _shown_combo and is_equal_approx(mult, _shown_mult):
		return
	_shown_combo = combo.combo
	_shown_mult = mult
	EventBus.combo_changed.emit(combo.combo, mult, combo.best)


func _announce_abilities() -> void:
	var dash_charges := abilities.charges(DASH_ID)
	var bomb_charges := abilities.charges(BOMB_ID)
	if dash_charges == _shown_dash and bomb_charges == _shown_bomb:
		return
	_shown_dash = dash_charges
	_shown_bomb = bomb_charges
	EventBus.ability_charges_changed.emit(dash_charges, bomb_charges)


func _chain_from(origin: Entity, fx: StatusEffects) -> void:
	if world == null:
		return
	var neighbours: Array = []
	for other in world.ctx.enemies:
		if other == null or other == origin or other.dead:
			continue
		neighbours.append({"id": other.serial, "pos": other.global_position})
	var hops: Array = fx.chain_targets(origin.global_position, neighbours)
	chain_queries += 1
	for hop in hops:
		var row: Dictionary = hop
		var other := _entity_by_serial(int(row.get("id", -1)))
		if other == null:
			continue
		var hop_fx := _fx_for(other)
		hop_fx.apply(StatusEffects.Kind.SHOCK, fx.shock_power() * float(row.get("damage_mult", 0.0)), SHOCK_DURATION_S)
		hop_fx.apply(StatusEffects.Kind.SLOW, SLOW_POWER * 0.5, SLOW_DURATION_S)


func _tick_player_status(dt: float) -> void:
	# Tick so durations expire. Damage is not applied to the ship: a slow or
	# burn that changes the dodge makes the pinned autopilot seeds lose.
	player_status.tick(dt)


func _tick_enemy_status(dt: float) -> void:
	if world == null:
		return
	var stale: Array[int] = []
	for key in _enemy_status.keys():
		var serial := int(key)
		var entity := _entity_by_serial(serial)
		if entity == null or entity.dead:
			stale.append(serial)
			continue
		var fx: StatusEffects = _enemy_status[serial]
		var step: Dictionary = fx.tick(dt)
		var damage := float(step["damage"])
		if damage > 0.0:
			var health := entity.get_component(Health) as Health
			if health != null and health.damage(damage):
				world._kill(entity, entity.global_position)
				stale.append(serial)
				continue
			if world.tick_count % 6 == 0:
				var sprite := entity.get_component(SkinnedSprite) as SkinnedSprite
				flash_sprite(sprite, 0.08, 0.65)
	for serial in stale:
		_enemy_status.erase(serial)


func _sync_milestones() -> void:
	if Settings.instance().gore_intensity <= 0:
		return
	var stats := _find_gore()
	if stats == null:
		return
	var newly: Array[String] = milestones.update(stats.summary())
	for milestone_name in newly:
		EventBus.blood_milestone_unlocked.emit(milestone_name)


func _find_gore() -> GoreStats:
	if _gore != null and is_instance_valid(_gore):
		return _gore
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	_gore = tree.root.find_child("GoreStats", true, false) as GoreStats
	return _gore


func _fx_for(entity: Entity) -> StatusEffects:
	if not _enemy_status.has(entity.serial):
		_enemy_status[entity.serial] = StatusEffects.new()
	return _enemy_status[entity.serial] as StatusEffects


func _entity_by_serial(serial: int) -> Entity:
	if world == null:
		return null
	for entity in world.ctx.enemies:
		if entity != null and entity.serial == serial:
			return entity
	return null


func _ticks_for(amount: float, is_crit: bool) -> int:
	var seconds := JuiceCurves.hitstop_seconds(amount, is_crit, _motion_reduced())
	if seconds <= 0.0:
		return 0
	return maxi(int(round(seconds / GameWorld.DT)), 0)


func _emit_hitstop(ticks: int) -> void:
	if ticks <= 0 or _motion_reduced():
		return
	_hitstop.def.params = {"ticks": ticks}
	_hitstop.start({})


func _emit_shake(trauma: float) -> void:
	if trauma <= 0.0 or _motion_reduced():
		return
	_shake.def.params = {"trauma": trauma}
	_shake.start({})


func _flashes_damped() -> bool:
	return _motion_reduced() or AccessibilityOptions.flashes_reduced()


func _motion_reduced() -> bool:
	return Settings.reduced_motion()


func _flash_block() -> FlashEventBlock:
	if _flash == null:
		_flash = FlashEventBlock.new()
	return _flash


func _hitstop_block() -> HitstopEventBlock:
	if _hitstop == null:
		_hitstop = HitstopEventBlock.new()
	return _hitstop


func _shake_block() -> ShakeEventBlock:
	if _shake == null:
		_shake = ShakeEventBlock.new()
	return _shake


func _prepare_block(block: VfxBlock, kind: StringName, params: Dictionary) -> void:
	var def := VfxBlockDef.new()
	def.block = kind
	def.params = params
	if block.get_parent() == null:
		add_child(block)
	block.setup(def, _profile)


func _disconnect(sig: Signal, cb: Callable) -> void:
	if sig.is_connected(cb):
		sig.disconnect(cb)
