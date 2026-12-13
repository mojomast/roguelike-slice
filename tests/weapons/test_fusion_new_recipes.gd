extends GutTest
## FUS-3: new two-essence recipes fill essence combinations no earlier recipe
## used. Read-only view of FusionLibrary; the recipes live in
## data/fusion/recipes. See docs/FUSION.md.

const NEW_RECIPE_IDS: Array[StringName] = [
	&"ricochet_reactor",
	&"maelstrom",
]

const NEW_RECIPE_REQUIRES := {
	&"ricochet_reactor": ["kinetic", "kinetic"],
	&"maelstrom": ["wave", "wave"],
}

const NEW_RECIPE_NAMES := {
	&"ricochet_reactor": "RICOCHET REACTOR",
	&"maelstrom": "MAELSTROM",
}


func _essences(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(StringName(id))
	return out


func _sorted(list) -> Array:
	var out: Array = []
	for e in list:
		out.append(String(e))
	out.sort()
	return out


func test_new_recipe_ids_are_unique_and_loadable() -> void:
	assert_eq(NEW_RECIPE_IDS.size(), NEW_RECIPE_REQUIRES.size())
	var seen := {}
	for raw_id in NEW_RECIPE_IDS:
		var id: StringName = raw_id
		assert_false(seen.has(id), "%s id is unique" % id)
		seen[id] = true
		var r := FusionLibrary.recipe(id)
		assert_not_null(r, "%s recipe loads" % id)
		if r == null:
			continue
		assert_eq(r.id, id, "%s keeps its id" % id)
		assert_eq(r.display_name, String(NEW_RECIPE_NAMES[id]), "%s keeps its name" % id)
		assert_false(r.tagline.is_empty(), "%s has a tagline" % id)
	var ids := {}
	for r in FusionLibrary.recipes():
		assert_false(ids.has(r.id), "recipe id %s appears once" % r.id)
		ids[r.id] = true


func test_new_recipes_use_known_essences_and_unique_combos() -> void:
	for r in FusionLibrary.recipes():
		assert_gte(r.requires.size(), 2, "%s needs at least two essences" % r.id)
		for e in r.requires + r.bonus_essences:
			assert_not_null(FusionLibrary.essence(StringName(e)),
				"%s names the real essence %s" % [r.id, e])
	var combos := {}
	for r in FusionLibrary.recipes():
		var key := _sorted(r.requires)
		assert_false(combos.has(key), "%s combo %s is unique" % [r.id, key])
		combos[key] = r.id
	for raw_id in NEW_RECIPE_IDS:
		var id: StringName = raw_id
		var r := FusionLibrary.recipe(id)
		if r == null:
			continue
		assert_eq(_sorted(r.requires), _sorted(NEW_RECIPE_REQUIRES[id]),
			"%s uses the combination this ticket claimed" % id)


func test_new_recipes_ignite_when_ingredients_present() -> void:
	for raw_id in NEW_RECIPE_IDS:
		var id: StringName = raw_id
		var pair: Array = NEW_RECIPE_REQUIRES[id]
		var forward := FusionLibrary.resolve(_essences(pair))
		assert_not_null(forward, "%s ingredients ignite" % id)
		if forward != null:
			assert_eq(forward.id, id, "%s wins its own ingredients" % id)
		var reversed := pair.duplicate()
		reversed.reverse()
		var backward := FusionLibrary.resolve(_essences(reversed))
		assert_not_null(backward, "%s ingredients ignite in either order" % id)
		if backward != null:
			assert_eq(backward.id, id, "%s wins its ingredients reversed" % id)
