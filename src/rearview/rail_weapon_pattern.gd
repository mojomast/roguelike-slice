class_name RailWeaponPattern
extends BulletField
## A spawn sink for the unchanged PatternRunner, never added to a scene tree.
## No 2D physics pools or sprites are created; generated delays stay rail-local.
var runtime: RailWeapons
var origin := Vector3.ZERO
var forward := Vector3.BACK
var lateral := Vector3.RIGHT
var weapon: WeaponDef
var damage_scale := 1.0
var radius_scale := 1.0
var pierce_add := 0


func spawn(def: BulletDef, at: Vector2, velocity: Vector2, _team: int) -> bool:
	return _capture(def, at, velocity, 0.0)


func queue_spawn(def: BulletDef, at: Vector2, velocity: Vector2, _team: int, delay: float) -> bool:
	return _capture(def, at, velocity, delay)


func _capture(def: BulletDef, at: Vector2, velocity: Vector2, delay: float) -> bool:
	var position_3d := origin + RailWeaponSpace.lift(at, forward, lateral) * RailWeaponSpace.UNITS
	var p := runtime.bullets.acquire(&"bullet", position_3d)
	if p.is_empty():
		return false
	p.bullet = def
	p.weapon_id = weapon.id
	p.essence = weapon.essence
	p.damage = def.damage * damage_scale
	p.radius = def.radius * RailWeaponSpace.UNITS * radius_scale
	p.pierce = 1000000 if def.pierce or pierce_add > 0 else 0
	p.bounces = runtime.rules.i("shot_bounces")
	p.velocity = RailWeaponSpace.lift(velocity, forward, lateral) * RailWeaponSpace.UNITS
	p.direction = forward
	p.side = lateral
	p.up = forward.cross(lateral).normalized()
	p.life = def.lifetime
	p.delay = delay
	var fired := int(_wave_shots.get(def.id, 0))
	p.phase = def.wave_phase + def.wave_phase_step * fired
	_wave_shots[def.id] = fired + 1
	runtime.style.bullet(p, def)
	p.look = runtime.style.weapon_look(runtime, weapon.id)
	return true
