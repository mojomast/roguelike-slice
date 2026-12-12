extends GutTest
## FUS-1: four new two-essence recipes fill pairs that had no recipe yet.
## Read-only view of FusionLibrary; the recipes live in data/fusion/recipes.

const NEW_RECIPES := {
	&"needle_storm": ["kinetic", "pierce"],
	&"hemo_pulse": ["wave", "blast"],
	&"shrapnel_tide": ["split", "wave"],
	&"arc_lancer": ["beam", "arc"],
}

const DISPLAY_NAMES := {
	&"needle_storm": "NEEDLE STORM",
	&"hemo_pulse": "HEMO PULSE",
	&"shrapnel_tide": "SHRAPNEL TIDE",
	&"arc_lancer": "ARC LANCER",
}


func _essences(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(StringName(id))
	return out


func test_b32_recipes_load_and_name_real_essences() -> void:
	assert_eq(NEW_RECIPES.size(), 4)
	for raw_id in NEW_RECIPES.keys():
		var id: StringName = raw_id
		var r := FusionLibrary.recipe(id)
		assert_not_null(r, "%s recipe loads" % id)
		if r == null:
			continue
		assert_eq(r.display_name, String(DISPLAY_NAMES[id]), "%s keeps its name" % id)
		assert_false(r.tagline.is_empty(), "%s has a tagline" % id)
		assert_eq(r.requires.size(), 2, "%s fuses exactly two essences" % id)
		for essence_id in NEW_RECIPES[id]:
			assert_true(r.requires.has(essence_id), "%s requires %s" % [id, essence_id])
			assert_not_null(FusionLibrary.essence(StringName(essence_id)),
				"%s names the real essence %s" % [id, essence_id])
		for fx in [r.aura_vfx, r.ignite_vfx]:
			assert_true(VFX.has_def(fx), "%s VFX %s exists" % [id, fx])
		assert_eq(r.recursion, 0, "%s does not recurse" % id)
		assert_false(r.overload, "%s is not an overload" % id)
		assert_eq(r.priority, 0, "%s uses default priority" % id)
		assert_between(r.potency_mult, 1.2, 1.5, "%s potency is moderate" % id)
		assert_between(r.fire_rate_mult, 0.9, 1.2, "%s fire rate is moderate" % id)


func test_b32_recipes_resolve_for_their_pairs() -> void:
	for raw_id in NEW_RECIPES.keys():
		var id: StringName = raw_id
		var pair: Array = NEW_RECIPES[id]
		var forward := FusionLibrary.resolve(_essences(pair))
		assert_not_null(forward, "%s pair resolves" % id)
		if forward != null:
			assert_eq(forward.id, id, "%s wins its pair" % id)
		var reversed: Array = pair.duplicate()
		reversed.reverse()
		var backward := FusionLibrary.resolve(_essences(reversed))
		assert_not_null(backward, "%s pair resolves regardless of order" % id)
		if backward != null:
			assert_eq(backward.id, id, "%s wins its pair when the gun is held second" % id)


func test_existing_recipes_still_win_their_pairs() -> void:
	var checked := 0
	for r in FusionLibrary.recipes():
		if NEW_RECIPES.has(r.id):
			continue
		var resolved := FusionLibrary.resolve(_essences(Array(r.requires)))
		assert_not_null(resolved, "%s still resolves" % r.id)
		if resolved == null:
			continue
		assert_eq(resolved.id, r.id, "%s still wins %s" % [r.id, r.requires])
		checked += 1
	assert_gte(checked, 16, "every pre-existing recipe was checked")
