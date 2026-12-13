extends GutTest
## WPN-18R: Rivet Rifle, a data-only SHOT-slot variant. Each volley hammers
## out a rapid pair of tiny rivets with a slight spread, and the Uncommon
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


func test_rivet_rifle_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"rivet_rifle")
	assert_not_null(w, "rivet_rifle weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"rivet_rifle")
	assert_eq(w.display_name, "Rivet Rifle")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "rivet rifle is a projectile weapon")
	assert_not_null(w.pattern, "rivet rifle fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_rivet_rifle")
	assert_eq(w.pattern.shape, PatternDef.Shape.RANDOM_SPREAD, "rivets scatter a little")
	assert_gt(w.pattern.spread_deg, 0.0, "the scatter has a real spread")
	assert_not_null(w.pattern.bullet, "the pattern carries its own tiny rivet")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, &"player_rivet_rifle_bullet")
	assert_lt(w.pattern.bullet.damage, SHOT.damage, "each rivet is weaker than a normal shot")
	assert_lt(w.damage, SHOT_WEAPON.damage, "the weapon reports the weaker per-rivet damage")
	assert_true(w.options_fire, "options copy the rivet rifle")
	assert_ne(w.muzzle_vfx, &"", "rivet rifle names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_rivet_rifle_fires_fires_a_rapid_low_damage_stream() -> void:
	var w := WeaponLibrary.get_weapon(&"rivet_rifle")
	assert_not_null(w, "rivet_rifle weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	assert_lt(w.cooldown, SHOT_WEAPON.cooldown, "rivets stream faster than a normal shot")
	assert_lt(w.cooldown, 0.06, "the cooldown is very short")
	assert_lt(b.damage, SHOT.damage, "each rivet hits softly")
	assert_lt(b.radius, SHOT.radius, "the rivets have a thinner hitbox")
	assert_lt(b.visual_size.y, SHOT.visual_size.y, "the rivets are drawn thinner")
	var rivet_dps := float(p.count) * b.damage / w.cooldown
	var shot_dps := SHOT_WEAPON.damage / SHOT_WEAPON.cooldown
	assert_almost_eq(rivet_dps, shot_dps, shot_dps * 0.1,
		"the rapid stream keeps about the normal shot DPS")

	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), p.count, "one heading per rivet")
	for h in heads:
		assert_almost_eq(h, 0.0, 0.01, "rivets fire forward")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), p.count, "the volley spawns every rivet")
	assert_eq(field.count(BulletField.Team.PLAYER), p.count)
	var pool := field.pools[BulletField.Team.PLAYER]
	for i in 2:
		field.step(1.0 / 60.0)
	for i in p.count:
		assert_gt(pool.pos[i].x, origin.x, "every rivet travels forward")


func test_rivet_rifle_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/rivet_rifle.tres")
	assert_not_null(card, "rivet_rifle card exists")
	if card == null:
		return
	assert_eq(card.id, &"rivet_rifle")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Rivet Rifle is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "rivet_rifle",
		"the card points the SHOT slot at rivet_rifle")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "rivet_rifle", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"rivet_rifle", "the main shot now grants the rivet rifle")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"rivet_rifle", "the rewired weapon loads")
