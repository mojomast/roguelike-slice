extends GutTest
## WPN-13: Hemo Lance, a data-only LASER-slot beam variant. It is narrow
## (about 0.6x the laser's width) and hits harder per tick while keeping the
## laser's damage per second, and its Uncommon untagged card rewires the slot.

const LAYOUT := preload("res://data/power_bar/classic.tres")


func test_hemo_lance_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"hemo_lance")
	assert_not_null(w, "hemo_lance weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"hemo_lance")
	assert_eq(w.display_name, "Hemo Lance")
	assert_ne(w.beam_vfx, &"", "the lance names a beam VFX")
	assert_true(VFX.has_def(w.beam_vfx), "beam VFX '%s' exists" % w.beam_vfx)
	assert_ne(w.impact_vfx, &"", "the lance names an impact VFX")
	assert_true(VFX.has_def(w.impact_vfx), "impact VFX '%s' exists" % w.impact_vfx)


func test_hemo_lance_is_a_narrow_hard_hitting_beam() -> void:
	var w := WeaponLibrary.get_weapon(&"hemo_lance")
	var laser := WeaponLibrary.get_weapon(&"laser")
	assert_not_null(w, "hemo_lance weapon exists")
	assert_not_null(laser, "laser weapon exists")
	if w == null or laser == null:
		return
	assert_eq(w.kind, WeaponDef.Kind.BEAM, "hemo lance is a beam")
	assert_eq(w.essence, &"beam", "the lance carries the under-represented beam essence")
	assert_almost_eq(w.width, laser.width * 0.6, 0.01, "about 0.6x the laser's width")
	assert_lt(w.width, laser.width, "the lance is narrower than the laser")
	assert_gt(w.damage, laser.damage, "the lance hits harder per tick")
	assert_lt(w.damage, laser.damage * 1.25, "its damage per second stays about the laser's")
	assert_gt(w.damage, laser.damage * 0.9, "its damage per second stays about the laser's")
	assert_eq(w.beam_vfx, laser.beam_vfx, "the lance reuses the laser beam renderer")
	assert_eq(w.impact_vfx, laser.impact_vfx, "the lance reuses the laser impact sparks")


func test_hemo_lance_card_rewires_the_laser_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/hemo_lance.tres")
	assert_not_null(card, "hemo_lance card exists")
	if card == null:
		return
	assert_eq(card.id, &"hemo_lance")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Hemo Lance is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("laser_weapon", "")), "hemo_lance",
		"the card points the laser slot at hemo_lance")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("laser_weapon"), "hemo_lance", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"laser"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"hemo_lance", "the LASER slot now grants the hemo lance")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"hemo_lance", "the rewired weapon loads")
