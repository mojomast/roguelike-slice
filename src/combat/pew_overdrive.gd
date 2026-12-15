class_name PewOverdrive
extends RefCounted
## One run's fixed-step capacitor. Strength and finale are locked at activation;
## no meter gain from the discharge itself, or from holding the button early.

const CAP := 100
const DURATION := 240
const MAX_CONVERSIONS := 64
const MAX_PER_TICK := 6
const FIELD_RADIUS := 44.0
const SHOT := preload("res://data/bullets/player_shot.tres")
const ESSENCE_FINISHERS := {
	&"beam": &"solar_lance", &"pierce": &"phase_guillotine", &"split": &"prismatic_choir",
	&"arc": &"thunder_cathedral", &"wave": &"graviton_well", &"blast": &"singularity_driver",
	&"kinetic": &"mirror_engine",
}

var energy := 0
var active_ticks := 0
var converted := 0
var absorbed := 0
var finale: StringName = &""
var _return_shot: BulletDef


func _init() -> void:
	_return_shot = SHOT.duplicate() as BulletDef
	_return_shot.damage = SHOT.damage * 2.0


func credit(amount: int) -> void:
	if active_ticks > 0 or amount <= 0 or energy == CAP:
		return
	energy = mini(CAP, energy + amount)
	_publish()


func activate(essence: StringName) -> bool:
	if active_ticks > 0 or energy < CAP:
		return false
	energy = 0
	active_ticks = DURATION
	converted = 0
	absorbed = 0
	finale = ESSENCE_FINISHERS.get(essence, &"mirror_engine")
	_publish()
	return true


func reset() -> void:
	energy = 0
	active_ticks = 0
	converted = 0
	absorbed = 0
	finale = &""
	_publish()


func _publish() -> void:
	EventBus.overdrive_changed.emit(energy, active_ticks, converted)


## Forward-facing arc. Pellets, spikes, special attacks and rear threats pass
## straight through. Reverse traversal is safe with the pool's swap removal.
func intercept(field: BulletField, center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	if active_ticks == 0 or converted >= MAX_CONVERSIONS:
		return points
	var pool := field.pools[BulletField.Team.ENEMY]
	for i in range(pool.count - 1, -1, -1):
		var at := pool.pos[i]
		if at.x < center.x or at.distance_squared_to(center) > FIELD_RADIUS * FIELD_RADIUS:
			continue
		var kind := field.get_def(pool.def_index[i]).interaction
		if kind == ProjectileClass.Kind.REFLECTABLE:
			var away := -pool.vel[i].normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
			field.spawn(_return_shot, at, away * CombatKit.SHOT_SPEED, BulletField.Team.PLAYER)
		elif kind == ProjectileClass.Kind.ABSORBABLE:
			absorbed += 1
		else:
			continue
		points.append(at)
		pool.remove(i)
		converted += 1
		if converted == MAX_CONVERSIONS or points.size() == MAX_PER_TICK:
			break
	return points


## Advance after collisions. Emit bounded volleys using the existing player
## pool, so terrain, boss armour and target damage all follow normal rules.
func advance(field: BulletField, center: Vector2) -> void:
	if active_ticks == 0:
		return
	if active_ticks == 1:
		_release(field, center)
		EventBus.overdrive_finished.emit(center, converted, finale)
	active_ticks -= 1
	if active_ticks == 0:
		converted = 0
		absorbed = 0
	_publish()


func _release(field: BulletField, center: Vector2) -> void:
	var count := 7 + mini(16, converted + absorbed)
	for i in count:
		var f := float(i) / (count - 1) - 0.5
		var origin := center
		var angle := f * 1.4
		var speed := 880.0
		match finale:
			&"solar_lance":
				angle = f * 0.08
				speed += i * 18
			&"phase_guillotine":
				origin.y += 180 * f
				angle = 0
			&"prismatic_choir":
				angle = f * 2.4
			&"thunder_cathedral":
				angle = f * 0.3 + (0.35 if i % 2 else -0.35)
			&"graviton_well":
				origin.y += 220 * f
				angle = -f * 0.72
			&"singularity_driver":
				angle = TAU * i / count
		field.spawn(_return_shot, origin, Vector2.from_angle(angle) * speed, BulletField.Team.PLAYER)
