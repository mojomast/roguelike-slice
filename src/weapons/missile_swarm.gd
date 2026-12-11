class_name MissileSwarm
extends Node2D
## Pooled homing missiles. Each missile is a tiny Node2D (so VFX trails can
## attach to it) that steers toward the nearest damageable enemy, and
## explodes on contact through a CombatSpace overlap, splashing nearby
## hitboxes.

class Missile:
	extends Node2D
	var weapon: WeaponDef
	var velocity := Vector2.ZERO
	var life := 0.0
	var trail := 0
	var sprite: SkinnedSprite


const POOL := 24

var live: Array = []
var _idle: Array = []
var launched := 0
var explosions := 0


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


func launch(w: WeaponDef, at: Vector2, dir: Vector2) -> void:
	var m: Missile = _idle.pop_back() if not _idle.is_empty() else null
	if m == null:
		return
	m.weapon = w
	m.position = at
	m.velocity = dir.normalized() * w.missile_speed * 0.6
	m.life = 0.0
	m.rotation = m.velocity.angle()
	m.visible = true
	live.append(m)
	launched += 1
	if w.trail_vfx != &"":
		m.trail = VFX.attach(w.trail_vfx, m)


func tick(dt: float, world: WorldContext) -> void:
	var i := 0
	while i < live.size():
		var m: Missile = live[i]
		m.life += dt
		var targets := world.targets_near(m.position, 700.0)
		var desired := m.velocity.normalized()
		for t in targets:
			if t.global_position.x > m.position.x - 40.0:
				desired = (t.global_position - m.position).normalized()
				break
		var speed := minf(m.weapon.missile_speed, m.velocity.length() + 900.0 * dt)
		var heading := m.velocity.angle()
		heading = rotate_toward(heading, desired.angle(), m.weapon.missile_turn * dt)
		m.velocity = Vector2.from_angle(heading) * speed
		m.position += m.velocity * dt
		m.rotation = heading
		var hits := world.combat.overlap_circle(m.position, 6.0, CombatSpace.Layer.ENEMY_HURT, 8)
		if not hits.is_empty():
			_explode(m, world)
			live.remove_at(i)
			continue
		if m.life >= m.weapon.missile_lifetime or not world.on_screen(m.position, 60.0):
			_retire(m)
			live.remove_at(i)
			continue
		i += 1


func _explode(m: Missile, world: WorldContext) -> void:
	explosions += 1
	var done := {}
	for hb in world.targets_near(m.position, m.weapon.missile_blast_radius):
		if done.has(hb.entity()):
			continue
		done[hb.entity()] = true
		world.damage(hb, m.weapon.damage * world.rules.f("damage_mult") * hb.damage_mult, m.position)
	if m.weapon.impact_vfx != &"":
		VFX.play(m.weapon.impact_vfx, m.position)
	_retire(m)


func _retire(m: Missile) -> void:
	if m.trail != 0:
		VFX.stop(m.trail)
		m.trail = 0
	m.visible = false
	_idle.append(m)


func clear() -> void:
	for m in live:
		_retire(m)
	live.clear()
