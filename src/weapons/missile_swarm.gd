class_name MissileSwarm
extends Node2D
## Pooled homing missiles. Each missile is a tiny Node2D (so VFX trails can
## attach to it) that steers toward the nearest damageable enemy, and
## explodes on contact through a CombatSpace overlap, splashing nearby
## hitboxes.
##
## The flight pattern is keyed by weapon id in PATTERNS: `down` (classic),
## `two_way` (mirrored pair), `photon` (slow and heavy, pierces one enemy)
## and `spread` (bursts into fragments on impact). A dedicated
## `missile_pattern` field on WeaponDef would be cleaner; see
## docs/progress/WPN-2.md.

class Missile:
	extends Node2D
	var weapon: WeaponDef
	var pattern: StringName = &"down"
	var velocity := Vector2.ZERO
	var life := 0.0
	var trail := 0
	var sprite: SkinnedSprite
	## Entities this missile already touched, keyed by Entity.serial.
	var hit: Dictionary = {}
	var pierced := false
	var fragment := false
	var damage_scale := 1.0
	var cause: Dictionary = {}


const POOL := 48
const PATTERN_DOWN := &"down"
const PATTERN_TWO_WAY := &"two_way"
const PATTERN_PHOTON := &"photon"
const PATTERN_SPREAD := &"spread"
## Weapon id -> missile flight pattern. WeaponDef has no pattern-string
## field yet, so the ids are the data hook for now.
const PATTERNS := {
	&"missile": PATTERN_DOWN,
	&"missile_two_way": PATTERN_TWO_WAY,
	&"missile_photon": PATTERN_PHOTON,
	&"missile_spread": PATTERN_SPREAD,
}
const FRAGMENT_COUNT := 6
const FRAGMENT_DAMAGE_SCALE := 0.4
const FRAGMENT_SPEED_SCALE := 0.8
## Fragments fly free for this long so they clear the parent's blast point.
const FRAGMENT_ARM_TIME := 0.08

var live: Array = []
## hit_reported(hitbox, at, damage, essence): lets WeaponSystem feed missile
## hits to the Fusion Core payloads. Unset in isolated tests.
var hit_reported: Callable
var damage_applier: Callable
var _idle: Array = []
var launched := 0
var explosions := 0
var fragments_spawned := 0


func _ready() -> void:
	z_index = 25
	for i in POOL:
		_idle.append(_make())


func _make() -> Missile:
	var m := Missile.new()
	m.sprite = SkinnedSprite.new()
	m.sprite.asset_key = "bullet_missile"
	m.sprite.size = Vector2(22, 10)
	m.add_child(m.sprite)
	m.visible = false
	add_child(m)
	return m


static func pattern_for(w: WeaponDef) -> StringName:
	if w == null:
		return PATTERN_DOWN
	return StringName(PATTERNS.get(w.id, PATTERN_DOWN))


func launch(w: WeaponDef, at: Vector2, dir: Vector2, cause: Dictionary = {}) -> void:
	var pattern := pattern_for(w)
	_spawn(w, at, dir, pattern, false, 1.0, cause)
	if pattern == PATTERN_TWO_WAY:
		_spawn(w, at, Vector2(dir.x, -dir.y), pattern, false, 1.0, cause)


func _spawn(w: WeaponDef, at: Vector2, dir: Vector2, pattern: StringName, fragment: bool,
		damage_scale: float, cause: Dictionary = {}) -> Missile:
	var m: Missile = _idle.pop_back() if not _idle.is_empty() else null
	if m == null:
		return null
	m.weapon = w
	m.pattern = pattern
	m.fragment = fragment
	m.damage_scale = damage_scale
	m.cause = cause
	m.hit.clear()
	m.pierced = false
	m.position = at
	var speed := w.missile_speed * (FRAGMENT_SPEED_SCALE if fragment else 0.6)
	m.velocity = dir.normalized() * speed
	m.life = 0.0
	m.rotation = m.velocity.angle()
	m.visible = true
	live.append(m)
	launched += 1
	if w.trail_vfx != &"":
		m.trail = VFX.attach(w.trail_vfx, m)
	return m


func tick(dt: float, world: WorldContext) -> void:
	var i := 0
	while i < live.size():
		var m: Missile = live[i]
		m.life += dt
		var speed := minf(m.weapon.missile_speed, m.velocity.length() + 900.0 * dt)
		var heading := m.velocity.angle() if m.velocity.length_squared() > 0.0001 else 0.0
		if m.fragment:
			m.velocity = Vector2.from_angle(heading) * speed
		else:
			# Same "first target ahead" pick as before. HomingSteer does the turn.
			var desired := Vector2.from_angle(heading)
			for t in world.targets_near(m.position, HomingSteer.ACQUIRE_RADIUS):
				if t.global_position.x > m.position.x - 40.0:
					desired = (t.global_position - m.position).normalized()
					break
			var aim: Array[Vector2] = [m.position + desired * 100.0]
			var boosted := Vector2.from_angle(heading) * speed
			m.velocity = HomingSteer.steer(m.position, boosted, aim, m.weapon.missile_turn, dt, speed)
		m.position += m.velocity * dt
		m.rotation = m.velocity.angle()
		if not (m.fragment and m.life < FRAGMENT_ARM_TIME):
			var hits := world.combat.overlap_circle(m.position, 6.0, CombatSpace.Layer.ENEMY_HURT, 8)
			if not hits.is_empty() and _try_impact(m, world, hits):
				live.remove_at(i)
				continue
		if m.life >= m.weapon.missile_lifetime or not world.on_screen(m.position, 60.0):
			_retire(m)
			live.remove_at(i)
			continue
		i += 1


## Applies contact damage. Returns true when the missile should be removed.
func _try_impact(m: Missile, world: WorldContext, hits: Array) -> bool:
	for hit in hits:
		var hb := instance_from_id(hit.collider_id) as Hitbox
		if hb == null or not hb.is_damageable():
			continue
		var e := hb.entity()
		if e == null or m.hit.has(e.serial):
			continue
		m.hit[e.serial] = true
		if m.pattern == PATTERN_PHOTON and not m.pierced:
			m.pierced = true
			_apply_damage(m, world, hb, hb.global_position)
			world.report_status(e, m.weapon.essence, m.weapon.damage * m.damage_scale)
			_report(m, hb, hb.global_position)
			return false
		_explode(m, world)
		return true
	return false


func _hit_damage(m: Missile, world: WorldContext, hb: Hitbox) -> float:
	return m.weapon.damage * m.damage_scale * world.rules.f("damage_mult") * hb.damage_mult


func _explode(m: Missile, world: WorldContext) -> void:
	explosions += 1
	var done := {}
	for hb in world.targets_near(m.position, m.weapon.missile_blast_radius):
		if done.has(hb.entity()):
			continue
		done[hb.entity()] = true
		_apply_damage(m, world, hb, m.position)
		world.report_status(hb.entity(), m.weapon.essence, m.weapon.damage * m.damage_scale)
		_report(m, hb, m.position)
	if m.weapon.impact_vfx != &"":
		VFX.play(m.weapon.impact_vfx, m.position)
	if m.pattern == PATTERN_SPREAD and not m.fragment:
		_burst(m)
	_retire(m)


func _report(m: Missile, hb: Hitbox, at: Vector2) -> void:
	if hit_reported.is_valid():
		hit_reported.call(hb, at, m.weapon.damage * m.damage_scale, m.weapon.essence)


func _apply_damage(m: Missile, world: WorldContext, hb: Hitbox, at: Vector2) -> void:
	if damage_applier.is_valid():
		damage_applier.call(world, hb, _hit_damage(m, world, hb), at, m.cause)
	else:
		world.damage(hb, _hit_damage(m, world, hb), at)


func _burst(m: Missile) -> void:
	var base := m.velocity.angle()
	for k in FRAGMENT_COUNT:
		var angle := base + TAU * float(k) / float(FRAGMENT_COUNT)
		_spawn(m.weapon, m.position, Vector2.from_angle(angle), PATTERN_SPREAD, true,
			FRAGMENT_DAMAGE_SCALE, m.cause)
	fragments_spawned += FRAGMENT_COUNT


func _retire(m: Missile) -> void:
	if m.trail != 0:
		VFX.stop(m.trail)
		m.trail = 0
	m.visible = false
	m.cause = {}
	_idle.append(m)


func clear() -> void:
	for m in live:
		_retire(m)
	live.clear()
