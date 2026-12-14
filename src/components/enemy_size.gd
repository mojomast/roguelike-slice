class_name EnemySize
extends Node
## Live behaviour of a sized enemy (brute, elite, giant): the spawn growth
## tween, the lifetime pulse, a hitbox that follows the body scale, anger,
## and ally eating with its buff. Anger and meals ease in over their tween
## times (scale, tint and tempo), never jump. All timers run in enemy time
## (the entity's tempo scales dt), so it is deterministic and costs O(1) per
## tick; the prey scan runs every SCAN_EVERY ticks and only for eater tiers.

signal anger_started
signal devoured(prey_hp_max: float)

const SCAN_EVERY := 6
const RADIUS_EPSILON := 0.25
const MAX_PULSE_BOOST := 2.0
const BUFF_EASE := 0.25

var tier: EnemySizeDef
## Rolled scale at full growth, before meals and anger.
var full_scale := 1.0
var age := 0.0
var angry := false
var meals := 0
var buff_left := 0.0
## Scale that drives the hitbox: growth, tweened meals and anger. The drawn
## scale adds the pulse and the gulp swell on top.
var body_scale := 1.0
## 0..1 eased progress into the angry state and the meal buff.
var anger_mix := 0.0
var buff_mix := 0.0

var _sprite: SkinnedSprite
var _health: Health
var _hitboxes: Array[Hitbox] = []
var _base_radii := PackedFloat32Array()
var _last_radii := PackedFloat32Array()
var _base_tint := Color.WHITE
## Meal growth: where it is heading and how far it has eased.
var _bonus := 0.0
var _bonus_shown := 0.0
var _punch := 0.0
var _eat_cd := 0.0
var _scan := 0
var _tint_mix := -1.0


func setup(p_tier: EnemySizeDef, p_scale: float) -> void:
	tier = p_tier
	full_scale = p_scale
	var e := get_parent() as Entity
	_sprite = e.get_component(SkinnedSprite) as SkinnedSprite
	if _sprite != null:
		_base_tint = _sprite.tint
	_health = e.health()
	for node in e.get_components(Hitbox):
		var hb := node as Hitbox
		_hitboxes.append(hb)
		_base_radii.append(hb.radius)
	_last_radii.resize(_hitboxes.size())
	_last_radii.fill(-1.0)
	e.tempo = tier.tempo_mult
	e.set_meta(EnemySizeRoller.META_RANK, tier.tier_rank)
	e.set_meta(EnemySizeRoller.META_TIER, tier.id)
	_apply(0.0)


func tick(dt: float, world: WorldContext) -> void:
	age += dt
	var e := get_parent() as Entity
	if buff_left > 0.0:
		buff_left = maxf(0.0, buff_left - dt)
	if not angry and tier.anger_hp_fraction > 0.0 and _health != null \
			and _health.fraction() <= tier.anger_hp_fraction:
		_enrage(e)
	_ease(dt)
	e.tempo = _tempo()
	_apply(age)
	if tier.eats:
		_eat_cd -= dt
		_scan += 1
		if _scan >= SCAN_EVERY:
			_scan = 0
			_try_eat(e, world)


func is_grown() -> bool:
	return age >= tier.grow_time


## Hitbox radius for the first hitbox, for tests and lane checks.
func radius() -> float:
	return _last_radii[0] if not _last_radii.is_empty() else 0.0


func max_scale() -> float:
	return tier.scale_max * tier.eat_growth_cap


func _ease(dt: float) -> void:
	anger_mix = move_toward(anger_mix, 1.0 if angry else 0.0, dt / maxf(tier.anger_tween, 0.01))
	buff_mix = move_toward(buff_mix, 1.0 if buff_left > 0.0 else 0.0, dt / BUFF_EASE)
	var rate := full_scale * tier.eat_growth / maxf(tier.eat_tween, 0.01)
	_bonus_shown = move_toward(_bonus_shown, _bonus, rate * dt)
	if _punch > 0.0:
		_punch = maxf(0.0, _punch - dt / maxf(tier.eat_punch_time, 0.01))


func _tempo() -> float:
	return tier.tempo_mult * lerpf(1.0, tier.anger_tempo_mult, anger_mix) \
		* lerpf(1.0, tier.buff_tempo_mult, buff_mix)


func _enrage(e: Entity) -> void:
	angry = true
	if _sprite != null:
		_sprite.flash(0.2, 1.0)
	EventBus.vfx_requested.emit(&"telegraph", e.global_position, 0.0)
	anger_started.emit()


func _target_scale() -> float:
	var s := full_scale + _bonus_shown
	s *= 1.0 + tier.anger_scale_bump * anger_mix
	return minf(s, max_scale() * (1.0 + tier.anger_scale_bump))


func _apply(t_age: float) -> void:
	var grown := 1.0
	if tier.grow_time > 0.0:
		var u := clampf(t_age / tier.grow_time, 0.0, 1.0)
		grown = lerpf(tier.spawn_scale, 1.0, 1.0 - pow(1.0 - u, 3.0))
	body_scale = _target_scale() * grown
	if _sprite != null:
		var amp := tier.pulse_amp * lerpf(1.0, MAX_PULSE_BOOST, anger_mix)
		var pulse := 1.0 + sin(t_age * TAU * tier.pulse_hz) * amp
		var swell := 1.0 + tier.eat_punch * _punch * _punch
		var s := body_scale * pulse * swell
		_sprite.scale = Vector2(s, s)
		if not is_equal_approx(anger_mix, _tint_mix):
			_tint_mix = anger_mix
			_sprite.tint = _base_tint * Color.WHITE.lerp(tier.anger_tint, anger_mix)
	for i in _hitboxes.size():
		var r := minf(_base_radii[i] * (1.0 + (body_scale - 1.0) * tier.hitbox_fit), tier.max_hitbox_radius)
		r = maxf(r, 1.0)
		if absf(r - _last_radii[i]) > RADIUS_EPSILON:
			_last_radii[i] = r
			_hitboxes[i].set_radius(r)
	var e := get_parent() as Entity
	e.set_meta(EnemySizeRoller.META_RADIUS, radius())


func _try_eat(e: Entity, world: WorldContext) -> void:
	if meals >= tier.eat_max or _eat_cd > 0.0 or not is_grown() or world.enemies.is_empty():
		return
	var prey := EnemyDevour.find_prey(e, tier, radius(), world.enemies, world.bounds)
	if prey == null:
		return
	var prey_hp := 1.0
	var prey_health := prey.health()
	if prey_health != null:
		prey_hp = prey_health.max_hp
	world.devour(e, prey)
	meals += 1
	_eat_cd = tier.eat_cooldown
	buff_left = tier.buff_time
	_bonus = minf(_bonus + tier.eat_growth * full_scale, full_scale * (tier.eat_growth_cap - 1.0))
	_punch = 1.0
	if _health != null:
		_health.heal(prey_hp * tier.eat_heal)
	if _sprite != null:
		_sprite.flash(0.15, 0.8)
	devoured.emit(prey_hp)
