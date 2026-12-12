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

const BEAM_PROBE_OFFSETS: Array[float] = [-0.33, 0.0, 0.33]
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


var missiles: MissileSwarm
var shots_fired := 0
var hits_landed := 0
## Live rings, oldest first. Read by tests and the HUD; gameplay owns them.
var ripples: Array[RippleRing] = []
var fusion := FusionCore.new()
var payloads := FusionPayloads.new()
var fusion_view := FusionPresenter.new()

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


func setup(spawn_root: Node2D) -> void:
	missiles = MissileSwarm.new()
	missiles.name = "Missiles"
	missiles.hit_reported = _on_missile_hit
	spawn_root.add_child(missiles)


func main_weapon(bar: PowerBar) -> WeaponDef:
	return WeaponLibrary.get_weapon(bar.weapon_for_group(&"main", "shot_weapon"))


func missile_weapon(bar: PowerBar) -> WeaponDef:
	if bar.level(&"missile") <= 0:
		return null
	return WeaponLibrary.get_weapon(StringName(bar.rules.s("missile_weapon")))


func update(dt: float, world: WorldContext, firing: bool, origins: Array[Vector2], bar: PowerBar,
		option_fire_angles: Array[float] = []) -> void:
	for id in _cooldowns:
		_cooldowns[id] = float(_cooldowns[id]) - dt
	_tick_spin_up(dt, firing, world)
	_tick_ripples(dt, world)
	var main := main_weapon(bar)
	fusion_view.update(fusion, payloads, world, main, missile_weapon(bar), get_parent() as Node2D)
	payloads.tick(dt, world)
	if _charging and (main == null or not _supports_charge(main) or main.id != _charge_weapon):
		_cancel_charge()
	var beam_active := false
	if firing and main != null:
		if main.kind == WeaponDef.Kind.BEAM:
			beam_active = true
			_tick_beam(dt, world, main, _origins_for(main, origins))
		elif _supports_charge(main):
			_tick_charge(dt, main, _origins_for(main, origins))
		elif _ready_to_fire(main, world):
			_fire(main, world, _origins_for(main, origins), 1.0, 1, 0.0, option_fire_angles)
		var missile := missile_weapon(bar)
		if missile and _ready_to_fire(missile, world):
			_fire(missile, world, [origins[0]])
	elif _charging:
		_release_charge(main, world, _origins_for(main, origins), option_fire_angles)
	if not beam_active:
		stop_beams()
	if missiles:
		missiles.tick(dt, world)
	payloads.flush(world)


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
	shots_fired += 1
	match w.kind:
		WeaponDef.Kind.PROJECTILE:
			for i in origins.size():
				var o := origins[i]
				var heading := 0.0
				if i > 0 and i - 1 < option_fire_angles.size():
					heading = rad_to_deg(option_fire_angles[i - 1])
				for k in volleys:
					var spin := (float(k) - float(volleys - 1) * 0.5) * spin_step + heading
					PatternRunner.fire(w.pattern, world.bullets, BulletField.Team.PLAYER, o, o + Vector2.RIGHT * 100.0, spin)
		WeaponDef.Kind.RAIL:
			for o in origins:
				_fire_rail(w, world, o, damage_scale)
		WeaponDef.Kind.CHAIN:
			for o in origins:
				_fire_chain(w, world, o, damage_scale)
		WeaponDef.Kind.RIPPLE:
			for o in origins:
				_spawn_ripple(w, o, damage_scale)
		WeaponDef.Kind.MISSILE:
			var n := maxi(1, world.rules.i("missile_count"))
			for k in n:
				var spread := (k - (n - 1) * 0.5) * 0.35
				missiles.launch(w, origins[0] + Vector2(0, 10), Vector2.from_angle(0.6 + spread))
	if w.muzzle_vfx != &"":
		# The flash takes the recipe colour (lifted toward white, like the
		# tinted bullets) so the fused build reads at the muzzle too.
		var opts := {}
		if fusion.recipe != null and w.id == fusion.primary:
			opts = {"color": fusion.recipe.color.lerp(Color.WHITE, 0.4) * 1.15}
		VFX.play(w.muzzle_vfx, origins[0] + Vector2(18, 0), opts)
	if w.id == fusion.primary:
		fusion_view.accent(fusion, origins[0] + Vector2(18, 0))
	if w.sound != "":
		EventBus.sound_requested.emit(w.sound, 1.0)
	EventBus.player_fired.emit(w.id, origins[0])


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
	if _charge_handle > 0:
		VFX.set_param(_charge_handle, &"position", origins[0])


func _release_charge(w: WeaponDef, world: WorldContext, origins: Array[Vector2],
		option_fire_angles: Array[float] = []) -> void:
	var full := w != null and _charge >= w.charge_time - CHARGE_EPSILON
	_cancel_charge()
	if full and w != null:
		_fire(w, world, origins, w.charge_damage_mult, maxi(1, w.charge_pattern_mult), w.charge_spread_deg,
			option_fire_angles)


func _cancel_charge() -> void:
	if _charge_handle > 0:
		VFX.stop(_charge_handle)
	_charge_handle = 0
	_charging = false
	_charge = 0.0
	_charge_weapon = &""


# --- Ripple ----------------------------------------------------------------

func _spawn_ripple(w: WeaponDef, o: Vector2, damage_scale: float = 1.0) -> void:
	var ring := RippleRing.new()
	ring.origin = o
	ring.position = o
	ring.start_radius = w.ripple_start_radius
	ring.radius = ring.start_radius
	ring.speed = w.ripple_speed
	ring.growth = w.ripple_growth
	ring.lifetime = w.ripple_lifetime
	ring.damage = w.damage * damage_scale
	ring.impact_vfx = w.impact_vfx
	ripples.append(ring)
	if w.beam_vfx != &"":
		ring.vfx_handle = VFX.play(w.beam_vfx, o)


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
		world.damage(hb, ring.damage * world.rules.f("damage_mult") * hb.damage_mult, at)
		hits_landed += 1
		payloads.report(hb, at, ring.damage, &"wave")
		if ring.impact_vfx != &"":
			VFX.play(ring.impact_vfx, at)


# --- Beam ------------------------------------------------------------------

func _tick_beam(dt: float, world: WorldContext, w: WeaponDef, origins: Array[Vector2]) -> void:
	if _beam_weapon != w.id:
		stop_beams()
		_beam_weapon = w.id
	while _beam_handles.size() < origins.size():
		_beam_handles.append(VFX.play(w.beam_vfx, origins[_beam_handles.size()]))
	while _beam_handles.size() > origins.size():
		VFX.stop(_beam_handles.pop_back())
	var width := w.width * world.rules.f("laser_width_mult")
	_impact_timer -= dt
	var spark := _impact_timer <= 0.0
	if spark:
		_impact_timer = 0.06
	for i in origins.size():
		var o := origins[i]
		var hit := _beam_probe(world, o, w.max_range, width)
		var length: float = hit.get("distance", w.max_range)
		VFX.set_param(_beam_handles[i], &"position", o)
		VFX.set_param(_beam_handles[i], &"length", length)
		VFX.set_param(_beam_handles[i], &"width", width)
		if hit.has("hitbox"):
			var hb: Hitbox = hit.hitbox
			var at: Vector2 = o + Vector2(length, 0)
			if hb.is_damageable():
				world.damage(hb, w.damage * dt * world.rules.f("damage_mult") * hb.damage_mult, at)
				hits_landed += 1
				if spark:
					payloads.report(hb, at, w.damage * BEAM_PROC_SCALE, w.essence)
			if spark and w.impact_vfx != &"":
				VFX.play(w.impact_vfx if hb.is_damageable() else &"armor_spark", at, {"rotation": PI})
	if spark:
		EventBus.player_fired.emit(w.id, origins[0])


## Nearest hitbox crossed by any of three parallel rays across the beam.
func _beam_probe(world: WorldContext, o: Vector2, reach: float, width: float) -> Dictionary:
	var best := {}
	for k in BEAM_PROBE_OFFSETS:
		var from := o + Vector2(0, k * width)
		var hit := world.combat.raycast(from, from + Vector2(reach, 0), CombatSpace.Layer.ENEMY_HURT)
		if hit.is_empty():
			continue
		var d: float = hit.position.x - from.x
		if best.is_empty() or d < best.distance:
			var hb := instance_from_id(hit.collider_id) as Hitbox
			if hb:
				best = {"distance": maxf(d, 0.0), "hitbox": hb}
	return best


# --- Rail ------------------------------------------------------------------

func _fire_rail(w: WeaponDef, world: WorldContext, o: Vector2, damage_scale: float = 1.0) -> void:
	var to := o + Vector2(w.max_range, 0)
	var width := w.width * world.rules.f("laser_width_mult")
	var hit_entities := {}
	for hit in world.combat.overlap_segment(o, to, width, CombatSpace.Layer.ENEMY_HURT):
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb == null or not hb.is_damageable() or hit_entities.has(hb.entity()):
			continue
		hit_entities[hb.entity()] = true
		var at := Vector2(hb.global_position.x, o.y)
		world.damage(hb, w.damage * damage_scale * world.rules.f("damage_mult") * hb.damage_mult, at)
		hits_landed += 1
		payloads.report(hb, at, w.damage * damage_scale, w.essence)
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, at)
	VFX.play(w.beam_vfx, o, {"length": w.max_range, "target_pos": to})


# --- Chain lightning ----------------------------------------------------

func _fire_chain(w: WeaponDef, world: WorldContext, o: Vector2, damage_scale: float = 1.0) -> void:
	var points := PackedVector2Array([o])
	var visited := {}
	var from := o
	var reach := w.chain_range * 1.8
	for hop in w.chain_hops + 1:
		var next: Hitbox = null
		for hb in world.targets_near(from, reach):
			if visited.has(hb.entity()) or hb.global_position.x < o.x - 24.0:
				continue
			next = hb
			break
		if next == null:
			break
		visited[next.entity()] = true
		points.append(next.global_position)
		world.damage(next, w.damage * damage_scale * world.rules.f("damage_mult") * next.damage_mult, next.global_position)
		hits_landed += 1
		payloads.report(next, next.global_position, w.damage * damage_scale, w.essence)
		if w.impact_vfx != &"":
			VFX.play(w.impact_vfx, next.global_position)
		from = next.global_position
		reach = w.chain_range
	if points.size() == 1:
		points.append(o + Vector2(110, sin(world.tick * 0.7) * 30.0))
	_chain_seed += 1
	VFX.play(w.beam_vfx, o, {"points": points, "seed": _chain_seed})


# --- Fusion ----------------------------------------------------------------

## GameWorld resolves player-bullet hits and reports them here.
func on_projectile_hit(hb: Hitbox, at: Vector2, damage: float) -> void:
	payloads.report(hb, at, damage, FusionCore.essence_of(fusion.primary))


## An elite's Essence Orb was collected: its essence goes straight into the
## core. FusionPresenter picks the change up on the next update.
func infuse(essence_id: StringName) -> void:
	fusion.infuse(essence_id)


func _on_missile_hit(hb: Hitbox, at: Vector2, damage: float, essence: StringName) -> void:
	payloads.report(hb, at, damage, essence)


## The core empties with the power bar unless keep_power_on_death holds.
func on_power_lost(rules: RuleSet) -> void:
	if rules != null and rules.b("keep_power_on_death"):
		return
	fusion.clear()
	payloads.clear()


func _exit_tree() -> void:
	_cancel_charge()
	stop_beams()
	fusion_view.stop()
	payloads.clear()
