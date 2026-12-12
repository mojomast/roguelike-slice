extends GutTest
## WPN-5: the Mine Layer missile-slot variant. A data-only weapon that drops
## slow proximity mines: they drift backward-left, brake to a near stop,
## linger for about four seconds and hit hard in a wide radius. The Rare
## untagged card rewires the MISSILE slot at it.

const LAYOUT := preload("res://data/power_bar/classic.tres")


func test_mine_layer_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"mine_layer")
	assert_not_null(w, "mine_layer weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"mine_layer")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "the mine drops as a bullet pattern")
	assert_not_null(w.pattern, "mine_layer fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_mine_drop")
	assert_almost_eq(w.cooldown, 0.9, 0.001, "slow mine cadence")
	assert_almost_eq(w.damage, 3.0, 0.001, "heavy hit")
	assert_true(w.options_fire, "options lay mines too")
	assert_ne(w.muzzle_vfx, &"", "mine_layer names a muzzle launch")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)
	var b := w.pattern.bullet
	assert_not_null(b, "the mine pattern carries a bullet def")
	if b == null:
		return
	assert_almost_eq(b.damage, 3.0, 0.001, "the mine itself deals heavy damage")
	assert_gte(b.radius, 18.0, "the mine has a wide proximity radius")


func test_mine_layer_drops_slow_lingering_mines() -> void:
	var w := WeaponLibrary.get_weapon(&"mine_layer")
	assert_not_null(w, "mine_layer weapon exists")
	if w == null or w.pattern == null:
		return
	var p := w.pattern
	var b := p.bullet
	assert_not_null(b, "the mine pattern carries a bullet def")
	if b == null:
		return
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 1, "one mine per trigger")
	var heading: float = heads[0]
	assert_gt(heading, 135.0, "the mine drifts backward")
	assert_lt(heading, 180.0, "and drops down a little")
	assert_lt(p.speed, 300.0, "the mine drifts slowly")
	assert_lt(b.accel, 0.0, "negative accel brakes the mine")
	assert_lt(b.min_speed, p.speed, "braking stops near, not below, its min speed")
	assert_gte(b.lifetime, 3.5, "the mine lingers for about four seconds")
	assert_lte(b.lifetime, 5.0, "but not forever")

	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	add_child_autofree(field)
	var dt := 1.0 / 60.0
	var spawned := PatternRunner.fire(p, field, BulletField.Team.PLAYER, Vector2(400, 300),
		Vector2(400, 300))
	assert_eq(spawned, 1, "the pattern drops one mine")
	for i in 60:
		field.step(dt)
	assert_eq(field.count(BulletField.Team.PLAYER), 1, "the mine is still alive after a second")
	var pool := field.pools[BulletField.Team.PLAYER]
	var speed_now := pool.vel[0].length()
	assert_lt(speed_now, p.speed, "the mine decelerates")
	assert_gte(speed_now, b.min_speed - 0.001, "but never stalls completely")
	for i in int((b.lifetime - 1.1) / dt):
		field.step(dt)
	assert_eq(field.count(BulletField.Team.PLAYER), 1, "the mine is still armed near its lifetime")
	for i in int(0.3 / dt):
		field.step(dt)
	assert_eq(field.count(BulletField.Team.PLAYER), 0, "the mine expires after its lifetime")
	field.dispose()
	combat.dispose()


func test_mine_layer_card_rewires_missile_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/mine_layer.tres")
	assert_not_null(card, "mine_layer card exists")
	if card == null:
		return
	assert_eq(card.id, &"mine_layer")
	assert_eq(card.rarity, UpgradeDef.Rarity.RARE, "the card is Rare")
	assert_false("weapon" in card.tags, "the card stays untagged so drafts keep their picks")
	assert_eq(String(card.effects.get("missile_weapon", "")), "mine_layer",
		"the card points the missile slot at the mine layer")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("missile_weapon"), "mine_layer", "drafting applies the rewire")
	var weapons := WeaponSystem.new()
	add_child_autofree(weapons)
	var base_bar := PowerBar.new(LAYOUT)
	base_bar.levels[&"missile"] = 1
	assert_eq(weapons.missile_weapon(base_bar).id, &"missile", "the stock missile slot")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"missile"] = 1
	var id := weapons.missile_weapon(bar).id
	assert_eq(id, &"mine_layer", "the MISSILE slot now grants the mine layer")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"mine_layer", "the rewired weapon loads")
	var keys: ArtKeyMap = load("res://data/art/level1_keys.tres")
	assert_not_null(keys, "the level 1 key map exists")
	if keys != null:
		var icon := PackedStringArray(keys.aliases.get("card_icon_mine_layer", PackedStringArray()))
		assert_has(icon, "mut_mine_layer", "the card uses its own level 1 icon (ART-ICONS2)")
