extends GutTest
## WPN-12: Synapse Chain, a data-only CHAIN weapon variant. It reaches further
## than the arc deck but hits a little softer, so its damage per second stays
## close to arc. The Uncommon untagged card rewires the DOUBLE slot.

const LAYOUT := preload("res://data/power_bar/classic.tres")
const ARC := preload("res://data/weapons/arc.tres")


func test_synapse_chain_loads() -> void:
	var w := WeaponLibrary.get_weapon(&"synapse_chain")
	assert_not_null(w, "synapse_chain weapon exists")
	if w == null:
		return
	assert_eq(w.id, &"synapse_chain")
	assert_eq(w.display_name, "Synapse Chain")
	assert_eq(w.essence, &"arc", "the weapon carries a real essence")
	assert_true(w.options_fire, "options copy the synapse chain")
	assert_ne(w.beam_vfx, &"", "synapse chain names a beam VFX")
	assert_true(VFX.has_def(w.beam_vfx), "beam VFX '%s' exists" % w.beam_vfx)
	assert_ne(w.impact_vfx, &"", "synapse chain names an impact VFX")
	assert_true(VFX.has_def(w.impact_vfx), "impact VFX '%s' exists" % w.impact_vfx)


func test_synapse_chain_is_an_arc_kind_with_longer_chains() -> void:
	var w := WeaponLibrary.get_weapon(&"synapse_chain")
	assert_not_null(w, "synapse_chain weapon exists")
	if w == null:
		return
	assert_eq(w.kind, WeaponDef.Kind.CHAIN, "synapse chain hops like the arc deck")
	assert_eq(w.kind, ARC.kind, "same kind as arc")
	assert_almost_eq(w.chain_range, ARC.chain_range * 1.4, 1.0,
		"chain range is about 1.4x arc")
	assert_gt(w.chain_range, ARC.chain_range, "synapse chain jumps further")
	assert_gte(w.chain_hops, ARC.chain_hops, "at least as many hops as arc")
	assert_lt(w.damage, ARC.damage, "it hits a bit softer than arc")

	var dps := w.damage / w.cooldown
	var arc_dps := ARC.damage / ARC.cooldown
	assert_almost_eq(dps, arc_dps, arc_dps * 0.05,
		"damage per second stays close to arc")


func test_synapse_chain_card_rewires_its_slot() -> void:
	var card: UpgradeDef = load("res://data/upgrades/synapse_chain.tres")
	assert_not_null(card, "synapse_chain card exists")
	if card == null:
		return
	assert_eq(card.id, &"synapse_chain")
	assert_eq(card.rarity, UpgradeDef.Rarity.UNCOMMON, "Synapse Chain is Uncommon")
	assert_false("weapon" in card.tags, "the card must not join the seeded weapon draft")
	assert_eq(String(card.effects.get("double_weapon", "")), "synapse_chain",
		"the card points the double slot at synapse_chain")
	var rules := RuleSet.from_upgrades([card])
	assert_eq(rules.s("double_weapon"), "synapse_chain", "drafting applies the rewire")
	var bar := PowerBar.new(LAYOUT, rules)
	bar.levels[&"double"] = 1
	var id := bar.weapon_for_group(&"main", "shot_weapon")
	assert_eq(id, &"synapse_chain", "the DOUBLE slot now grants the synapse chain")
	assert_eq(WeaponLibrary.get_weapon(id).id, &"synapse_chain", "the rewired weapon loads")
