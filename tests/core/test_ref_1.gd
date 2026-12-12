extends GutTest
## REF-1 contract tests: extracted run-flow helpers stay pure and keep the
## controller's progression, reward and scoring behaviour unchanged.


func test_rules_with_modifier_patches_a_copy() -> void:
	var base := RuleSet.new()
	var modifier := ModifierDef.new()
	modifier.id = &"test_modifier"
	modifier.effects = {"score_mult": 1.25, "capsule_drop_bonus": 0.2}
	var patched := RunFlowHelpers.rules_with_modifier(base, modifier)
	assert_ne(patched, base)
	assert_almost_eq(patched.f("score_mult"), 1.25, 0.0001)
	assert_almost_eq(patched.f("capsule_drop_bonus"), 0.2, 0.0001)
	assert_almost_eq(base.f("score_mult"), 1.0, 0.0001, "base rules are not mutated")
	assert_same(RunFlowHelpers.rules_with_modifier(base, null), base, "empty modifiers reuse the base rules")


func test_autoplay_pick_prefers_weapon_cards() -> void:
	var power := UpgradeDef.new()
	power.id = &"power_card"
	power.rarity = UpgradeDef.Rarity.RARE
	power.tags = PackedStringArray(["power"])
	var weapon := UpgradeDef.new()
	weapon.id = &"weapon_card"
	weapon.rarity = UpgradeDef.Rarity.COMMON
	weapon.tags = PackedStringArray(["weapon"])
	var offer: Array[UpgradeDef] = [power, weapon]
	assert_same(RunFlowHelpers.autoplay_pick(offer), weapon)


func test_apply_upgrade_choice_returns_lives_gained() -> void:
	var run := RunState.new(12)
	var extra_ship := UpgradeDef.new()
	extra_ship.id = &"test_extra_ship"
	extra_ship.effects = {"extra_lives": 1}
	var other := UpgradeDef.new()
	other.id = &"test_other"
	var offer: Array[UpgradeDef] = [other, extra_ship]
	assert_eq(RunFlowHelpers.apply_upgrade_choice(run, offer, extra_ship.id), 1)
	assert_eq(run.upgrade_ids, [extra_ship.id] as Array[StringName])
	assert_eq(RunFlowHelpers.apply_upgrade_choice(run, offer, &"missing"), 0, "unknown ids grant nothing")


func test_invalid_route_choice_falls_back_to_first_offer() -> void:
	var run := RunState.new(42)
	var offer := run.offered_routes()
	assert_gt(offer.size(), 0)
	var chosen := RunFlowHelpers.choose_route_or_first(run, &"missing_route", offer)
	assert_same(chosen, offer[0])
	assert_same(run.current_route, offer[0])
	assert_eq(run.visited_route_ids[run.visited_route_ids.size() - 1], offer[0].id)
