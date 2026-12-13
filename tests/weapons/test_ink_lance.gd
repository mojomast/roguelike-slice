extends GutTest
## WPN-17: Ink Lance, a data-only SHOT-slot variant. Each shot is a single very
## fast, narrow ink bolt that pierces every foe it crosses, and the Uncommon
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


func test_ink_lance_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"ink_lance")
	assert_not_null(w, "ink_lance weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"ink_lance")
	assert_eq(w.display_name, "Ink Lance")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "ink lance is a projectile weapon")
	assert_not_null(w.pattern, "ink lance fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_ink_lance")
	assert_eq(w.pattern.shape, PatternDef.Shape.SINGLE, "one bolt per shot")
	assert_eq(w.pattern.count, 1, "a single ink bolt")
	assert_not_null(w.pattern.bullet, "the pattern carries its own ink bolt")
	if w.pattern.bullet == null:
		return
	var b := w.pattern.bullet
	assert_eq(b.id, &"player_ink_lance_bullet")
	assert_true(b.pierce, "the ink bolt pierces its targets")
	assert_ne(w.essence, &"", "every weapon names an essence")
	assert_not_null(FusionLibrary.essence(w.essence), "the essence '%s' is real" % w.essence)
	assert_true(w.options_fire, "options copy the ink lance")
	assert_ne(w.muzzle_vfx, &"", "ink lance names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_ink_lance_fires_fires_a_fast_narrow_piercing_bolt() -> void:
	var w := WeaponLibrary.get_weapon(&"ink_lance")
	assert_not_null(w, "ink_lance weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	var shot_pattern := SHOT_WEAPON.pattern
	assert_gt(p.speed, shot_pattern.speed, "the ink bolt travels faster than a normal shot")
	assert_gt(w.cooldown, SHOT_WEAPON.cooldown, "the shot comes slightly slower than a normal shot")
	assert_lt(b.radius, SHOT.radius, "the ink bolt has a thinner hitbox")
	assert_lt(b.visual_size.y, SHOT.visual_size.y, "the ink bolt is drawn narrower")
	assert_true(b.pierce, "the bolt passes through enemies")
	var bolt_dps := b.damage / w.cooldown
	var shot_dps := SHOT_WEAPON.damage / SHOT_WEAPON.cooldown
	assert_almost_eq(bolt_dps, shot_dps, shot_dps * 0.1,
		"one heavier slow bolt keeps about the normal shot DPS")

	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 1, "a single heading per shot")
	assert_almost_eq(heads[0], 0.0, 0.01, "the bolt flies straight forward")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 1, "the volley spawns one bolt")
	assert_eq(field.count(BulletField.Team.PLAYER), 1)
	var pool := field.pools[BulletField.Team.PLAYER]
	var dt := 1.0 / 60.0
	for i in 2:
		field.step(dt)
	assert_gt(pool.pos[0].x, origin.x, "the bolt travels forward")
	assert_almost_eq(pool.pos[0].y, origin.y, 0.01, "the bolt does not fan")


func test_ink_lance_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/ink_lance.tres")
	assert_not_null(card, "ink_lance card exists")
	if card == null:
		return
	assert_eq(card.id, &"ink_lance")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Ink Lance is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "ink_lance",
		"the card points the SHOT slot at ink_lance")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "ink_lance", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"ink_lance", "the main shot now grants the ink lance")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"ink_lance", "the rewired weapon loads")
