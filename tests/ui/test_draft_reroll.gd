extends GutTest


func test_draft_reroll() -> void:
	var reg := UpgradeRegistry.load_dir()
	var picker := _picker(reg, SeededRng.new(99))
	EventBus.upgrades_offered.emit(reg.roll_offer(SeededRng.new(100), [], 3))
	watch_signals(picker)
	assert_true(picker.visible)
	var before := _ids(picker.current_offer())
	picker.reroll()
	var after := _ids(picker.current_offer())
	assert_eq(after.size(), 3)
	for id in after:
		assert_false(before.has(id), "reroll avoids the previous offer when possible")
	assert_signal_emitted(picker, "reroll_requested")


func test_reroll_is_seeded_and_once() -> void:
	var reg_a := UpgradeRegistry.load_dir()
	var reg_b := UpgradeRegistry.load_dir()
	var picker_a := _picker(reg_a, SeededRng.new(1234))
	var picker_b := _picker(reg_b, SeededRng.new(1234))
	EventBus.upgrades_offered.emit(reg_a.roll_offer(SeededRng.new(7), [], 3))
	watch_signals(picker_a)
	picker_a.reroll()
	picker_b.reroll()
	assert_signal_emitted(picker_a, "reroll_requested")
	var rerolled_a := _ids(picker_a.current_offer())
	var rerolled_b := _ids(picker_b.current_offer())
	assert_eq(rerolled_a.size(), 3)
	assert_eq(rerolled_a, rerolled_b, "same seed rerolls to the same offer")
	picker_a.reroll()
	assert_eq(_ids(picker_a.current_offer()), rerolled_a, "reroll is once per draft")


func test_banished_card_never_offered() -> void:
	var reg := UpgradeRegistry.load_dir()
	reg.banish(&"rail_driver")
	assert_true(reg.is_banished(&"rail_driver"))
	var rng := SeededRng.new(21)
	for i in 40:
		var offer := reg.roll_offer(rng, [], 3)
		assert_eq(offer.size(), 3)
		for card in offer:
			assert_ne(card.id, &"rail_driver", "banished card never offered")
	reg.clear_banished()
	assert_false(reg.is_banished(&"rail_driver"))


func test_skip_grants_shard() -> void:
	var reg := UpgradeRegistry.load_dir()
	var picker := _picker(reg, SeededRng.new(3))
	EventBus.upgrades_offered.emit(reg.roll_offer(SeededRng.new(4), [], 3))
	watch_signals(picker)
	picker.skip()
	assert_eq(picker.shards, 1)
	assert_eq(picker.shards_to_lives(), 0)
	assert_signal_emitted(picker, "skip_requested")
	picker.skip()
	assert_eq(picker.shards, 1, "skip is once per draft")
	picker.shards = 3
	assert_eq(picker.shards_to_lives(), 1)
	picker.shards = 7
	assert_eq(picker.shards_to_lives(), 2)


func test_picker_buttons_emit_intents() -> void:
	var reg := UpgradeRegistry.load_dir()
	var picker := _picker(reg, SeededRng.new(11))
	EventBus.upgrades_offered.emit(reg.roll_offer(SeededRng.new(12), [], 3))
	watch_signals(picker)
	picker.reroll_button.pressed.emit()
	assert_signal_emitted(picker, "reroll_requested")
	picker.skip_button.pressed.emit()
	assert_signal_emitted(picker, "skip_requested")
	picker.banish_button.pressed.emit()
	assert_true(picker.is_banishing())
	var cards: Array = picker.get("_cards")
	assert_eq(cards.size(), 3)
	var target: UpgradeDef = picker.current_offer()[0]
	cards[0].pressed.emit()
	assert_signal_emitted_with_parameters(picker, "banish_requested", [0])
	assert_true(reg.is_banished(target.id))


func _picker(reg: UpgradeRegistry, rng: SeededRng) -> DraftPicker:
	var picker: DraftPicker = add_child_autofree(preload("res://src/ui/draft_picker.tscn").instantiate())
	picker.setup(reg, rng, [])
	return picker


func _ids(offer: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for card in offer:
		var def: UpgradeDef = card
		out.append(def.id)
	return out
