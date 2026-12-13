extends GutTest
## TYP-12A contract tests: the typing-mode combo reward table is pure data and
## TypingRewards grants each reached tier exactly once per segment.


const TIER_COUNT := 5
const EXPECTED_BANNERS: Array[String] = ["WARM", "HOT", "BLAZING", "INFERNO", "TRANSCENDENT"]
const EXPECTED_ABILITY_WORDS: Array[String] = ["mend", "purge", "slow", "lance", "surge", "echo"]
const ABILITIES_PATH := "res://data/typing/words/abilities.tres"


func test_five_tier_resources_load() -> void:
	var table := TypingRewards.load_table()
	assert_eq(table.size(), TIER_COUNT, "exactly five tier resources load")
	for i in table.size():
		var def: TypingRewardDef = table[i]
		assert_not_null(def, "tier file %d holds a TypingRewardDef" % (i + 1))
		if def == null:
			continue
		assert_eq(def.tier, i + 1, "tier files load in ascending tier order")
		if i < EXPECTED_BANNERS.size():
			assert_eq(def.banner, EXPECTED_BANNERS[i], "tier %d banner is %s" % [i + 1, EXPECTED_BANNERS[i]])
		assert_false(def.rewards.is_empty(), "tier %d lists at least one reward" % (i + 1))
		for reward in def.rewards:
			var kind := int(reward.get("kind", -1))
			assert_between(kind, TypingRewardDef.Kind.BANNER, TypingRewardDef.Kind.MULT_BOOST,
				"tier %d reward kind is inside the Kind enum" % (i + 1))


func test_reaching_a_tier_grants_its_rewards_once() -> void:
	var tracker := TypingRewards.new()
	assert_eq(tracker.granted_tiers(), PackedInt32Array(), "a fresh tracker granted nothing")
	var first := tracker.on_tier_changed(0, 1)
	assert_eq(first.size(), 1, "reaching tier 1 grants one reward")
	if first.size() == 1:
		assert_eq(first[0].tier, 1, "the granted reward is tier 1")
	var again := tracker.on_tier_changed(1, 1)
	assert_eq(again.size(), 0, "staying on tier 1 grants nothing more")
	var second := tracker.on_tier_changed(1, 2)
	assert_eq(second.size(), 1, "reaching tier 2 grants one reward")
	if second.size() == 1:
		assert_eq(second[0].tier, 2, "the granted reward is tier 2")
	var replay := tracker.on_tier_changed(0, 2)
	assert_eq(replay.size(), 0, "a tier already granted is never granted again")
	assert_eq(tracker.granted_tiers(), PackedInt32Array([1, 2]),
		"the tracker remembers exactly the granted tiers")


func test_jumping_two_tiers_grants_both() -> void:
	var tracker := TypingRewards.new()
	var jumped := tracker.on_tier_changed(1, 3)
	assert_eq(jumped.size(), 2, "a two-tier jump grants both tiers crossed")
	if jumped.size() == 2:
		assert_eq(jumped[0].tier, 2, "the first granted tier is 2")
		assert_eq(jumped[1].tier, 3, "the second granted tier is 3")
	assert_eq(tracker.granted_tiers(), PackedInt32Array([2, 3]),
		"granted tiers are recorded in order")
	var climb := tracker.on_tier_changed(3, 5)
	assert_eq(climb.size(), 2, "jumping into tier 5 grants tiers 4 and 5")
	if climb.size() == 2:
		assert_eq(climb[0].tier, 4, "the jump grants tier 4")
		assert_eq(climb[1].tier, 5, "the jump grants tier 5")


func test_dropping_a_tier_grants_nothing() -> void:
	var tracker := TypingRewards.new()
	var climb := tracker.on_tier_changed(0, 3)
	assert_eq(climb.size(), 3, "climbing to tier 3 grants tiers 1-3")
	var drop := tracker.on_tier_changed(3, 1)
	assert_eq(drop.size(), 0, "dropping from tier 3 to tier 1 grants nothing")
	var flat := tracker.on_tier_changed(2, 2)
	assert_eq(flat.size(), 0, "holding a tier grants nothing")
	var back := tracker.on_tier_changed(1, 3)
	assert_eq(back.size(), 0, "climbing back through granted tiers grants nothing")
	assert_eq(tracker.granted_tiers(), PackedInt32Array([1, 2, 3]),
		"a drop never removes or re-adds granted tiers")


func test_rewards_reset_for_a_new_segment() -> void:
	var tracker := TypingRewards.new()
	assert_eq(tracker.on_tier_changed(0, 2).size(), 2, "the first segment grants tiers 1 and 2")
	assert_eq(tracker.granted_tiers(), PackedInt32Array([1, 2]), "both tiers are recorded")
	tracker.reset()
	assert_eq(tracker.granted_tiers(), PackedInt32Array(), "reset clears the granted tiers")
	var fresh := tracker.on_tier_changed(0, 2)
	assert_eq(fresh.size(), 2, "a new segment grants the tiers again")
	if fresh.size() == 2:
		assert_eq(fresh[0].tier, 1, "the new segment re-grants tier 1")
		assert_eq(fresh[1].tier, 2, "the new segment re-grants tier 2")


func test_ability_words_come_from_the_abilities_bank() -> void:
	var words := TypingRewards.ability_words()
	assert_eq(words, PackedStringArray(EXPECTED_ABILITY_WORDS),
		"the table's unique ability words keep table order")
	var bank: Resource = load(ABILITIES_PATH)
	assert_true(bank is WordBankDef, "the abilities bank loads")
	if not bank is WordBankDef:
		return
	var bank_words: PackedStringArray = (bank as WordBankDef).ability_words
	assert_eq(words.size(), EXPECTED_ABILITY_WORDS.size(), "every ability word is unique")
	for word in words:
		assert_true(bank_words.has(word), "ability word %s exists in the abilities bank" % word)


func test_shield_amounts_match_the_design() -> void:
	var table := TypingRewards.load_table()
	var by_tier := {}
	for def in table:
		by_tier[def.tier] = def
	for tier in TIER_COUNT:
		assert_true(by_tier.has(tier + 1), "tier %d is present" % (tier + 1))
	if not by_tier.has(2) or not by_tier.has(4):
		return
	var tier_2: TypingRewardDef = by_tier[2]
	var tier_4: TypingRewardDef = by_tier[4]
	assert_eq(_amounts(tier_2, TypingRewardDef.Kind.SHIELD), [1],
		"tier 2 grants one shield hit")
	assert_eq(_amounts(tier_4, TypingRewardDef.Kind.SHIELD), [1],
		"tier 4 grants one shield hit")
	var shield_total := 0
	for tier in TIER_COUNT:
		if not by_tier.has(tier + 1):
			continue
		var def: TypingRewardDef = by_tier[tier + 1]
		shield_total += _sum(_amounts(def, TypingRewardDef.Kind.SHIELD))
	assert_eq(shield_total, 2, "only tiers 2 and 4 grant shield hits, one each")
	if by_tier.has(5):
		var tier_5: TypingRewardDef = by_tier[5]
		assert_eq(_amounts(tier_5, TypingRewardDef.Kind.MULT_BOOST), [25],
			"tier 5 grants a 25 percent mult boost")


func _amounts(def: TypingRewardDef, kind: int) -> Array[int]:
	var out: Array[int] = []
	for reward in def.rewards:
		if int(reward.get("kind", -1)) == kind:
			out.append(int(reward.get("amount", 0)))
	return out


func _sum(values: Array[int]) -> int:
	var total := 0
	for value in values:
		total += value
	return total
