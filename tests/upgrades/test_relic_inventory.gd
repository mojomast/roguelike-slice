extends GutTest
## RELIC-1: RelicInventory is a slot-limited passive-item inventory with
## tag-driven synergies and a plain-Dictionary save state. Pure logic, no wiring.


func _relic(id: String, tags: Array = [], rarity: int = 0) -> Dictionary:
	return {"id": id, "tags": tags, "rarity": rarity}


func test_slot_limit_and_swap() -> void:
	var inv := RelicInventory.new(2)
	assert_eq(inv.capacity, 2, "the constructor sets the slot count")
	assert_eq(inv.size(), 0, "a new inventory is empty")
	assert_true(inv.add(_relic("a")), "first relic fits")
	assert_true(inv.add(_relic("b")), "second relic fits")
	assert_true(inv.is_full(), "two relics fill two slots")
	assert_false(inv.add(_relic("c")), "add fails once the inventory is full")
	assert_eq(inv.size(), 2, "a rejected add leaves the slot count unchanged")

	assert_true(inv.swap("a", _relic("c")), "swap replaces an owned relic in place")
	assert_false(inv.has("a"), "the swapped-out relic is gone")
	assert_true(inv.has("c"), "the swapped-in relic is owned")
	assert_eq(inv.size(), 2, "swap keeps the slot count")
	assert_eq(inv.items()[0]["id"], "c", "swap keeps the old slot position")

	assert_false(inv.swap("missing", _relic("d")), "swap needs an owned old id")
	assert_false(inv.swap("b", _relic("c")), "swap rejects a colliding id")
	assert_true(inv.has("b"), "a rejected swap keeps the old relic")
	assert_eq(inv.size(), 2, "a rejected swap changes nothing")

	assert_true(inv.remove("b"), "remove drops an owned relic")
	assert_eq(inv.size(), 1, "remove frees a slot")
	assert_false(inv.remove("b"), "removing a missing id is a no-op")
	assert_true(inv.add(_relic("d")), "a freed slot accepts a new relic")


func test_synergy_detection_by_tag() -> void:
	var inv := RelicInventory.new(6)
	assert_eq(inv.active_synergies(), [], "no relics means no synergies")

	inv.add(_relic("w1", ["weapon"]))
	inv.add(_relic("w2", ["weapon"]))
	assert_eq(inv.tag_counts()["weapon"], 2, "two weapon relics count as two")
	var at_two := inv.active_synergies()
	assert_eq(at_two.size(), 1, "two of a tag unlock tier one only")
	assert_eq(at_two[0]["tag"], "weapon", "the synergy names its tag")
	assert_eq(at_two[0]["count"], 2, "the synergy reports the tag count")
	assert_eq(at_two[0]["tier"], 1, "two of a tag is tier one")

	inv.add(_relic("w3", ["weapon"]))
	inv.add(_relic("w4", ["weapon"]))
	var at_four := inv.active_synergies()
	assert_eq(at_four.size(), 2, "four of a tag unlock tiers one and two")
	assert_eq(at_four[1]["tier"], 2, "four of a tag reaches tier two")
	assert_eq(at_four[1]["count"], 4, "the tier two entry reports four")

	inv.add(_relic("w5", ["weapon"]))
	inv.add(_relic("w6", ["weapon"]))
	var at_six := inv.active_synergies()
	assert_eq(at_six.size(), 3, "six of a tag unlock all three tiers")
	assert_eq(at_six[2]["tier"], 3, "six of a tag reaches tier three")
	var ids := {}
	for synergy in at_six:
		assert_false(ids.has(synergy["id"]), "each synergy id is unique")
		ids[synergy["id"]] = true

	var mixed := RelicInventory.new(6)
	mixed.add(_relic("w1", ["weapon"]))
	mixed.add(_relic("w2", ["weapon"]))
	mixed.add(_relic("p1", ["power"]))
	mixed.add(_relic("p2", ["power"]))
	mixed.add(_relic("p3", ["power", "power"]))
	var counts := mixed.tag_counts()
	assert_eq(counts["weapon"], 2, "weapon counts stay separate")
	assert_eq(counts["power"], 3, "a repeated tag on one relic counts once")
	assert_eq(mixed.active_synergies().size(), 2, "each tag unlocks its own synergy")


func test_state_round_trip() -> void:
	var inv := RelicInventory.new(4)
	inv.add(_relic("alpha", ["offense", "weapon"], 1))
	inv.add(_relic("beta", ["defense"], 2))
	inv.add(_relic("gamma", ["weapon"], 0))
	var saved := inv.to_dict()

	var restored := RelicInventory.new()
	restored.from_dict(saved)
	assert_eq(restored.capacity, 4, "capacity survives the round trip")
	assert_eq(restored.size(), 3, "every relic survives the round trip")
	assert_true(restored.has("alpha"), "alpha survives")
	assert_true(restored.has("beta"), "beta survives")
	assert_true(restored.has("gamma"), "gamma survives")
	assert_eq(restored.items(), inv.items(), "items survive in slot order")
	assert_eq(restored.tag_counts(), inv.tag_counts(), "tag counts survive")
	assert_eq(restored.to_dict(), saved, "saving the restored state matches")
	assert_eq(restored.active_synergies(), inv.active_synergies(),
			"derived synergies survive")

	restored.remove("alpha")
	assert_true(inv.has("alpha"), "a restored copy is independent of the source")


func test_duplicate_ids_are_rejected() -> void:
	var inv := RelicInventory.new(4)
	assert_true(inv.add(_relic("dup", ["weapon"])), "the first relic is accepted")
	assert_false(inv.add(_relic("dup", ["power"])), "a duplicate id is rejected")
	assert_eq(inv.size(), 1, "a duplicate id takes no extra slot")
	assert_eq(inv.items()[0]["tags"], ["weapon"],
			"a rejected duplicate does not overwrite the original")

	inv.add(_relic("other", ["power"]))
	assert_false(inv.swap("other", _relic("dup")), "swap rejects a duplicate id")
	assert_true(inv.has("other"), "a rejected swap keeps the target relic")

	var restored := RelicInventory.new()
	restored.from_dict({
		"capacity": 4,
		"items": [_relic("dup", ["weapon"]), _relic("dup", ["power"])],
	})
	assert_eq(restored.size(), 1, "restore skips duplicate ids")
	assert_eq(restored.items()[0]["tags"], ["weapon"],
			"restore keeps the first occurrence")
