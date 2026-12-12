extends GutTest
## WPN-9: Split Beam, a data-only LASER-slot variant. The WeaponDef BEAM kind
## has no heading field, so the split is expressed as a two-bolt projectile
## pattern whose thin bolts leave the muzzle at about +/-12 degrees. The
## Uncommon untagged card rewires the LASER slot, keeping the seeded weapon
## draft (which asks for the "weapon" tag) untouched.

const LAYOUT := preload("res://data/power_bar/classic.tres")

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


func test_split_beam_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"split_beam")
	assert_not_null(w, "split_beam weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"split_beam")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "data-only split uses a projectile pattern")
	assert_not_null(w.pattern, "split beam fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_split_beam")
	assert_eq(w.pattern.count, 2, "two beams per volley")
	assert_not_null(w.pattern.bullet, "the pattern carries its thin bolt")
	if w.pattern.bullet == null:
		return
	var bolt := w.pattern.bullet
	assert_true(bolt.visual_size.x > bolt.visual_size.y, "the bolt is thinner than it is long")
	assert_almost_eq(bolt.damage * w.pattern.count, 15.0, 0.001,
		"a split volley keeps the normal laser's total damage")
	assert_true(w.options_fire, "options copy the split beam")
	assert_ne(w.muzzle_vfx, &"", "split beam names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_split_beam_fires_two_angled_beams() -> void:
	var w := WeaponLibrary.get_weapon(&"split_beam")
	assert_not_null(w, "split_beam weapon exists")
	if w == null or w.pattern == null:
		return
	var p := w.pattern
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 2, "one heading per beam")
	var left := 0
	var right := 0
	for h in heads:
		if absf(h + 12.0) < 1.0:
			left += 1
		elif absf(h - 12.0) < 1.0:
			right += 1
	assert_eq(left, 1, "one beam angles up about -12 degrees")
	assert_eq(right, 1, "the other angles down about +12 degrees")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 2, "the volley spawns two beams")
	assert_eq(field.count(BulletField.Team.PLAYER), 2)
	var pool := field.pools[BulletField.Team.PLAYER]
	var up := 0
	var down := 0
	for i in 2:
		var angle := rad_to_deg(pool.vel[i].angle())
		if angle < 0.0:
			up += 1
		elif angle > 0.0:
			down += 1
	assert_eq(up, 1, "one beam travels upward")
	assert_eq(down, 1, "one beam travels downward")

	var laser := WeaponLibrary.get_weapon(&"laser")
	assert_not_null(laser, "normal laser exists for comparison")
	if laser != null:
		assert_lt(p.bullet.radius, laser.width, "each split bolt is thinner than the laser beam")


func test_split_beam_card_rewires_laser_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/split_beam.tres")
	assert_not_null(card, "split_beam card exists")
	if card == null:
		return
	assert_eq(card.id, &"split_beam")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Split Beam is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("laser_weapon", "")), "split_beam",
		"the card points the laser slot at split_beam")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("laser_weapon"), "split_beam", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"laser"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"split_beam", "the LASER slot now grants the split beam")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"split_beam", "the rewired weapon loads")
