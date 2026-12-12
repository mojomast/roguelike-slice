extends GutTest
## WPN-14: Marrow Driver, a data-only SHOT-slot variant. Each trigger pulls
## one slow, heavy slug that punches through a target, and the Uncommon
## untagged card rewires the main shot.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")
const SHOT_WEAPON := preload("res://data/weapons/shot.tres")

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)
	add_child(field)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func test_marrow_driver_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"marrow_driver")
	assert_not_null(w, "marrow_driver weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"marrow_driver")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "marrow driver is a projectile weapon")
	assert_eq(w.essence, &"pierce", "the gun carries a real pierce essence")
	assert_not_null(w.pattern, "marrow driver fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_marrow_driver")
	assert_eq(w.pattern.count, 1, "one heavy slug per trigger")
	assert_not_null(w.pattern.bullet, "the pattern carries its own slug")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, &"player_marrow_driver_bullet")
	assert_true(w.pattern.bullet.pierce, "the slug passes through a target")
	assert_gt(w.pattern.bullet.damage, SHOT.damage, "each slug hits heavier than a normal shot")
	assert_gt(w.damage, SHOT_WEAPON.damage, "the weapon reports the heavier per-slug damage")
	assert_true(w.options_fire, "options copy the marrow driver")
	assert_ne(w.muzzle_vfx, &"", "marrow driver names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_marrow_driver_fires_slow_heavy_piercing_slugs() -> void:
	var w := WeaponLibrary.get_weapon(&"marrow_driver")
	assert_not_null(w, "marrow_driver weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	var shot_pattern := SHOT_WEAPON.pattern
	assert_lt(p.speed, shot_pattern.speed, "the slug travels slower than a normal shot")
	assert_gt(w.cooldown, SHOT_WEAPON.cooldown, "the slug costs a short cooldown penalty")
	assert_gt(b.radius, SHOT.radius, "the slug has a fatter hitbox")
	assert_gt(b.visual_size.y, SHOT.visual_size.y, "the slug is drawn heavier")
	var slug_dps := b.damage / w.cooldown
	var shot_dps := SHOT_WEAPON.damage / SHOT_WEAPON.cooldown
	assert_almost_eq(slug_dps, shot_dps, shot_dps * 0.1,
		"one heavy slug keeps about the normal shot DPS")

	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 1, "one heading for the single slug")
	assert_almost_eq(heads[0], 0.0, 0.01, "the slug flies straight forward")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 1, "the volley spawns one slug")
	assert_eq(field.count(BulletField.Team.PLAYER), 1)
	var pool := field.pools[BulletField.Team.PLAYER]
	var dt := 1.0 / 60.0
	for i in 2:
		field.step(dt)
	assert_gt(pool.pos[0].x, origin.x, "the slug travels forward")

	var at := pool.pos[0]
	var first := field.take_hits(BulletField.Team.PLAYER, at, b.radius + 2.0, 101)
	assert_eq(first.size(), 1, "the slug hits the first target")
	assert_eq(field.count(BulletField.Team.PLAYER), 1, "a piercing slug is not consumed")
	assert_eq(field.take_hits(BulletField.Team.PLAYER, at, b.radius + 2.0, 101).size(), 0,
		"it hits each target only once")
	assert_eq(field.take_hits(BulletField.Team.PLAYER, at, b.radius + 2.0, 202).size(), 1,
		"it carries through to the next target")


func test_marrow_driver_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/marrow_driver.tres")
	assert_not_null(card, "marrow_driver card exists")
	if card == null:
		return
	assert_eq(card.id, &"marrow_driver")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Marrow Driver is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "marrow_driver",
		"the card points the SHOT slot at marrow_driver")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "marrow_driver", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"marrow_driver", "the main shot now grants the marrow driver")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"marrow_driver", "the rewired weapon loads")
