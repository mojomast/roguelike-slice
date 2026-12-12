extends GutTest
## WPN-11: Clot Bomb, a data-only MISSILE-slot variant. A slow, lightly homing
## heavy glob with a big blast and a long cooldown, tuned to the Photon
## Torpedo's damage per second. The Uncommon untagged card rewires the
## MISSILE slot the same way the Mine Layer card does.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const PHOTON := preload("res://data/weapons/missile_photon.tres")


func test_clot_bomb_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"clot_bomb")
	assert_not_null(w, "clot_bomb weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"clot_bomb")
	assert_eq(w.kind, WeaponDef.Kind.MISSILE, "clot bomb is a missile-slot weapon")
	assert_eq(w.essence, &"blast", "the glob carries the blast essence")
	assert_ne(w.muzzle_vfx, &"", "clot bomb names a muzzle launch")
	assert_true(VFX.has_def(w.muzzle_vfx), "muzzle VFX '%s' exists" % w.muzzle_vfx)
	assert_ne(w.trail_vfx, &"", "clot bomb names a trail")
	assert_true(VFX.has_def(w.trail_vfx), "trail VFX '%s' exists" % w.trail_vfx)
	assert_ne(w.impact_vfx, &"", "clot bomb names an impact")
	assert_true(VFX.has_def(w.impact_vfx), "impact VFX '%s' exists" % w.impact_vfx)


func test_clot_bomb_is_a_slow_heavy_missile() -> void:
	var w := WeaponLibrary.get_weapon(&"clot_bomb")
	var photon := WeaponLibrary.get_weapon(&"missile_photon")
	assert_not_null(w, "clot_bomb weapon exists")
	assert_not_null(photon, "missile_photon weapon exists")
	if w == null or photon == null:
		return
	assert_lt(w.missile_speed, photon.missile_speed, "the glob is slower than the photon")
	assert_lt(w.missile_turn, photon.missile_turn, "the glob only lightly homes")
	assert_gt(w.missile_blast_radius, photon.missile_blast_radius, "the glob has a bigger blast")
	assert_gt(w.cooldown, photon.cooldown, "the glob fires less often")
	assert_gt(w.damage, photon.damage, "each glob hits harder")
	assert_gt(w.missile_lifetime, photon.missile_lifetime, "the glob lingers on screen")
	var dps := w.damage / w.cooldown
	var photon_dps := photon.damage / photon.cooldown
	assert_almost_eq(dps, photon_dps, photon_dps * 0.1, "DPS stays close to the photon")


func test_clot_bomb_card_rewires_missile_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/clot_bomb.tres")
	assert_not_null(card, "clot_bomb card exists")
	if card == null:
		return
	assert_eq(card.id, &"clot_bomb")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Clot Bomb is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("missile_weapon", "")), "clot_bomb",
		"the card points the missile slot at clot_bomb")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("missile_weapon"), "clot_bomb", "drafting applies the rewire")
	var weapons := WeaponSystem.new()
	add_child_autofree(weapons)
	var base_bar := PowerBar.new(LAYOUT)
	base_bar.levels[&"missile"] = 1
	assert_eq(weapons.missile_weapon(base_bar).id, &"missile", "the stock missile slot")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"missile"] = 1
	var id := weapons.missile_weapon(bar).id
	assert_eq(id, &"clot_bomb", "the MISSILE slot now grants the clot bomb")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"clot_bomb", "the rewired weapon loads")
	var keys: ArtKeyMap = load("res://data/art/level1_keys.tres")
	assert_not_null(keys, "the level 1 key map exists")
	if keys != null:
		var icon := PackedStringArray(keys.aliases.get("card_icon_clot_bomb", PackedStringArray()))
		assert_has(icon, "mut_scatter_rounds", "the card reuses the scatter rounds icon")
