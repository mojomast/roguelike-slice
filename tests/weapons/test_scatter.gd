extends GutTest
## WPN-3: the Scatter shotgun. Seven pellets in a wide fan, slower than the
## double so its reach stays short, and Scatter Rounds rewires the DOUBLE slot.

const LAYOUT := preload("res://data/power_bar/classic.tres")


func test_scatter_weapon_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"scatter")
	assert_not_null(w, "scatter weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"scatter")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "scatter is a projectile weapon")
	assert_not_null(w.pattern, "scatter fires a pattern")
	if w.pattern != null:
		assert_eq(w.pattern.id, &"player_scatter")
	assert_almost_eq(w.cooldown, 0.55, 0.001, "shotgun cadence")
	assert_almost_eq(w.damage, 0.7, 0.001, "damage per pellet")
	assert_true(w.options_fire, "options copy the scatter")
	assert_ne(w.muzzle_vfx, &"", "scatter names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_scatter_pattern_is_a_wide_fan() -> void:
	var p: PatternDef = load("res://data/patterns/player_scatter.tres")
	assert_not_null(p, "player_scatter pattern exists")
	if p == null:
		return
	assert_eq(p.id, &"player_scatter")
	assert_eq(p.shape, PatternDef.Shape.FAN, "scatter is a fan")
	assert_eq(p.count, 7, "seven pellets")
	assert_gte(p.spread_deg, 45.0, "the fan is wide")
	assert_not_null(p.bullet, "the scatter reuses a bullet def")
	if p.bullet == null:
		return
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 7, "one heading per pellet")
	assert_almost_eq(heads[heads.size() - 1] - heads[0], p.spread_deg, 0.01,
		"outer pellets span the full fan")
	assert_almost_eq((heads[0] + heads[heads.size() - 1]) * 0.5, 0.0, 0.01,
		"the fan is centred forward")
	for h in heads:
		assert_true(absf(h) <= p.spread_deg * 0.5 + 0.01, "every pellet stays inside the fan")
	var spread: PatternDef = load("res://data/patterns/player_spread.tres")
	assert_not_null(spread, "player_spread exists as a range reference")
	if spread != null and spread.bullet != null:
		var scatter_reach := p.speed * p.bullet.lifetime
		var double_reach := spread.speed * spread.bullet.lifetime
		assert_lt(scatter_reach, double_reach, "scatter reach is shorter than the double")


func test_scatter_rounds_rewires_double_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/scatter_rounds.tres")
	assert_not_null(card, "scatter_rounds card exists")
	if card == null:
		return
	assert_eq(card.id, &"scatter_rounds")
	assert_true("weapon" in card.tags, "the card is tagged as a weapon rewire")
	assert_eq(String(card.effects.get("double_weapon", "")), "scatter",
		"the card points the double slot at scatter")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("double_weapon"), "scatter", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"double"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"scatter", "the DOUBLE slot now grants the scatter")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"scatter", "the rewired weapon loads")
