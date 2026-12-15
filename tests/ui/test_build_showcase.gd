extends GutTest


func _card() -> UpgradeDef:
	var card := UpgradeDef.new()
	card.id = &"test_option"
	card.display_name = "Wingman"
	card.effects = {"max_options": 1}
	return card


func test_preview_uses_target_slot_and_never_installs_a_card() -> void:
	var rack := WeaponRack.new()
	var card := _card()
	rack.install(1, card)
	assert_string_contains(BuildShowcase.comparison(rack.current(), card), "3 → 4")
	assert_eq(BuildShowcase.comparison(rack.slots[1], card), "Already installed")
	card.stackable = true
	assert_string_contains(BuildShowcase.comparison(rack.slots[1], card), "4 → 5")
	assert_eq(rack.slots[1].upgrades.size(), 1)
	assert_true(rack.current().upgrades.is_empty())


func test_results_include_parked_gun_weave_and_highest_synergy_tier() -> void:
	var rack := WeaponRack.new()
	rack.install(1, _card())
	rack.current().summary = "Sun Lance"
	var relics := RelicInventory.new()
	for i in 4:
		relics.add({"id": "item%d" % i, "tags": ["speed"]})
	var results := BuildShowcase.lines(rack, relics)
	assert_string_contains(results[0], "Sun Lance")
	assert_string_contains(results[1], "Wingman")
	assert_string_contains(results[2], "Speed T2")
	assert_false(results[2].contains("T1"))
