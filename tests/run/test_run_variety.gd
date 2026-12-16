extends GutTest
## Fifty seeded runs must cover every card, mod, variant and capsule type,
## and the builds those seeds assemble must not collapse into one gun.


const SEEDS := 50
const MIN_COMBOS := 8


func test_fifty_seeds_cover_every_card_mod_variant_and_capsule() -> void:
	var registry := UpgradeRegistry.load_dir()
	var cards: Dictionary = {}
	var mods: Dictionary = {}
	var variants: Dictionary = {}
	var pickups: Dictionary = {}
	var combos: Dictionary = {}
	var focuses: Dictionary = {}
	var loadouts: Dictionary = {}
	var mutators: Dictionary = {}
	var legendaries: Dictionary = {}
	var ladders: Dictionary = {}
	for seed in SEEDS:
		var report: Dictionary = RunVariety.simulate(seed, registry)
		for id in report["cards"]:
			cards[id] = true
		for id in report["mods"]:
			mods[id] = true
		for id in report["variants"]:
			variants[id] = true
		for id in report["pickups"]:
			pickups[id] = true
		combos[report["combo"]] = true
		focuses[report["focus"]] = true
		loadouts[report["loadout"]] = true
		mutators[report["mutator"]] = true
		legendaries[report["legendary"]] = true
		ladders[str(report["ladder"])] = true
		var stack := LayerStack.new()
		var combo := RunVariety.featured_combo(seed)
		assert_not_null(combo)
		for req in combo.requires:
			stack.add_layer(StringName(String(req)))
		var named := stack.combo()
		assert_not_null(named, "seed %d lights a combo" % seed)
		assert_eq(named.id, combo.id, "seed %d features %s" % [seed, combo.id])
	var conditional := 0
	for def in registry.all():
		if def.evolution_id != &"":
			conditional += 1
			assert_false(cards.has(def.id), "empty build cannot earn %s" % def.id)
		else:
			assert_has(cards, def.id, "every eligible base/modifier card across %d seeds" % SEEDS)
	assert_eq(conditional, 24)
	assert_eq(cards.size() + conditional, registry.size())
	assert_eq(mods.size(), RunVariety.mod_ids().size(), "every weave mod is slotted")
	assert_eq(variants.size(), RunVariety.variant_ids().size(), "every enemy variant is scheduled")
	assert_eq(pickups.size(), RunVariety.PICKUP_TYPES.size(), "every capsule type is featured")
	assert_gte(combos.size(), MIN_COMBOS, "named combos diverge, saw %d" % combos.size())
	assert_gt(ladders.size(), 1, "capsule ladders are not one fixed order")
	assert_eq(focuses.size(), RunVariety.FOCUSES.size())
	assert_eq(loadouts.size(), RunVariety.LOADOUTS.size())
	assert_eq(mutators.size(), RunVariety.mutator_ids().size())
	assert_eq(legendaries.size(), _rare_count(registry))
	var a: Dictionary = RunVariety.simulate(0, registry)
	var b: Dictionary = RunVariety.simulate(1, registry)
	assert_ne(str(a["ladder"]), str(b["ladder"]))
	assert_ne(a["focus"], b["focus"])
	assert_ne(str(a["cards"]), str(b["cards"]))
	_print_totals(cards.size(), mods.size(), variants.size(), pickups.size(), combos.size(), ladders.size())


func test_classic_draft_ignores_variety() -> void:
	var registry := UpgradeRegistry.load_dir()
	var plain := RunState.new(4)
	var varied := RunState.new(4)
	varied.variety_seed = 4
	var a := plain.roll_draft(registry)
	var b := varied.roll_draft(registry)
	assert_eq(a.size(), RunState.DRAFT_SIZE)
	assert_eq(b.size(), RunState.DRAFT_SIZE)
	assert_ne(str(_ids(a)), str(_ids(b)))


func test_fixed_seeds_offer_all_24_evolution_cards_only_to_matching_selected_builds() -> void:
	var registry := UpgradeRegistry.load_dir()
	var seen := {}
	for archetype in ArchetypeAdmission.ids():
		var local := {}
		for seed in SEEDS:
			var run := RunState.new(seed)
			run.variety_seed = seed
			run.sector = 3
			var slot := seed % 2
			var build := run.rack.slots[slot]
			build.from_capsules.assign([&"spread", &"homing", &"shock", &"explode"])
			assert_true(build.install(registry.get_def(StringName("archetype_%s" % archetype))))
			assert_true(build.install(registry.get_def(&"family_movement_to_energy")))
			for card in run.roll_draft(registry):
				if card.evolution_id == &"":
					continue
				assert_eq(card.archetype_id, archetype)
				assert_true(build.can_install(card))
				assert_false(run.rack.slots[1 - slot].can_install(card))
				for family: StringName in ArchetypeAdmission.definition(archetype).evolution(card.evolution_id).requires:
					assert_has(BuildFamilySelection.families(build), family)
				local[card.id] = true
				seen[card.id] = true
			if local.size() == 2:
				break
		assert_eq(local.size(), 2, String(archetype))
	assert_eq(seen.size(), 24)
	for card in registry.all():
		if card.evolution_id != &"":
			assert_has(seen, card.id)


func test_seeded_loadout_maps_onto_the_three_decks() -> void:
	var main := add_child_autofree(load("res://src/core/main.tscn").instantiate()) as Node
	var rc := main.get_node("RunController") as RunController
	rc._select_loadout_ship(RunVariety.starting_loadout(1))
	assert_eq(rc.selected_deck_id, &"vanguard")
	rc._select_loadout_ship(RunVariety.starting_loadout(2))
	assert_eq(rc.selected_deck_id, &"salvo")
	rc._select_loadout_ship(RunVariety.starting_loadout(0))
	assert_eq(rc.selected_deck_id, &"classic")


func test_live_ladder_slots_orphan_mods() -> void:
	WeaveMods.clear_all()
	WeaveMods.ladder = RunVariety.capsule_ladder(2)
	WeaveMods.mod_queue = RunVariety.mod_queue(2)
	var steps := WeaveMods.CAPSULES_PER_LAYER * RunVariety.MODS_PER_RUN
	for _i in steps:
		WeaveMods._on_pickup(&"capsule", Vector2.ZERO)
	var want := RunVariety.mods_slotted(2, RunVariety.MODS_PER_RUN)
	for id in want:
		assert_true(WeaveMods.manual.has(id), "mod %s was slotted" % id)
	WeaveMods.clear_all()


func _ids(offer: Array[UpgradeDef]) -> PackedStringArray:
	var out := PackedStringArray()
	for def in offer:
		out.append(String(def.id))
	return out


func _rare_count(registry: UpgradeRegistry) -> int:
	var n := 0
	for def in registry.all():
		if def.rarity == UpgradeDef.Rarity.RARE and def.evolution_id == &"":
			n += 1
	return n


func _print_totals(cards: int, mods: int, variants: int, pickups: int, combos: int, ladders: int) -> void:
	print("variety 50 seeds: cards=%d mods=%d variants=%d pickups=%d combos=%d ladders=%d" % [
		cards, mods, variants, pickups, combos, ladders])
