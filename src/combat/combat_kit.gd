class_name CombatKit
extends RefCounted
## Live wiring for the combat rule modules. GameWorld and CombatFeel own one
## kit per run. The main gun keeps its cooldown so pinned autopilot seeds keep
## their kill order; heat only locks that gun after a charge volley or a
## lock-on release has overheated it.

const PLAYER_SHOT: BulletDef = preload("res://data/bullets/player_shot.tres")
const PARRY_REACH := 48.0
const SHOT_SPEED := 980.0
const CHARGE_SHOTS := 3
const CHARGE_SPREAD := 0.12
const RETICLE_SIZE := Vector2(380, 150)
const CANCEL_VFX := &"bullet_cancel"

var world: GameWorld
var parry := ParryWindow.new()
var bombs := BombRules.new()
var hold := HoldAction.new()
var lock := LockOnModel.new()
var heat := HeatGauge.new()
var reflect_chain := ReflectChain.new()

var cancel_vfx := 0
var charge_shots := 0
var charge_bullets := 0
var lock_shots := 0
var last_cancel: Dictionary = {}
var last_parry: Dictionary = {}
var last_reflect: Dictionary = {}
## Direct authoritative removal fact for the active mechanic adapter.
var reflection_reported: Callable = Callable()
var last_charge_payload: Dictionary = {}
var last_charge_cancel: Dictionary = {}
var charge_heat_calls := 0
var staged_heat_calls := 0

var _lock_held := false
## Absolute time the current parry press stays open. Negative means idle, so
## the bullet field is not scanned on frames with no press.
var _parry_until := -1.0
## Scaled return-shot defs keyed by damage percent, cached so perfect
## reflects reuse one BulletDef per multiplier instead of duplicating per shot.
var _scaled_shots: Dictionary = {}


func _init() -> void:
	# Ability charges stay the stock the HUD shows. BombRules still owns the
	# active window, the iframe deadline and the screen-clear payload.
	bombs.configure(2, 2)
	heat.configure(HeatGauge.DEFAULT_HEAT_PER_SHOT, HeatGauge.DEFAULT_COOL_PER_S,
			HeatGauge.DEFAULT_OVERHEAT_LOCKOUT_S)


## True while the primary gun may fire. Overheat comes from charge and lock
## volleys; a cool gauge always allows the stream.
func primary_allowed(now_s: float) -> bool:
	return not heat.is_overheated(now_s)


func bomb_ready(now_s: float) -> bool:
	return not bombs.is_active(now_s)


## Spends one bomb. Tops up from the ability charge when the rule stock is
## empty so a recharged ability can still detonate, while the active window
## still refuses a second bomb.
func spend_bomb(now_s: float) -> Dictionary:
	if bombs.is_active(now_s):
		return bombs.use(now_s)
	if bombs.stock() <= 0:
		bombs.add(1)
	return bombs.use(now_s)


func try_auto_bomb(now_s: float) -> bool:
	return bombs.on_lethal_hit(now_s)


func note_intent(controller: PlayerController, intent: PlayerIntent, ctx: WorldContext) -> void:
	if intent.parry and parry.press(ctx.time):
		_parry_until = ctx.time + ParryWindow.WINDOW_S
	_tick_lock(controller, intent.lock_on, ctx)
	if controller.weapons != null:
		controller.weapons.note_charge_intent(intent.charge,
			ChargeWiring.intent_auto_fire(controller.intent_source), controller.intent_source is Autopilot,
			Callable(self, "_spawn_charge_payload"), Callable(self, "try_staged_heat"))
	else:
		_tick_charge(controller, intent.charge, ctx)


func cancel_charge(reason: StringName) -> Dictionary:
	hold = HoldAction.new()
	if world != null and world.controller != null and world.controller.weapons != null:
		last_charge_cancel = world.controller.weapons.cancel_charge(reason)
	else:
		last_charge_cancel = {
			"type": &"charge_cancelled",
			"cancelled": false,
			"reason": reason,
			"stage": 0,
		}
	return last_charge_cancel


func try_staged_heat(payload: Dictionary, now_s: float) -> bool:
	var cost := maxf(0.0, float(payload.get("heat_cost", 0.0)))
	if cost <= 0.0:
		return primary_allowed(now_s)
	var normal_cost := heat.heat_per_shot
	heat.heat_per_shot = cost
	var allowed := heat.try_fire(now_s)
	heat.heat_per_shot = normal_cost
	staged_heat_calls += 1
	return allowed


## Cancels the closest enemy bullet inside the parry reach when a press is
## open. A miss leaves the bullet for the normal hit path.
func resolve_parry(origin: Vector2) -> bool:
	if world == null or _parry_until < 0.0:
		return false
	var now := world.ctx.time
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	var best := -1
	var best_d := PARRY_REACH * PARRY_REACH
	for i in pool.count:
		var dist := pool.pos[i].distance_squared_to(origin)
		if dist <= best_d and ProjectileClass.can_cancel(world.bullets.get_def(pool.def_index[i]).interaction):
			best_d = dist
			best = i
	if best < 0:
		if now > _parry_until:
			parry.can_press(now)
			reflect_chain.note_miss()
			_parry_until = -1.0
		return false
	var def := world.bullets.get_def(int(pool.def_index[best]))
	var kind := String(def.id)
	var pos := pool.pos[best]
	var vel := pool.vel[best]
	var result := parry.try_parry(now, kind, def.interaction)
	last_parry = result
	if not bool(result.get("ok", false)):
		reflect_chain.note_miss()
		if now > _parry_until:
			_parry_until = -1.0
		return false
	_parry_until = -1.0
	var reflected := bool(result.get("reflected", false))
	var perfect := bool(result.get("perfect", false))
	var fact := {
		"id": pool.serial[best], "pos": pos, "vel": vel,
		"interaction": def.interaction, "radius": def.radius, "hostile": true,
		"perfect": perfect, "tick": world.ctx.tick,
		"source_id": world.player.get_instance_id(),
	}
	pool.remove(best, &"parry")
	var banked := false
	if reflected:
		last_parry["projectile"] = fact.duplicate(true)
		if perfect and world.controller != null:
			var system := world.controller.weapons
			banked = system.weave_sim.charge.reflect(system.weave_view.resolved_plan(system.weave), fact)
		if not banked and reflection_reported.is_valid():
			reflection_reported.call(fact)
	_reward_parry(kind, pos, vel, reflected, perfect, banked)
	return true


## Samples cancel bursts through BulletCancelRules and plays one effect per
## spawn. Scoring stays with the caller so existing cancel points do not move.
func present_cancel(bullets: Array, reason: String, chain: int) -> Dictionary:
	var ruled := BulletCancelRules.cancel(bullets, reason, chain)
	last_cancel = ruled
	var spawns: Array = ruled.get("spawns", [])
	for pos_v in spawns:
		_play_cancel(pos_v as Vector2)
	return ruled


func enemy_bullets() -> Array:
	var out: Array = []
	if world == null:
		return out
	var pool := world.bullets.pools[BulletField.Team.ENEMY]
	for i in pool.count:
		var def := world.bullets.get_def(int(pool.def_index[i]))
		out.append({"kind": String(def.id), "pos": pool.pos[i], "interaction": def.interaction})
	return out


func reticle_for(origin: Vector2) -> Rect2:
	return Rect2(origin + Vector2(24, -RETICLE_SIZE.y * 0.5), RETICLE_SIZE)


func _tick_charge(controller: PlayerController, pressed: bool, ctx: WorldContext) -> void:
	if not hold.update(pressed, ctx.time):
		return
	_spawn_charge(controller, ctx.time)


func _spawn_charge(controller: PlayerController, now_s: float) -> void:
	if controller == null:
		return
	_spawn_charge_payload({"projectile_mult": CHARGE_SHOTS},
		controller.body.global_position + Vector2(26, 0), now_s)


func _spawn_charge_payload(payload: Dictionary, origin: Vector2, now_s: float) -> void:
	last_charge_payload = payload
	if world == null:
		return
	var count := maxi(0, int(payload.get("projectile_mult", CHARGE_SHOTS)))
	var spawned := 0
	for i in count:
		charge_heat_calls += 1
		if not heat.try_fire(now_s):
			break
		var spread := (float(i) - float(count - 1) * 0.5) * CHARGE_SPREAD
		var dir := Vector2.from_angle(spread)
		world.bullets.spawn(PLAYER_SHOT, origin, dir * SHOT_SPEED, BulletField.Team.PLAYER)
		spawned += 1
	charge_bullets += spawned
	if spawned > 0:
		charge_shots += 1


func _tick_lock(controller: PlayerController, held: bool, ctx: WorldContext) -> void:
	var living: Dictionary = {}
	for e in ctx.enemies:
		if not e.dead:
			living[e.serial] = e
	for row_v in lock.locked():
		var row: Dictionary = row_v
		var id: int = int(row.get("id", -1))
		if not living.has(id):
			lock.forget(id)
	if held:
		var targets: Array = []
		for e in ctx.enemies:
			if e.dead:
				continue
			targets.append({"id": e.serial, "pos": e.global_position})
		lock.hold(ctx.dt, reticle_for(controller.body.global_position), targets)
		_lock_held = true
	elif _lock_held:
		_lock_held = false
		_fire_locks(controller, ctx, living)


func _fire_locks(controller: PlayerController, ctx: WorldContext, living: Dictionary) -> void:
	if world == null:
		return
	var origin := controller.body.global_position + Vector2(26, 0)
	for shot_v in lock.release():
		var shot: Dictionary = shot_v
		var id: int = int(shot.get("target_id", -1))
		if not living.has(id):
			continue
		if not heat.try_fire(ctx.time):
			return
		var target: Entity = living[id] as Entity
		var aim := target.global_position - origin
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		world.bullets.spawn(PLAYER_SHOT, origin, aim.normalized() * SHOT_SPEED, BulletField.Team.PLAYER)
		lock_shots += 1


func _reward_parry(kind: String, pos: Vector2, vel: Vector2, reflected: bool,
		perfect: bool = false, banked: bool = false) -> void:
	var ruled := present_cancel([{"kind": kind, "pos": pos}], "parry", world.score.chain)
	var points := int(ruled.get("points", 0))
	if points <= 0:
		# Reflectable kinds such as laser are exempt from the cancel table, but
		# the parry already removed the bullet, so the timing reward still pays
		# and still plays a burst.
		points = int(BulletCancelRules.REASON_VALUES["parry"])
		_play_cancel(pos)
	world.score.score += points
	EventBus.score_changed.emit(world.score.score, points, world.score.multiplier(), world.score.chain)
	EventBus.bullets_cancelled.emit(pos, 1)
	if not reflected:
		return
	var payload := reflect_chain.note_reflect(world.ctx.time, perfect)
	last_reflect = payload
	_pay_reflect_bonus(int(payload.get("bonus_score", 0)))
	var hitstop := int(payload.get("hitstop_frames", 0))
	if hitstop > 0:
		EventBus.hitstop_requested.emit(hitstop)
	if banked:
		return
	var away := vel
	if away.length_squared() < 1.0:
		away = Vector2.LEFT
	var shot_def := _player_shot_for(float(payload.get("damage_mult", 1.0)))
	world.bullets.spawn(shot_def, pos, -away.normalized() * SHOT_SPEED, BulletField.Team.PLAYER)


func _pay_reflect_bonus(points: int) -> void:
	if points <= 0:
		return
	world.score.score += points
	EventBus.score_changed.emit(world.score.score, points, world.score.multiplier(), world.score.chain)


func _player_shot_for(damage_mult: float) -> BulletDef:
	if is_equal_approx(damage_mult, 1.0):
		return PLAYER_SHOT
	var key := int(round(damage_mult * 100.0))
	if not _scaled_shots.has(key):
		var def := PLAYER_SHOT.duplicate() as BulletDef
		def.damage = PLAYER_SHOT.damage * float(key) / 100.0
		_scaled_shots[key] = def
	return _scaled_shots[key] as BulletDef


func _play_cancel(at: Vector2) -> void:
	cancel_vfx += 1
	EventBus.vfx_requested.emit(CANCEL_VFX, at, 0.0)
	VFX.play(CANCEL_VFX, at)
