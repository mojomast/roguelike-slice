extends GutTest

var combat: CombatSpace
var field: BulletField
var world: WorldContext
var weapons: WeaponSystem
var root: Node2D
var damage := {}


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	root = add_child_autofree(Node2D.new())
	root.add_child(field)
	world = WorldContext.new()
	world.bullets = field
	world.combat = combat
	world.spawn_root = root
	damage = {}
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var e := hb.entity()
		damage[e.serial] = float(damage.get(e.serial, 0.0)) + amount
	weapons = WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)


func after_each() -> void:
	weapons.stop_beams()
	for e in world.enemies:
		e.free()
	world.enemies.clear()
	field.dispose()
	combat.dispose()


func _enemy(at: Vector2, serial: int) -> Entity:
	var e := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	e.serial = serial
	root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	world.enemies.append(e)
	return e


func test_fire_builds_projectile_volleys_with_option_headings() -> void:
	var w := WeaponLibrary.get_weapon(&"shot")
	var origins: Array[Vector2] = [Vector2(200, 300), Vector2(200, 360)]
	var angles: Array[float] = [PI * 0.5]
	WeaponSystemFire.fire(weapons, w, world, origins, 1.0, 2, 10.0, angles)
	var pool: BulletPool = field.pools[BulletField.Team.PLAYER]
	assert_eq(weapons.shots_fired, 1)
	assert_eq(pool.count, 4, "two origins fire two volleys each")
	var expected := PackedFloat32Array([-5.0, 5.0, 85.0, 95.0])
	for i in expected.size():
		assert_almost_eq(rad_to_deg(pool.vel[i].angle()), expected[i], 0.01)


func test_rail_fire_damages_every_enemy() -> void:
	_enemy(Vector2(600, 300), 1)
	_enemy(Vector2(900, 300), 2)
	var w := WeaponLibrary.get_weapon(&"rail")
	var origins: Array[Vector2] = [Vector2(200, 300)]
	WeaponSystemFire.fire(weapons, w, world, origins)
	assert_almost_eq(float(damage.get(1, 0.0)), w.damage, 0.001)
	assert_almost_eq(float(damage.get(2, 0.0)), w.damage, 0.001)
	assert_eq(weapons.hits_landed, 2)
	assert_eq(weapons.shots_fired, 1)


func test_ripple_fire_uses_weapon_definition_and_damage_scale() -> void:
	var w := WeaponLibrary.get_weapon(&"ripple")
	var origins: Array[Vector2] = [Vector2(200, 300)]
	WeaponSystemFire.fire(weapons, w, world, origins, 2.5)
	assert_eq(weapons.ripples.size(), 1)
	var ring: WeaponSystem.RippleRing = weapons.ripples[0]
	assert_eq(ring.position, origins[0])
	assert_almost_eq(ring.radius, w.ripple_start_radius, 0.001)
	assert_almost_eq(ring.speed, w.ripple_speed, 0.001)
	assert_almost_eq(ring.damage, w.damage * 2.5, 0.001)


func test_beam_tick_stops_at_first_enemy() -> void:
	_enemy(Vector2(600, 300), 1)
	_enemy(Vector2(900, 300), 2)
	var w := WeaponLibrary.get_weapon(&"laser")
	var origins: Array[Vector2] = [Vector2(200, 300)]
	WeaponSystemFire.tick_beam(weapons, 1.0 / 60.0, world, w, origins)
	assert_almost_eq(float(damage.get(1, 0.0)), w.damage / 60.0, 0.001)
	assert_eq(float(damage.get(2, 0.0)), 0.0)
	assert_eq(weapons.hits_landed, 1)
	assert_eq(weapons._beam_handles.size(), 1)
