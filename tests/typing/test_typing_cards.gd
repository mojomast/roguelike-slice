extends GutTest
## TYP-13 contract tests: the six typing-mode draft cards are data-only
## UpgradeDef .tres files under data/typing/cards. They never enter the normal
## data/upgrades pool, and every rule key they use has a classic default.

const CARD_DIR := "res://data/typing/cards"
const TYPING_TAG := "typing"
const ID_PREFIX := "typing_"
const EXPECTED_CARD_COUNT := 6

const EXPECTED_IDS: Array[StringName] = [
	&"typing_homerow",
	&"typing_ink_wells",
	&"typing_backspace",
	&"typing_proofreader",
	&"typing_flow_state",
	&"typing_overclock",
]

const EXPECTED_EFFECTS := {
	&"typing_homerow": {"typing_mult_bonus": 0.5},
	&"typing_ink_wells": {"typing_chip_mult": 1.25},
	&"typing_backspace": {"typing_mistake_forgive": 1},
	&"typing_proofreader": {"typing_phrase_shield": 1},
	&"typing_flow_state": {"typing_combo_floor": 5},
	&"typing_overclock": {"typing_mult_bonus": 1.0, "typing_chip_mult": 1.5},
}

const EXPECTED_RARITY := {
	&"typing_homerow": UpgradeDef.Rarity.COMMON,
	&"typing_ink_wells": UpgradeDef.Rarity.COMMON,
	&"typing_backspace": UpgradeDef.Rarity.UNCOMMON,
	&"typing_proofreader": UpgradeDef.Rarity.UNCOMMON,
	&"typing_flow_state": UpgradeDef.Rarity.RARE,
	&"typing_overclock": UpgradeDef.Rarity.RARE,
}

const EXPECTED_GLYPH := {
	&"typing_homerow": "HR",
	&"typing_ink_wells": "IW",
	&"typing_backspace": "BK",
	&"typing_proofreader": "PR",
	&"typing_flow_state": "FS",
	&"typing_overclock": "OC",
}

const TYPING_DEFAULTS := {
	"typing_mult_bonus": 0.0,
	"typing_chip_mult": 1.0,
	"typing_phrase_shield": 0,
	"typing_mistake_forgive": 0,
	"typing_combo_floor": 0,
}


func test_six_cards_load_as_upgrade_defs() -> void:
	var cards := _load_cards()
	assert_eq(cards.size(), EXPECTED_CARD_COUNT, "every shipped typing card loads")
	var by_id := {}
	for card in cards:
		assert_not_null(card, "card is an UpgradeDef: %s" % card.resource_path)
		if card == null:
			continue
		assert_false(by_id.has(card.id), "card id %s is unique" % card.id)
		by_id[card.id] = card
	for id in EXPECTED_IDS:
		assert_true(by_id.has(id), "typing card %s exists" % id)
		if not by_id.has(id):
			continue
		var loaded: UpgradeDef = by_id[id]
		assert_eq(loaded.rarity, EXPECTED_RARITY[id], "%s has its documented rarity" % id)
		assert_eq(loaded.glyph, EXPECTED_GLYPH[id], "%s has its documented glyph" % id)


func test_card_ids_unique_and_prefixed() -> void:
	var cards := _load_cards()
	var seen := {}
	for card in cards:
		var card_id := String(card.id)
		assert_true(card_id.begins_with(ID_PREFIX), "%s starts with %s" % [card_id, ID_PREFIX])
		assert_false(seen.has(card_id), "%s appears once" % card_id)
		seen[card_id] = true
	for id in EXPECTED_IDS:
		assert_true(seen.has(String(id)), "%s is a shipped typing card" % id)
	assert_eq(seen.size(), EXPECTED_CARD_COUNT, "exactly six distinct typing cards")


func test_cards_are_tagged_typing() -> void:
	for card in _load_cards():
		assert_true(card.tags.has(TYPING_TAG), "%s carries the typing tag" % card.id)
		assert_eq(card.tags.size(), 1, "%s carries only the typing tag" % card.id)


func test_cards_use_only_known_rule_keys() -> void:
	for card in _load_cards():
		assert_false(card.effects.is_empty(), "%s has effects" % card.id)
		for key: String in card.effects:
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses known rule key %s" % [card.id, key])
			assert_true(key.begins_with("typing_"), "%s only bends typing rules" % card.id)


func test_new_rule_keys_have_defaults() -> void:
	for key: String in TYPING_DEFAULTS:
		assert_true(RuleSet.DEFAULTS.has(key), "%s has a default" % key)
		if not RuleSet.DEFAULTS.has(key):
			continue
		var expected: Variant = TYPING_DEFAULTS[key]
		var actual: Variant = RuleSet.DEFAULTS[key]
		if typeof(expected) == TYPE_FLOAT:
			assert_almost_eq(float(actual), float(expected), 0.0001, "%s default is %s" % [key, expected])
		else:
			assert_eq(actual, expected, "%s default is %s" % [key, expected])
	assert_true(RuleSet.MULTIPLY_KEYS.has("typing_chip_mult"), "typing_chip_mult multiplies")
	assert_false(RuleSet.MULTIPLY_KEYS.has("typing_mult_bonus"), "typing_mult_bonus adds")
	var classic := RuleSet.new()
	assert_almost_eq(classic.f("typing_mult_bonus"), 0.0, 0.0001)
	assert_almost_eq(classic.f("typing_chip_mult"), 1.0, 0.0001)
	assert_eq(classic.i("typing_phrase_shield"), 0)
	assert_eq(classic.i("typing_mistake_forgive"), 0)
	assert_eq(classic.i("typing_combo_floor"), 0)


func test_card_effects_stack_as_documented() -> void:
	var overclock: UpgradeDef = _card(&"typing_overclock")
	var homerow: UpgradeDef = _card(&"typing_homerow")
	assert_not_null(overclock, "Overclock loads")
	assert_not_null(homerow, "Home Row loads")
	if overclock == null or homerow == null:
		return
	var rules := RuleSet.from_upgrades([overclock, homerow])
	assert_almost_eq(rules.f("typing_mult_bonus"), 1.5, 0.0001,
		"Overclock 1.0 plus Home Row 0.5 adds to 1.5")
	assert_almost_eq(rules.f("typing_chip_mult"), 1.5, 0.0001,
		"Overclock is the only chip multiplier in this pair")


func test_main_registry_does_not_load_typing_cards() -> void:
	var registry := UpgradeRegistry.load_dir()
	assert_gte(registry.size(), 18, "the normal upgrade pool still loads")
	for card in registry.all():
		assert_false(String(card.id).begins_with(ID_PREFIX),
			"%s stays out of the normal draft pool" % card.id)
		for id in EXPECTED_IDS:
			assert_ne(card.id, id, "%s is not in the main registry" % id)


func test_descriptions_mention_their_numbers() -> void:
	for card in _load_cards():
		assert_false(card.description.strip_edges().is_empty(), "%s has a description" % card.id)
		for key: String in card.effects:
			var number := _number_text(card.effects[key])
			assert_true(card.description.contains(number),
				"%s description mentions %s for %s" % [card.id, number, key])


func _load_cards() -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for res in ResourceDirectory.load_all(CARD_DIR):
		assert_true(res is UpgradeDef, "%s holds an UpgradeDef" % res.resource_path)
		if res is UpgradeDef:
			out.append(res)
	return out


func _card(id: StringName) -> UpgradeDef:
	for card in _load_cards():
		if card.id == id:
			return card
	return null


func _number_text(value: Variant) -> String:
	if typeof(value) == TYPE_FLOAT:
		var number := float(value)
		if is_equal_approx(number, roundf(number)):
			return "%.1f" % number
		return str(number)
	return str(int(value))
