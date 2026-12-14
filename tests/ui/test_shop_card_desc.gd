extends GutTest
## The Scrap Shop card body carries the upgrade description, a blank line and
## the unchanged price line, and never renders as an empty card.

const UPGRADE_DIR := "res://data/upgrades"
const TROPHY_CASE := "res://data/upgrades/trophy_case.tres"


func test_shop_blurb_includes_description() -> void:
	var def: UpgradeDef = load(TROPHY_CASE) as UpgradeDef
	assert_not_null(def, "trophy_case loads")
	var blurb := RunMetaPanel.shop_card_blurb(def, 20, true)
	assert_string_contains(blurb, def.description.strip_edges(),
		"the card body repeats the upgrade description")
	assert_string_contains(blurb, "20 scrap", "the price line survives")


func test_shop_blurb_keeps_price_and_afford_line() -> void:
	var def: UpgradeDef = load(TROPHY_CASE) as UpgradeDef
	var buy := RunMetaPanel.shop_card_blurb(def, 20, true)
	var short := RunMetaPanel.shop_card_blurb(def, 20, false)
	assert_string_contains(buy, "20 scrap  ·  BUY")
	assert_string_contains(short, "20 scrap  ·  SHORT")
	assert_string_ends_with(buy, "BUY", "affordable cards end in BUY")
	assert_string_ends_with(short, "SHORT", "short cards end in SHORT")


func test_shop_blurb_never_empty_without_description() -> void:
	var def := UpgradeDef.new()
	def.description = ""
	def.effects = {"chain_window": 0.3, "score_mult": 1.08}
	var blurb := RunMetaPanel.shop_card_blurb(def, 5, false)
	var parts := blurb.split("\n\n")
	assert_gte(parts.size(), 2, "the price line is still separated by a blank line")
	var body := String(parts[0]).strip_edges()
	assert_ne(body, "", "the body is never empty even without a description")
	assert_string_contains(body, "Chain Window", "the fallback names the effect keys")
	assert_string_contains(blurb, "5 scrap  ·  SHORT")


func test_every_upgrade_tres_has_description() -> void:
	var missing: Array[String] = []
	var count := 0
	for res in ResourceDirectory.load_all(UPGRADE_DIR):
		if not res is UpgradeDef:
			continue
		var def: UpgradeDef = res as UpgradeDef
		count += 1
		if def.description.strip_edges() == "":
			missing.append(String(def.id))
		var blurb := RunMetaPanel.shop_card_blurb(def, 20, true)
		var parts := blurb.split("\n\n")
		assert_gte(parts.size(), 2, "%s keeps the description/price split" % def.id)
		assert_ne(String(parts[0]).strip_edges(), "", "%s gets a shop card body" % def.id)
	assert_gt(count, 0, "found shipped upgrades")
	assert_true(missing.is_empty(),
		"every upgrade has a description; missing: %s" % ", ".join(missing))
