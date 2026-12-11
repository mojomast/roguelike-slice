extends GutTest
## Each weapon kind actually damages enemies through the CombatSpace.

const LAYOUT := preload("res://data/power_bar/classic.tres")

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


func _run(bar: PowerBar, seconds: float) -> void:
	var origins: Array[Vector2] = [Vector2(200, 300)]
	for i in int(seconds * 60.0):
		weapons.update(1.0 / 60.0, world, true, origins, bar)
		field.step(1.0 / 60.0)
		for e in world.enemies:
			for hb in e.get_components(Hitbox):
				var hits := field.take_hits(BulletField.Team.PLAYER, (hb as Hitbox).global_position, (hb as Hitbox).radius, hb.get_instance_id())
				for h in hits:
					world.damage(hb, float(h.damage), h.position)


func test_shot_projectiles_hit() -> void:
	_enemy(Vector2(700, 300), 1)
	_run(_bar(&""), 1.0)
	assert_gt(float(damage.get(1, 0.0)), 3.0)


func test_laser_beam_hits_only_the_first_enemy() -> void:
	_enemy(Vector2(600, 300), 1)
	_enemy(Vector2(900, 300), 2)
	_run(_bar(&"laser"), 1.0)
	assert_gt(float(damage.get(1, 0.0)), 5.0)
	assert_eq(float(damage.get(2, 0.0)), 0.0, "beam stops at the first hitbox")


func test_rail_pierces_every_enemy_on_the_line() -> void:
	_enemy(Vector2(600, 300), 1)
	_enemy(Vector2(900, 300), 2)
	_run(_bar(&"laser", {"laser_weapon": "rail"}), 0.2)
	assert_gt(float(damage.get(1, 0.0)), 0.0)
	assert_gt(float(damage.get(2, 0.0)), 0.0)


func test_arc_chains_to_nearby_enemies() -> void:
	_enemy(Vector2(400, 300), 1)
	_enemy(Vector2(520, 360), 2)
	_enemy(Vector2(640, 300), 3)
	_run(_bar(&"double", {"double_weapon": "arc"}), 0.1)
	assert_eq(damage.size(), 3, "one bolt hops across all three")


func test_missiles_launch_with_smoke_trails_and_explode() -> void:
	_enemy(Vector2(500, 420), 1)
	var bar := _bar(&"missile")
	_run(bar, 2.0)
	assert_gt(weapons.missiles.launched, 0)
	assert_gt(weapons.missiles.explosions, 0)
	assert_gt(float(damage.get(1, 0.0)), 0.0)
