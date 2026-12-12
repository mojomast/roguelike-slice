extends GutTest
## WPN-15: Splat Shotgun, a data-only SHOT-slot variant. Each trigger fires a
## short-range fan of five small paint pellets that brake as they fly, and the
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


func test_splat_shotgun_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"splat_shotgun")
	assert_not_null(w, "splat_shotgun weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"splat_shotgun")
	assert_eq(w.kind, WeaponDef.Kind.PROJECTILE, "splat shotgun is a projectile weapon")
	assert_ne(w.essence, &"", "the gun carries a real essence")
	assert_not_null(FusionLibrary.essence(StringName(w.essence)), "the essence exists")
	assert_not_null(w.pattern, "splat shotgun fires a pattern")
	if w.pattern == null:
		return
	assert_eq(w.pattern.id, &"player_splat_shotgun")
	assert_eq(w.pattern.count, 5, "a five-pellet fan")
	assert_not_null(w.pattern.bullet, "the pattern carries its own pellets")
	if w.pattern.bullet == null:
		return
	assert_eq(w.pattern.bullet.id, &"player_splat_shotgun_bullet")
	assert_lt(w.pattern.bullet.damage, SHOT.damage, "each pellet is weaker than a normal shot")
	assert_lt(w.damage, SHOT_WEAPON.damage, "the weapon reports the weaker per-pellet damage")
	assert_true(w.options_fire, "options copy the splat shotgun")
	assert_ne(w.muzzle_vfx, &"", "splat shotgun names a muzzle flash")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)


func test_splat_shotgun_fires_slow_heavy_piercing_slugs() -> void:
	var w := WeaponLibrary.get_weapon(&"splat_shotgun")
	assert_not_null(w, "splat_shotgun weapon exists")
	if w == null or w.pattern == null or w.pattern.bullet == null:
		return
	var p := w.pattern
	var b := p.bullet
	var shot_pattern := SHOT_WEAPON.pattern
	assert_lt(p.speed, shot_pattern.speed, "the pellets leave slower than a normal shot")
	assert_gt(w.cooldown, SHOT_WEAPON.cooldown, "the fan costs a longer cooldown")
	assert_lt(b.radius, SHOT.radius, "each pellet has a smaller hitbox")
	assert_lt(b.visual_size.x, SHOT.visual_size.x, "the pellets are drawn smaller")
	assert_lt(b.accel, 0.0, "the pellets brake as they fly")
	assert_lt(b.lifetime, SHOT.lifetime, "the splat falls short of a normal shot's range")
	var pellet_dps := float(p.count) * b.damage / w.cooldown
	var shot_dps := SHOT_WEAPON.damage / SHOT_WEAPON.cooldown
	assert_almost_eq(pellet_dps, shot_dps, shot_dps * 0.1,
		"five weaker pellets keep about the normal shot DPS")

	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 5, "one heading per pellet")
	var lo := INF
	var hi := -INF
	for h in heads:
		lo = minf(lo, h)
		hi = maxf(hi, h)
	assert_almost_eq(hi - lo, 30.0, 0.01, "the fan spans about thirty degrees")
	assert_almost_eq(lo, -15.0, 0.01, "the left pellet is fifteen degrees off forward")
	assert_almost_eq(hi, 15.0, 0.01, "the right pellet is fifteen degrees off forward")

	var origin := Vector2(600, 300)
	assert_eq(PatternRunner.fire(p, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 5, "the volley spawns five pellets")
	assert_eq(field.count(BulletField.Team.PLAYER), 5)
	var pool := field.pools[BulletField.Team.PLAYER]
	var spawned_speed := pool.vel[0].length()
	assert_almost_eq(spawned_speed, p.speed, 0.01, "the pellets launch at the pattern speed")
	var dt := 1.0 / 60.0
	for i in 2:
		field.step(dt)
	var moved_forward := 0
	var moved_up := 0
	var moved_down := 0
	for i in 5:
		if pool.pos[i].x > origin.x:
			moved_forward += 1
		if pool.pos[i].y > origin.y:
			moved_down += 1
		elif pool.pos[i].y < origin.y:
			moved_up += 1
	assert_eq(moved_forward, 5, "every pellet travels forward")
	assert_eq(moved_up, 2, "two pellets fan up")
	assert_eq(moved_down, 2, "two pellets fan down")
	var flying_speed := pool.vel[0].length()
	assert_lt(flying_speed, spawned_speed, "the pellets slow down in flight")
	assert_gte(flying_speed, b.min_speed, "the pellets never drop below their floor speed")


func test_splat_shotgun_card_rewires_main_weapon() -> void:
	var card: UpgradeDef = load("res://data/upgrades/splat_shotgun.tres")
	assert_not_null(card, "splat_shotgun card exists")
	if card == null:
		return
	assert_eq(card.id, &"splat_shotgun")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Splat Shotgun is Uncommon")
	assert_eq(card.rarity_name(), "Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("shot_weapon", "")), "splat_shotgun",
		"the card points the SHOT slot at splat_shotgun")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("shot_weapon"), "splat_shotgun", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"splat_shotgun", "the main shot now grants the splat shotgun")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"splat_shotgun", "the rewired weapon loads")
	var keys: ArtKeyMap = load("res://data/art/level1_keys.tres")
	assert_not_null(keys, "the level 1 key map exists")
	if keys != null:
		var icon := PackedStringArray(keys.aliases.get("card_icon_splat_shotgun", PackedStringArray()))
		assert_has(icon, "mut_heavy_rounds", "the card reuses the heavy rounds icon")
