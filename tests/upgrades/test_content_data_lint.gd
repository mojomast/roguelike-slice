extends GutTest
## TST-22: content data lint. Every shipped upgrade, sector modifier and fusion
## recipe must be addressable by its filename and id, name real fusion inputs,
## carry readable text, and keep finite, sane numbers. Data only; no production
## code is exercised here beyond the resource scripts themselves.

const UPGRADE_DIR := "res://data/upgrades"
const MODIFIER_DIR := "res://data/modifiers"
const RECIPE_DIR := "res://data/fusion/recipes"
const ESSENCE_DIR := "res://data/fusion/essences"
const WEAPON_DIR := "res://data/weapons"

## Fusion knobs above this are almost certainly a typo, not a balance choice.
const MAX_FUSION_MULT := 10.0
const MAX_RECIPE_RECURSION := 8
const MAX_RECIPE_PRIORITY := 100


func _file_stem(res: Resource) -> String:
	return res.resource_path.get_file().get_basename()


func _check_numeric_effects(label: String, effects: Dictionary) -> void:
	for key: Variant in effects:
		var value: Variant = effects[key]
		if not (value is int or value is float):
			continue
		var number := float(value)
		assert_true(is_finite(number), "%s effect %s is finite" % [label, key])
		var key_name := String(key).to_lower()
		if key_name.contains("cooldown") or key_name.contains("cost"):
			assert_gte(number, 0.0, "%s effect %s is not negative" % [label, key])


func test_upgrade_ids_are_unique_and_match_filenames() -> void:
	var seen := {}
	var count := 0
	for res in ResourceDirectory.load_all(UPGRADE_DIR):
		if not res is UpgradeDef:
			continue
		var def: UpgradeDef = res as UpgradeDef
		count += 1
		var stem := _file_stem(res)
		assert_ne(def.id, &"", "%s has an id" % stem)
		assert_false(seen.has(def.id), "upgrade id %s is unique" % def.id)
		seen[def.id] = stem
		assert_eq(String(def.id), stem, "upgrade id matches filename %s.tres" % stem)
	assert_gt(count, 0, "found shipped upgrades")


func test_modifier_ids_are_unique_and_match_filenames() -> void:
	var seen := {}
	var count := 0
	for res in ResourceDirectory.load_all(MODIFIER_DIR):
		if not res is ModifierDef:
			continue
		var def: ModifierDef = res as ModifierDef
		count += 1
		var stem := _file_stem(res)
		assert_ne(def.id, &"", "%s has an id" % stem)
		assert_false(seen.has(def.id), "modifier id %s is unique" % def.id)
		seen[def.id] = stem
		assert_eq(String(def.id), stem, "modifier id matches filename %s.tres" % stem)
	assert_gt(count, 0, "found shipped modifiers")


func test_fusion_recipe_inputs_and_outputs_exist() -> void:
	var known_essences := {}
	for res in ResourceDirectory.load_all(ESSENCE_DIR):
		var essence_id: Variant = res.get("id")
		if essence_id != null:
			known_essences[StringName(essence_id)] = true

	var weapon_essences := {}
	for res in ResourceDirectory.load_all(WEAPON_DIR):
		if res is WeaponDef:
			weapon_essences[(res as WeaponDef).essence] = true

	var known_outputs := {}
	var fusion_output_essences := {}
	for res in ResourceDirectory.load_all(RECIPE_DIR):
		if res is FusionRecipeDef:
			var known_recipe: FusionRecipeDef = res as FusionRecipeDef
			known_outputs[known_recipe.id] = true
			for bonus: String in known_recipe.bonus_essences:
				fusion_output_essences[StringName(bonus)] = true

	var signatures := {}
	var seen_ids := {}
	var count := 0
	for res in ResourceDirectory.load_all(RECIPE_DIR):
		if not res is FusionRecipeDef:
			continue
		var recipe: FusionRecipeDef = res as FusionRecipeDef
		count += 1
		var stem := _file_stem(res)
		assert_ne(recipe.id, &"", "%s has an id" % stem)
		assert_false(seen_ids.has(recipe.id), "fusion id %s is unique" % recipe.id)
		seen_ids[recipe.id] = stem
		assert_eq(String(recipe.id), stem, "fusion id matches filename %s.tres" % stem)
		assert_true(known_outputs.has(recipe.id), "fusion output %s is a known recipe" % recipe.id)

		var parts: Array = Array(recipe.requires)
		parts.sort()
		var signature := ""
		for part: Variant in parts:
			signature += "%s|" % part
		assert_false(signatures.has(signature),
			"recipe %s does not duplicate the inputs of %s" % [recipe.id, signatures.get(signature, "")])
		signatures[signature] = String(recipe.id)

		for raw: String in recipe.requires + recipe.bonus_essences:
			var essence_id := StringName(raw)
			assert_true(known_essences.has(essence_id),
				"%s input %s exists in data/fusion/essences" % [recipe.id, raw])
			assert_true(weapon_essences.has(essence_id) or fusion_output_essences.has(essence_id),
				"%s input %s resolves to a weapon or fusion output" % [recipe.id, raw])
	assert_gt(count, 0, "found shipped fusion recipes")


func test_every_content_item_has_nonempty_name_and_description() -> void:
	for res in ResourceDirectory.load_all(UPGRADE_DIR):
		if res is UpgradeDef:
			var def: UpgradeDef = res as UpgradeDef
			assert_ne(def.display_name.strip_edges(), "", "%s has a name" % _file_stem(res))
			assert_ne(def.description.strip_edges(), "", "%s has a description" % _file_stem(res))
	for res in ResourceDirectory.load_all(MODIFIER_DIR):
		if res is ModifierDef:
			var def: ModifierDef = res as ModifierDef
			assert_ne(def.display_name.strip_edges(), "", "%s has a name" % _file_stem(res))
			assert_ne(def.description.strip_edges(), "", "%s has a description" % _file_stem(res))
	for res in ResourceDirectory.load_all(RECIPE_DIR):
		if res is FusionRecipeDef:
			var recipe: FusionRecipeDef = res as FusionRecipeDef
			assert_ne(recipe.display_name.strip_edges(), "", "%s has a name" % _file_stem(res))
			assert_ne(recipe.tagline.strip_edges(), "", "%s has a description" % _file_stem(res))


func test_content_numeric_fields_are_finite_and_in_sane_ranges() -> void:
	for res in ResourceDirectory.load_all(UPGRADE_DIR):
		if res is UpgradeDef:
			var def: UpgradeDef = res as UpgradeDef
			_check_numeric_effects(String(def.id), def.effects)
	for res in ResourceDirectory.load_all(MODIFIER_DIR):
		if res is ModifierDef:
			var def: ModifierDef = res as ModifierDef
			_check_numeric_effects(String(def.id), def.effects)
	for res in ResourceDirectory.load_all(RECIPE_DIR):
		if not res is FusionRecipeDef:
			continue
		var recipe: FusionRecipeDef = res as FusionRecipeDef
		var label := String(recipe.id)
		assert_true(is_finite(recipe.potency_mult), "%s potency_mult is finite" % label)
		assert_gt(recipe.potency_mult, 0.0, "%s potency_mult is positive" % label)
		assert_lte(recipe.potency_mult, MAX_FUSION_MULT, "%s potency_mult is sane" % label)
		assert_true(is_finite(recipe.fire_rate_mult), "%s fire_rate_mult is finite" % label)
		assert_gt(recipe.fire_rate_mult, 0.0, "%s fire_rate_mult is positive" % label)
		assert_lte(recipe.fire_rate_mult, MAX_FUSION_MULT, "%s fire_rate_mult is sane" % label)
		assert_true(is_finite(recipe.proc_gap_mult), "%s proc_gap_mult is finite" % label)
		assert_gt(recipe.proc_gap_mult, 0.0, "%s proc_gap_mult is positive" % label)
		assert_lte(recipe.proc_gap_mult, MAX_FUSION_MULT, "%s proc_gap_mult is sane" % label)
		assert_gte(recipe.recursion, 0, "%s recursion is not negative" % label)
		assert_lte(recipe.recursion, MAX_RECIPE_RECURSION, "%s recursion is sane" % label)
		assert_lte(abs(recipe.priority), MAX_RECIPE_PRIORITY, "%s priority is sane" % label)
