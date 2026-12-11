extends GutTest
## WPN-1: ripple rings widen as they travel, damage each enemy once, and a
## charge weapon only fires when the trigger is released at full charge.

const LAYOUT := preload("res://data/power_bar/classic.tres")

var combat: CombatSpace
var field: BulletField
var world: WorldContext
var weapons: WeaponSystem
var root: Node2D
var damage := {}
var hit_count := {}
var _shot_charge := 0.0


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
	hit_count = {}
	world.damage_handler = func(hb: Hitbox, amount: float, _at: Vector2) -> void:
		var e := hb.entity()
		damage[e.serial] = float(damage.get(e.serial, 0.0)) + amount
		hit_count[e.serial] = int(hit_count.get(e.serial, 0)) + 1
	weapons = WeaponSystem.new()
	root.add_child(weapons)
	weapons.setup(root)
	var shot := WeaponLibrary.get_weapon(&"shot")
	if shot:
		_shot_charge = shot.charge_time


func after_each() -> void:
	var shot := WeaponLibrary.get_weapon(&"shot")
	if shot:
		shot.charge_time = _shot_charge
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


func _bar(slot: StringName, effects: Dictionary = {}) -> PowerBar:
	var rules := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		rules.apply(u)
	world.rules = rules
	var bar := PowerBar.new(LAYOUT, rules)
	if slot != &"":
		bar.levels[slot] = 1
	return bar


func test_ripple_ring_grows_with_distance() -> void:
	var bar := _bar(&"laser", {"laser_weapon": "ripple"})
	var origins: Array[Vector2] = [Vector2(200, 300)]
	weapons.update(1.0 / 60.0, world, true, origins, bar)
	assert_eq(weapons.ripples.size(), 1, "one ring per volley")
	var ring := weapons.ripples[0]
	var start_radius: float = ring.radius
	var start_x: float = ring.position.x
	for i in 18:
		weapons.update(1.0 / 60.0, world, false, origins, bar)
	assert_eq(weapons.ripples.size(), 1, "the ring outlives the trigger")
	var grown := weapons.ripples[0]
	assert_gt(grown.position.x, start_x, "the ring travels forward")
	assert_gt(grown.radius, start_radius, "the ring widens with distance")


func test_ripple_hits_each_enemy_once() -> void:
	_enemy(Vector2(560, 260), 1)
	_enemy(Vector2(560, 340), 2)
	var ripple := WeaponLibrary.get_weapon(&"ripple")
	var bar := _bar(&"laser", {"laser_weapon": "ripple"})
	var origins: Array[Vector2] = [Vector2(200, 300)]
	weapons.update(1.0 / 60.0, world, true, origins, bar)
	for i in 120:
		weapons.update(1.0 / 60.0, world, false, origins, bar)
	assert_eq(int(hit_count.get(1, 0)), 1, "the first enemy is hit exactly once")
	assert_eq(int(hit_count.get(2, 0)), 1, "the second enemy is hit exactly once")
	assert_almost_eq(float(damage.get(1, 0.0)), ripple.damage, 0.001)
	assert_almost_eq(float(damage.get(2, 0.0)), ripple.damage, 0.001)


func test_charge_shot_needs_full_charge() -> void:
	var shot := WeaponLibrary.get_weapon(&"shot")
	shot.charge_time = 0.5
	var bar := _bar(&"")
	var origins: Array[Vector2] = [Vector2(200, 300)]
	for i in 10:
		weapons.update(1.0 / 60.0, world, true, origins, bar)
	weapons.update(1.0 / 60.0, world, false, origins, bar)
	assert_eq(field.count(BulletField.Team.PLAYER), 0, "an early release fires nothing")
	for i in 45:
		weapons.update(1.0 / 60.0, world, true, origins, bar)
	assert_eq(field.count(BulletField.Team.PLAYER), 0, "a charged shot waits for release")
	weapons.update(1.0 / 60.0, world, false, origins, bar)
	assert_gt(field.count(BulletField.Team.PLAYER), 0, "a full charge fires on release")
