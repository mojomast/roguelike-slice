extends GutTest
## WPN-2: missile variants read their flight pattern from the weapon id.
## Two-way mirrors the pair, photon pierces one enemy before exploding and
## spread bursts into six fragments on impact.

var combat: CombatSpace
var world: WorldContext
var weapons: WeaponSystem
var root: Node2D
var damage := {}
var hits := {}


func before_each() -> void:
	combat = CombatSpace.new()
	root = add_child_autofree(Node2D.new())
	world = WorldContext.new()
	world.combat = combat
	world.spawn_root = root
	damage = {}
	hits = {}
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var e := hb.entity()
		damage[e.serial] = float(damage.get(e.serial, 0.0)) + amount
		hits[e.serial] = int(hits.get(e.serial, 0)) + 1
	weapons = WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)


func after_each() -> void:
	weapons.stop_beams()
	for e in world.enemies:
		e.free()
	world.enemies.clear()
	combat.dispose()


func _enemy(at: Vector2, serial: int) -> Entity:
	var e := EnemyFactory.build(load("res://data/enemies/spinner.tres"), at)
	e.serial = serial
	root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	world.enemies.append(e)
	return e


func test_two_way_launches_up_and_down() -> void:
	var w := WeaponLibrary.get_weapon(&"missile_two_way")
	assert_not_null(w, "missile_two_way exists")
	if w == null:
		return
	weapons.missiles.launch(w, Vector2(200, 360), Vector2(1, 0.6))
	assert_eq(weapons.missiles.live.size(), 2, "two-way fires a mirrored pair")
	var up := false
	var down := false
	for i in weapons.missiles.live.size():
		var m: MissileSwarm.Missile = weapons.missiles.live[i]
		if m.velocity.y < 0.0:
			up = true
		elif m.velocity.y > 0.0:
			down = true
	assert_true(up, "one missile launches up")
	assert_true(down, "one missile launches down")


func test_photon_pierces_once() -> void:
	_enemy(Vector2(360, 300), 1)
	_enemy(Vector2(620, 300), 2)
	var w := WeaponLibrary.get_weapon(&"missile_photon")
	assert_not_null(w, "missile_photon exists")
	if w == null:
		return
	weapons.missiles.launch(w, Vector2(180, 300), Vector2(1, 0))
	var first_hit_tick := -1
	for i in 240:
		weapons.missiles.tick(1.0 / 60.0, world)
		if first_hit_tick < 0 and int(hits.get(1, 0)) > 0:
			first_hit_tick = i
			assert_eq(weapons.missiles.live.size(), 1, "the photon survives its first enemy")
			assert_eq(weapons.missiles.explosions, 0, "the piercing hit does not explode")
		if weapons.missiles.live.is_empty():
			break
	assert_gt(first_hit_tick, -1, "the photon reached the first enemy")
	assert_gt(float(damage.get(1, 0.0)), 0.0, "the first enemy takes damage")
	assert_gt(float(damage.get(2, 0.0)), 0.0, "the second enemy takes damage")
	assert_eq(weapons.missiles.explosions, 1, "the photon explodes on the second enemy")


func test_spread_bomb_fragments_on_impact() -> void:
	_enemy(Vector2(400, 300), 1)
	var w := WeaponLibrary.get_weapon(&"missile_spread")
	assert_not_null(w, "missile_spread exists")
	if w == null:
		return
	weapons.missiles.launch(w, Vector2(180, 300), Vector2(1, 0))
	for i in 240:
		weapons.missiles.tick(1.0 / 60.0, world)
		if weapons.missiles.fragments_spawned > 0:
			break
	assert_gte(weapons.missiles.explosions, 1, "the spread bomb explodes on impact")
	assert_eq(weapons.missiles.fragments_spawned, 6, "the bomb bursts into six fragments")
	assert_eq(weapons.missiles.live.size(), 6, "six fragments are flying")
	for i in weapons.missiles.live.size():
		var m: MissileSwarm.Missile = weapons.missiles.live[i]
		assert_gt(m.velocity.length(), 0.0, "fragment %d flies outward" % i)


func test_every_missile_variant_names_existing_vfx() -> void:
	var ids: Array[StringName] = [&"missile", &"missile_two_way", &"missile_photon",
		&"missile_spread"]
	var patterns := {}
	for id in ids:
		var w := WeaponLibrary.get_weapon(id)
		assert_not_null(w, "%s weapon exists" % id)
		if w == null:
			continue
		assert_ne(w.trail_vfx, &"", "%s names a trail" % id)
		assert_ne(w.impact_vfx, &"", "%s names an impact" % id)
		assert_true(VFX.has_def(w.trail_vfx), "%s trail VFX '%s' exists" % [id, w.trail_vfx])
		assert_true(VFX.has_def(w.impact_vfx), "%s impact VFX '%s' exists" % [id, w.impact_vfx])
		patterns[MissileSwarm.pattern_for(w)] = true
	assert_eq(patterns.size(), 4, "every variant maps to its own pattern")
	assert_true(patterns.has(&"down"), "down variant")
	assert_true(patterns.has(&"two_way"), "two-way variant")
	assert_true(patterns.has(&"photon"), "photon variant")
	assert_true(patterns.has(&"spread"), "spread variant")
