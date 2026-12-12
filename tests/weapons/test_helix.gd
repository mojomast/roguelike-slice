extends GutTest
## WPN-4: the Helix weapon. Two shots weave across the firing line in
## opposite phase, wave motion is off by default, and Helix Coil rewires the
## LASER slot.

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


func test_wave_motion_default_off() -> void:
	var def := BulletDef.new()
	assert_eq(def.wave_amplitude, 0.0, "new bullets do not weave")
	assert_eq(def.wave_frequency, 0.0, "new bullets have no weave frequency")
	assert_eq(SHOT.wave_amplitude, 0.0, "shipped bullets keep wave motion off")

	var origin := Vector2(200, 300)
	var velocity := Vector2(300, 0)
	assert_true(field.spawn(SHOT, origin, velocity, BulletField.Team.PLAYER))
	for i in 30:
		field.step(1.0 / 60.0)
	var pool := field.pools[BulletField.Team.PLAYER]
	assert_eq(pool.count, 1, "the bullet survives the half second")
	assert_almost_eq(pool.pos[0].x, origin.x + velocity.x * 0.5, 0.01, "travels at its speed")
	assert_almost_eq(pool.pos[0].y, origin.y, 0.001, "no lateral motion")


func test_helix_bullets_weave_in_opposite_phase() -> void:
	var weapon := WeaponLibrary.get_weapon(&"helix")
	assert_not_null(weapon, "helix weapon exists")
	if weapon == null:
		return
	assert_eq(weapon.kind, WeaponDef.Kind.PROJECTILE, "helix is a projectile weapon")
	assert_not_null(weapon.pattern, "helix fires a pattern")
	if weapon.pattern == null:
		return
	var pattern := weapon.pattern
	assert_eq(pattern.id, &"player_helix")
	assert_eq(pattern.count, 2, "two shots per volley")
	assert_not_null(pattern.bullet, "the helix names a bullet")
	if pattern.bullet == null:
		return
	assert_almost_eq(pattern.bullet.wave_amplitude, 26.0, 0.001, "weave amplitude")
	assert_almost_eq(pattern.bullet.wave_frequency, 3.0, 0.001, "weave frequency")
	assert_almost_eq(pattern.bullet.wave_phase_step, PI, 0.001, "paired shots are half a cycle apart")
	assert_gt(pattern.bullet.damage, SHOT.damage, "helix hits harder than the basic shot")

	var origin := Vector2(300, 300)
	assert_eq(PatternRunner.fire(pattern, field, BulletField.Team.PLAYER, origin,
		origin + Vector2.RIGHT * 100.0), 2, "the volley spawns both bullets")
	assert_eq(field.count(BulletField.Team.PLAYER), 2)
	var pool := field.pools[BulletField.Team.PLAYER]
	assert_almost_eq(pool.pos[0].y, pool.pos[1].y, 0.001, "the pair starts on the firing line")

	for i in 5:
		field.step(1.0 / 60.0)
	var t := 5.0 / 60.0
	var peak := pattern.bullet.wave_amplitude * sin(TAU * pattern.bullet.wave_frequency * t)
	var a := pool.pos[0].y - origin.y
	var b := pool.pos[1].y - origin.y
	assert_almost_eq(absf(a), absf(peak), 0.05, "the first shot reaches the wave peak")
	assert_almost_eq(absf(b), absf(peak), 0.05, "the second shot reaches the wave peak")
	assert_almost_eq(a, -b, 0.01, "the pair is always in opposite phase")
	assert_gt(pool.pos[0].x, origin.x + 10.0, "the pair still travels forward")


func test_helix_coil_rewires_laser_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/helix_coil.tres")
	assert_not_null(card, "helix_coil card exists")
	if card == null:
		return
	assert_eq(card.id, &"helix_coil")
	assert_eq(card.rarity, UpgradeDef.Rarity.RARE, "Helix Coil is Rare")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("laser_weapon", "")), "helix",
		"the card points the laser slot at helix")

	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("laser_weapon"), "helix", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"laser"] = 1
	assert_eq(bar.weapon_for_group(&"main", "shot_weapon"), &"helix",
		"the LASER slot now grants the helix")
	assert_eq(WeaponLibrary.get_weapon(&"helix").id, &"helix", "the rewired weapon loads")
