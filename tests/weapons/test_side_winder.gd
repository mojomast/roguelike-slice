extends GutTest
## WPN-8: Side Winder, a data-only DOUBLE-slot variant. Each volley fires one
## bullet straight forward plus one straight up and one straight down (+/-90
## degrees), and the Uncommon untagged card rewires the DOUBLE slot.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")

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


func test_side_winder_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"side_winder")
	assert_not_null(w, "side_winder weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"side_winder")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "side winder is a projectile weapon")
	assert_not_null(w.pattern, "side winder fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_side_winder")
	assert_eq(w.pattern.count, 3, "one forward, one up and one down bullet")
	assert_not_null(w.pattern.bullet, "the pattern reuses a bullet def")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, SHOT.id, "side winder fires the normal player shot")
	assert_almost_eq(w.damage, SHOT.damage, 0.001, "side winder keeps normal shot damage")
	assert_true(w.options_fire, "options copy the side winder")
	assert_ne(w.muzzle_vfx, &"", "side winder names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_side_winder_fires_forward_and_sideways() -> void:
	var w := WeaponLibrary.get_weapon(&"side_winder")
	assert_not_null(w, "side_winder weapon exists")
	if w == null or w.pattern == null:
		return
	var p := w.pattern
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 3, "one heading per bullet")
	var forward := 0
	var up := 0
	var down := 0
	for h in heads:
		if absf(h) < 1.0:
			forward += 1
		elif absf(h + 90.0) < 1.0:
			up += 1
		elif absf(h - 90.0) < 1.0:
			down += 1
	assert_eq(forward, 1, "exactly one bullet flies straight forward")
	assert_eq(up, 1, "one bullet flies straight up")
	assert_eq(down, 1, "one bullet flies straight down")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 3, "the volley spawns three bullets")
	assert_eq(field.count(BulletField.Team.PLAYER), 3)
	var pool := field.pools[BulletField.Team.PLAYER]
	var dt := 1.0 / 60.0
	for i in 2:
		field.step(dt)
	var moved_forward := 0
	var moved_up := 0
	var moved_down := 0
	for i in 3:
		if pool.pos[i].x > origin.x:
			moved_forward += 1
		elif pool.pos[i].y < origin.y:
			moved_up += 1
		elif pool.pos[i].y > origin.y:
			moved_down += 1
	assert_eq(moved_forward, 1, "one bullet travels forward")
	assert_eq(moved_up, 1, "one bullet travels up")
	assert_eq(moved_down, 1, "one bullet travels down")


func test_side_winder_card_rewires_double_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/side_winder.tres")
	assert_not_null(card, "side_winder card exists")
	if card == null:
		return
	assert_eq(card.id, &"side_winder")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Side Winder is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("double_weapon", "")), "side_winder",
		"the card points the double slot at side_winder")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("double_weapon"), "side_winder", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"double"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"side_winder", "the DOUBLE slot now grants the side winder")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"side_winder", "the rewired weapon loads")
