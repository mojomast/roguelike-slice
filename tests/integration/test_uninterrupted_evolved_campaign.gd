extends GutTest


func test_uninterrupted_campaign_acquires_two_evolved_archetypes_through_route_tunnel_boss() -> void:
	var driver := IdentityCampaign.new()
	add_child_autofree(driver)
	var result := driver.play(40)
	assert_true(result.success, "killed the final boss through live campaign play")
	assert_eq(result.continues, 0, "one uninterrupted run")
	assert_ne(String(result.opening), "")
	assert_eq(result.get("purchase", ""), "twin_cursor")
	assert_eq(result.picks, [&"archetype_mirror_engine", &"archetype_mirror_engine_parallax_choir",
		&"archetype_graviton_well", &"archetype_graviton_well_perihelion_engine"])
	assert_eq(result.routes.size(), 4)
	assert_gt(result.forks, 0)
	assert_gt(result.evolved_crossings, 0)
	assert_gt(result.end_boss_kills, 0)
	assert_false(result.boss_damage.is_empty())
	assert_eq(result.final[0][2], &"mirror_engine")
	assert_eq(result.final[1][2], &"graviton_well")
	for build: Array in result.final:
		assert_false(build[3].is_empty(), "each build earned its evolution")
	assert_eq(result.swaps, 3)
	assert_gt(result.words, 0)
	assert_gt(result.reflects, 0)
	assert_gt(result.charges, 0)
	assert_gt(result.rail, 0.0)
	assert_gt(result.side, 0.0)
	assert_eq(result.returns, 5)
	assert_eq(result.get("resume_sector", -1), 4)
	assert_eq(result.get("resumed_cards", []), result.get("saved_cards", []), "active slot and real cards")
	assert_eq(result.get("resumed", []).size(), 2)
	if not result.has("resumed"):
		return
	for slot in 2:
		var restored: Array = result.resumed[slot]
		var original: Array = result.checkpoint[slot]
		assert_eq(restored.slice(0, 4), original.slice(0, 4), "guns, identities and earned evolutions")
		assert_eq(original.slice(0, 4), result.final[slot].slice(0, 4))
		assert_eq(restored[4], original[4], "all selected families in slot %d" % slot)
		assert_has(original[4], &"trigger", "preserve incidental trigger coverage")
		assert_eq(result.resumed_composition[slot], result.checkpoint_composition[slot],
			"live selected ids and per-id counts in slot %d" % slot)
		var required := [&"movement", &"trigger" if slot == 0 else &"element"]
		for family in required:
			assert_has(original[4], family)
			assert_has(restored[4], family)
