extends GutTest
## WPN-16: Piston Ram, a data-only SHOT-slot variant. Each trigger pulls one
## fast, heavy, short-range slug that punches through two enemies, and the
## Uncommon untagged card rewires the main shot.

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


func test_piston_ram_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"piston_ram")
	assert_not_null(w, "piston_ram weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"piston_ram")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "piston ram is a projectile weapon")
	assert_eq(w.essence, &"pierce", "the gun carries a real pierce essence")
	assert_not_null(load("res://data/fusion/essences/%s.tres" % String(w.essence)),
		"the essence names an existing fusion essence")
	assert_not_null(w.pattern, "piston ram fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_piston_ram")
	assert_eq(w.pattern.count, 1, "one heavy slug per trigger")
	assert_not_null(w.pattern.bullet, "the pattern carries its own slug")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, &"player_piston_ram_bullet")
	assert_true(w.pattern.bullet.pierce, "the slug passes through a target")
	assert_gt(w.pattern.bullet.damage, SHOT.damage, "each slug hits heavier than a normal shot")
	assert_gt(w.damage, SHOT_WEAPON.damage, "the weapon reports the heavier per-slug damage")
	assert_true(w.options_fire, "options copy the piston ram")
	assert_ne(w.muzzle_vfx, &"", "piston ram names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_piston_ram_fires_slow_heavy_piercing_slugs() -> void:
	var w := WeaponLibrary.get_weapon(&"piston_ram")
	assert_not_null(w, "piston_ram weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	var shot_pattern := SHOT_WEAPON.pattern
	assert_gt(p.speed, shot_pattern.speed, "the slug travels faster than a normal shot")
	assert_gt(w.cooldown, SHOT_WEAPON.cooldown, "the slug pays a slower cooldown")
	assert_gt(b.radius, SHOT.radius, "the slug has a fatter hitbox")
	assert_gt(b.visual_size.y, SHOT.visual_size.y, "the slug is drawn heavier")
	assert_lt(b.lifetime, SHOT.lifetime, "the slug is short-range")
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
	var second := field.take_hits(BulletField.Team.PLAYER, at, b.radius + 2.0, 202)
	assert_eq(second.size(), 1, "it carries through to the second target")
	assert_eq(second[0].damage, b.damage, "the second target takes the heavy hit")


func test_piston_ram_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/piston_ram.tres")
	assert_not_null(card, "piston_ram card exists")
	if card == null:
		return
	assert_eq(card.id, &"piston_ram")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Piston Ram is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "piston_ram",
		"the card points the SHOT slot at piston_ram")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "piston_ram", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"piston_ram", "the main shot now grants the piston ram")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"piston_ram", "the rewired weapon loads")
	var keys: ArtKeyMap = load("res://data/art/level1_keys.tres")
	assert_not_null(keys, "the level 1 key map exists")
	if keys != null:
		var icon := PackedStringArray(keys.aliases.get("card_icon_piston_ram", PackedStringArray()))
		assert_has(icon, "mut_heavy_rounds", "the card reuses the heavy rounds icon")
