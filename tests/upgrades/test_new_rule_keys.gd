extends GutTest
## UPG-1: ten rule-bender cards add new keys. Each key has a classic default
## that changes nothing until its card is drafted.

const LAYOUT := preload("res://data/power_bar/classic.tres")

const NEW_DEFAULTS := {
	"cursor_wraps_back": false,
	"slot_merge": false,
	"capsule_overflow_score": 0,
	"buy_keeps_cursor_every": 0,
	"start_cursor": 0,
	"death_keeps_levels": 0,
	"cursor_skips_maxed": false,
	"capsule_double_every": 0,
	"slot_cap_bonus": 0,
	"cursor_back_on_buy": false,
}


func _rules(effects: Dictionary = {}) -> RuleSet:
	var r := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		r.apply(u)
	return r


func test_every_new_key_has_a_default() -> void:
	for key: String in NEW_DEFAULTS:
		assert_true(RuleSet.DEFAULTS.has(key), "%s has a default" % key)
		assert_eq(RuleSet.DEFAULTS[key], NEW_DEFAULTS[key], "%s keeps classic behaviour" % key)
	var classic := RuleSet.new()
	assert_false(classic.b("cursor_wraps_back"))
	assert_false(classic.b("slot_merge"))
	assert_eq(classic.i("capsule_overflow_score"), 0)
	assert_eq(classic.i("start_cursor"), 0)


func test_cursor_wraps_back_bounces() -> void:
	var last := LAYOUT.slots.size() - 1
	var bounce := PowerBar.new(LAYOUT, _rules({"cursor_wraps_back": true}))
	bounce.cursor = last
	bounce.collect()
	assert_eq(bounce.cursor, last - 1, "bounces off the right end")
	bounce.collect()
	assert_eq(bounce.cursor, last - 2, "keeps travelling left")
	var wrap := PowerBar.new(LAYOUT, _rules())
	wrap.cursor = last
	wrap.collect()
	assert_eq(wrap.cursor, 0, "classic bar still wraps")


func test_slot_merge_combines_effects() -> void:
	var bar := PowerBar.new(LAYOUT, _rules({"slot_merge": true}))
	bar.cursor = LAYOUT.index_of(&"speed")
	assert_eq(bar.activate(), &"speed")
	assert_eq(bar.level(&"speed"), 1)
	assert_eq(bar.level(&"missile"), 1, "the next slot shares the buy")
	bar.cursor = LAYOUT.index_of(&"speed")
	bar.activate()
	assert_eq(bar.level(&"speed"), 2)
	assert_eq(bar.level(&"missile"), 1, "a maxed neighbour is left alone")
	var plain := PowerBar.new(LAYOUT, _rules())
	plain.cursor = LAYOUT.index_of(&"speed")
	plain.activate()
	assert_eq(plain.level(&"missile"), 0, "without the card the next slot is untouched")


func test_overflow_capsules_score() -> void:
	var last := LAYOUT.slots.size() - 1
	var bar := PowerBar.new(LAYOUT, _rules({"capsule_overflow_score": 25}))
	bar.cursor = last
	assert_eq(bar.collect(), 25, "a capsule on the last slot banks points")
	var full := PowerBar.new(LAYOUT, _rules({"capsule_overflow_score": 25}))
	for s: PowerSlotDef in LAYOUT.slots:
		full.levels[s.id] = full.max_level(s.id)
	full.cursor = 0
	assert_eq(full.collect(), 25, "a fully maxed bar banks points anywhere")
	var receiver := PowerUpReceiver.new()
	add_child_autofree(receiver)
	receiver.setup(LAYOUT, _rules({"capsule_overflow_score": 40}))
	for s: PowerSlotDef in LAYOUT.slots:
		receiver.bar.levels[s.id] = receiver.bar.max_level(s.id)
	var seen: Array[int] = []
	receiver.overflow_scored.connect(func(points: int) -> void: seen.append(points))
	receiver.collect()
	assert_eq(seen, [40], "the receiver emits the banked points")
