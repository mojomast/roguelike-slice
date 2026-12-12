extends GutTest
## FUS-2: four new two-essence recipes (COILGUN, SONIC SPEAR, FORK LIGHTNING,
## TWIN SUN) resolve for their pairs without displacing any older recipe.
## Content-only ticket: data/fusion/recipes/*.tres, no code.

const RECIPE_IDS: Array[StringName] = [
	&"coilgun",
	&"sonic_spear",
	&"fork_lightning",
	&"twin_sun",
]
const DISPLAY_NAMES: Array[String] = [
	"COILGUN",
	"SONIC SPEAR",
	"FORK LIGHTNING",
	"TWIN SUN",
]
func _requirements() -> Array[PackedStringArray]:
	return [
		PackedStringArray(["kinetic", "arc"]),
		PackedStringArray(["pierce", "wave"]),
		PackedStringArray(["split", "arc"]),
		PackedStringArray(["beam", "beam"]),
	]


func _typed(ids: PackedStringArray) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(StringName(id))
	return out


func _recipe(i: int) -> FusionRecipeDef:
	var r: FusionRecipeDef = FusionLibrary.recipe(RECIPE_IDS[i])
	assert_not_null(r, "recipe %s exists" % RECIPE_IDS[i])
	return r


# --- Content contracts -------------------------------------------------------

func test_b33_recipes_load_and_name_real_essences() -> void:
	assert_gte(FusionLibrary.recipes().size(), 20, "the b33 recipes joined the library")
	var reqs := _requirements()
	for i in RECIPE_IDS.size():
		var r := _recipe(i)
		if r == null:
			continue
		assert_eq(r.display_name, DISPLAY_NAMES[i], "%s has its display name" % RECIPE_IDS[i])
		assert_eq(r.requires, reqs[i], "%s needs its exact pair" % RECIPE_IDS[i])
		assert_gte(r.requires.size(), 2, "%s is a two-essence fusion" % r.id)
		for e in r.requires + r.bonus_essences:
			assert_not_null(FusionLibrary.essence(StringName(e)), "%s names real essence %s" % [r.id, e])
		for fx in [r.aura_vfx, r.ignite_vfx]:
			assert_true(VFX.has_def(fx), "%s VFX %s exists" % [r.id, fx])
		assert_eq(r.recursion, 0, "%s does not recurse" % r.id)
		assert_false(r.overload, "%s is not an overload recipe" % r.id)
		assert_eq(r.priority, 0, "%s keeps default priority" % r.id)
		assert_between(r.potency_mult, 1.2, 1.5, "%s potency is moderate" % r.id)
		assert_between(r.fire_rate_mult, 0.9, 1.2, "%s fire rate is moderate" % r.id)


# --- Resolution --------------------------------------------------------------

func test_b33_recipes_resolve_for_their_pairs() -> void:
	var reqs := _requirements()
	for i in RECIPE_IDS.size():
		var pair := reqs[i]
		var forward: FusionRecipeDef = FusionLibrary.resolve(_typed(pair))
		assert_not_null(forward, "%s pair resolves" % RECIPE_IDS[i])
		if forward != null:
			assert_eq(forward.id, RECIPE_IDS[i], "%s wins its own pair" % RECIPE_IDS[i])
		var reversed := PackedStringArray()
		for k in range(pair.size() - 1, -1, -1):
			reversed.append(pair[k])
		var back: FusionRecipeDef = FusionLibrary.resolve(_typed(reversed))
		assert_not_null(back, "%s pair resolves in either order" % RECIPE_IDS[i])
		if back != null:
			assert_eq(back.id, RECIPE_IDS[i], "%s wins its pair reversed" % RECIPE_IDS[i])


func test_existing_recipes_still_win_their_pairs_b33() -> void:
	var checked := 0
	for r in FusionLibrary.recipes():
		if RECIPE_IDS.has(r.id):
			continue
		var got: FusionRecipeDef = FusionLibrary.resolve(_typed(r.requires))
		assert_not_null(got, "existing %s still resolves" % r.id)
		if got == null:
			continue
		assert_eq(got.id, r.id, "existing %s still wins its own requirements" % r.id)
		checked += 1
	assert_gte(checked, 16, "checked every pre-existing recipe")
