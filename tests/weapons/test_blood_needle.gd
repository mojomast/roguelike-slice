extends GutTest
## WPN-10: Blood Needle, a data-only SHOT-slot variant. Each volley fires a
## tight three-needle fan of thin, fast rounds, and the Uncommon untagged card
## rewires the main shot.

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


func test_blood_needle_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"blood_needle")
	assert_not_null(w, "blood_needle weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"blood_needle")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "blood needle is a projectile weapon")
	assert_not_null(w.pattern, "blood needle fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_blood_needle")
	assert_eq(w.pattern.count, 3, "a tight three-needle fan")
	assert_not_null(w.pattern.bullet, "the pattern carries its own thin needle")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, &"player_blood_needle_bullet")
	assert_lt(w.pattern.bullet.damage, SHOT.damage, "each needle is weaker than a normal shot")
	assert_lt(w.damage, SHOT_WEAPON.damage, "the weapon reports the weaker per-needle damage")
	assert_true(w.options_fire, "options copy the blood needle")
	assert_ne(w.muzzle_vfx, &"", "blood needle names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_blood_needle_fires_fast_thin_needles() -> void:
	var w := WeaponLibrary.get_weapon(&"blood_needle")
	assert_not_null(w, "blood_needle weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	var shot_pattern := SHOT_WEAPON.pattern
	assert_gt(p.speed, shot_pattern.speed, "needles travel faster than a normal shot")
	assert_lt(w.cooldown, SHOT_WEAPON.cooldown, "the stream is more rapid than a normal shot")
	assert_lt(b.radius, SHOT.radius, "the needles have a thinner hitbox")
	assert_lt(b.visual_size.y, SHOT.visual_size.y, "the needles are drawn thinner")
	var needles := float(p.count)
	var needle_dps := needles * b.damage / w.cooldown
	var shot_dps := SHOT_WEAPON.damage / SHOT_WEAPON.cooldown
	assert_almost_eq(needle_dps, shot_dps, shot_dps * 0.1,
		"three weaker needles keep about the normal shot DPS")

	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 3, "one heading per needle")
	var lo := INF
	var hi := -INF
	for h in heads:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	assert_almost_eq(hi - lo, 6.0, 0.01, "the fan spans about six degrees")
	assert_almost_eq(lo, -3.0, 0.01, "the left needle is three degrees off forward")
	assert_almost_eq(hi, 3.0, 0.01, "the right needle is three degrees off forward")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 3, "the volley spawns three needles")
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
		if pool.pos[i].y > origin.y:
			moved_down += 1
		elif pool.pos[i].y < origin.y:
			moved_up += 1
	assert_eq(moved_forward, 3, "every needle travels forward")
	assert_eq(moved_up, 1, "one needle fans up")
	assert_eq(moved_down, 1, "one needle fans down")


func test_blood_needle_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/blood_needle.tres")
	assert_not_null(card, "blood_needle card exists")
	if card == null:
		return
	assert_eq(card.id, &"blood_needle")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Blood Needle is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "blood_needle",
		"the card points the SHOT slot at blood_needle")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "blood_needle", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"blood_needle", "the main shot now grants the blood needle")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"blood_needle", "the rewired weapon loads")
