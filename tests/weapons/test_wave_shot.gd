extends GutTest
## WPN-6: the Wave Shot. One wide bullet per shot weaves in a large sine, and
## the Wave Shot card rewires the SHOT slot.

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


func test_wave_shot_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"wave")
	assert_not_null(w, "wave weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"wave")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "wave is a projectile weapon")
	assert_not_null(w.pattern, "wave fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_wave")
	assert_eq(w.pattern.count, 1, "one bullet per shot")
	assert_false(w.pattern.bullet.pierce, "the wave does not pierce")
	assert_gt(w.damage, SHOT.damage, "wave hits harder than the basic shot")
	assert_gt(w.pattern.bullet.visual_size.x, SHOT.visual_size.x, "the wave bullet is wider")
	var base := WeaponLibrary.get_weapon(&"shot")
	assert_not_null(base, "the basic shot exists for comparison")
	if base != null:
		assert_gt(w.cooldown, base.cooldown, "wave fires slower than the basic shot")
	assert_ne(w.muzzle_vfx, &"", "wave names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_wave_shot_bullets_weave() -> void:
	var w := WeaponLibrary.get_weapon(&"wave")
	assert_not_null(w, "wave weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var pattern := w.pattern
	var bullet := pattern.bullet
	assert_almost_eq(bullet.wave_amplitude, 40.0, 0.001, "large weave amplitude")
	assert_almost_eq(bullet.wave_frequency, 2.0, 0.001, "weave frequency")

	var origin := Vector2(300, 300)
	assert_eq(PatternRunner.fire(pattern, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 1, "the volley spawns one bullet")
	assert_eq(field.count(BulletField.Team.PLAYER), 1)
	var pool := field.pools[BulletField.Team.PLAYER]
	assert_almost_eq(pool.pos[0].y, origin.y, 0.001, "the shot starts on the firing line")

	# A quarter of the cycle later the bullet sits at the wave's peak.
	var steps := 7
	for i in steps:
		field.step(1.0 / 60.0)
	var t := float(steps) / 60.0
	var expected := bullet.wave_amplitude * sin(TAU * bullet.wave_frequency * t)
	assert_gt(absf(expected), bullet.wave_amplitude * 0.9, "the sample is near the peak")
	assert_almost_eq(absf(pool.pos[0].y - origin.y), absf(expected), 0.05,
		"the bullet weaves off the line")
	assert_gt(pool.pos[0].x, origin.x + 10.0, "the bullet still travels forward")


func test_wave_shot_card_rewires_shot_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/wave_shot.tres")
	assert_not_null(card, "wave_shot card exists")
	if card == null:
		return
	assert_eq(card.id, &"wave_shot")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Wave Shot is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "wave",
		"the card points the shot slot at wave")

	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "wave", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	assert_eq(bar.weapon_for_group(&"main", "shot_weapon"), &"wave",
		"the SHOT slot now grants the wave")
	assert_eq(WeaponLibrary.get_weapon(&"wave").id, &"wave", "the rewired weapon loads")
