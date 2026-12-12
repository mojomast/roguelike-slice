extends GutTest
## WPN-7: Rear Guard, a data-only DOUBLE-slot variant. Each volley fires one
## bullet straight forward and two backward at about +/-165 degrees, and the
## Uncommon untagged card rewires the DOUBLE slot.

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


func test_rear_guard_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"rear_guard")
	assert_not_null(w, "rear_guard weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"rear_guard")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "rear guard is a projectile weapon")
	assert_not_null(w.pattern, "rear guard fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_rear_guard")
	assert_eq(w.pattern.count, 3, "one forward and two backward bullets")
	assert_not_null(w.pattern.bullet, "the pattern reuses a bullet def")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, SHOT.id, "rear guard fires the normal player shot")
	assert_almost_eq(w.damage, SHOT.damage, 0.001, "rear guard keeps normal shot damage")
	assert_true(w.options_fire, "options copy the rear guard")
	assert_ne(w.muzzle_vfx, &"", "rear guard names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_rear_guard_fires_forward_and_backward() -> void:
	var w := WeaponLibrary.get_weapon(&"rear_guard")
	assert_not_null(w, "rear_guard weapon exists")
	if w == null or w.pattern == null:
		return
	var p := w.pattern
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 3, "one heading per bullet")
	var forward := 0
	var backward := 0
	for h in heads:
		if absf(h) < 1.0:
			forward += 1
		elif absf(absf(h) - 165.0) < 1.0:
			backward += 1
	assert_eq(forward, 1, "exactly one bullet flies straight forward")
	assert_eq(backward, 2, "the other two fly backward near +/-165 degrees")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 3, "the volley spawns three bullets")
	assert_eq(field.count(BulletField.Team.PLAYER), 3)
	var pool := field.pools[BulletField.Team.PLAYER]
	var dt := 1.0 / 60.0
	for i in 2:
		field.step(dt)
	var moved_forward := 0
	var moved_backward := 0
	for i in 3:
		if pool.pos[i].x > origin.x:
			moved_forward += 1
		elif pool.pos[i].x < origin.x:
			moved_backward += 1
	assert_eq(moved_forward, 1, "one bullet travels forward")
	assert_eq(moved_backward, 2, "two bullets travel backward")


func test_rear_guard_card_rewires_double_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/rear_guard.tres")
	assert_not_null(card, "rear_guard card exists")
	if card == null:
		return
	assert_eq(card.id, &"rear_guard")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Rear Guard is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("double_weapon", "")), "rear_guard",
		"the card points the double slot at rear_guard")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("double_weapon"), "rear_guard", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"double"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"rear_guard", "the DOUBLE slot now grants the rear guard")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"rear_guard", "the rewired weapon loads")
