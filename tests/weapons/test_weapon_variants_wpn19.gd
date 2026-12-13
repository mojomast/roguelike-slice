extends GutTest

const WEAPON_DIR := "res://data/weapons"
const UPGRADE_DIR := "res://data/upgrades"
const VFX_DIR := "res://data/vfx/defs"
const BASE_RIPPLE := preload("res://data/weapons/ripple.tres")
const BASE_RAIL := preload("res://data/weapons/rail.tres")
const VARIANT_PATHS := {
	&"ripple_prism": "res://data/weapons/ripple_prism.tres",
	&"rail_burst": "res://data/weapons/rail_burst.tres",
}
const CARD_PATHS := {
	&"ripple_prism": "res://data/upgrades/ripple_prism.tres",
	&"rail_burst": "res://data/upgrades/rail_burst.tres",
}
const VFX_FIELDS := [&"muzzle_vfx", &"beam_vfx", &"impact_vfx", &"trail_vfx", &"charge_vfx"]


func test_variants_load_with_unique_ids() -> void:
	var seen := {}
	for resource in ResourceDirectory.load_all(WEAPON_DIR):
		var weapon := resource as WeaponDef
		if weapon == null:
			continue
		assert_false(seen.has(weapon.id), "weapon id %s is unique" % weapon.id)
		seen[weapon.id] = true

	var prism: WeaponDef = load(VARIANT_PATHS[&"ripple_prism"])
	assert_not_null(prism, "ripple_prism weapon loads")
	if prism != null:
		assert_eq(prism.id, &"ripple_prism")
		assert_eq(prism.kind, BASE_RIPPLE.kind, "Ripple Prism reuses the ripple behaviour")
		assert_eq(prism.essence, BASE_RIPPLE.essence, "Ripple Prism keeps Ripple's essence")
		assert_gt(prism.cooldown, BASE_RIPPLE.cooldown, "Ripple Prism fires more slowly")
		assert_gt(prism.ripple_growth, BASE_RIPPLE.ripple_growth, "Ripple Prism widens faster")
		assert_gt(prism.damage, BASE_RIPPLE.damage, "Ripple Prism hits harder")

	var burst: WeaponDef = load(VARIANT_PATHS[&"rail_burst"])
	assert_not_null(burst, "rail_burst weapon loads")
	if burst != null:
		assert_eq(burst.id, &"rail_burst")
		assert_eq(burst.kind, BASE_RAIL.kind, "Rail Burst reuses the rail behaviour")
		assert_eq(burst.essence, BASE_RAIL.essence, "Rail Burst keeps Rail's essence")
		assert_lt(burst.cooldown, BASE_RAIL.cooldown, "Rail Burst fires faster")
		assert_lt(burst.damage, BASE_RAIL.damage, "Rail Burst deals less damage per shot")


func test_variants_reference_existing_vfx_defs() -> void:
	for id_any in VARIANT_PATHS:
		var id := StringName(id_any)
		var weapon: WeaponDef = load(String(VARIANT_PATHS[id_any]))
		assert_not_null(weapon, "%s loads for VFX validation" % id)
		if weapon == null:
			continue
		for field_any in VFX_FIELDS:
			var field := StringName(field_any)
			var vfx_id := StringName(weapon.get(field))
			if vfx_id == &"":
				continue
			var path := VFX_DIR.path_join(String(vfx_id) + ".tres")
			assert_true(FileAccess.file_exists(path), "%s.%s resolves to %s" % [id, field, path])


func test_upgrade_cards_grant_the_new_weapons() -> void:
	var seen := {}
	for resource in ResourceDirectory.load_all(UPGRADE_DIR):
		var upgrade := resource as UpgradeDef
		if upgrade == null:
			continue
		assert_false(seen.has(upgrade.id), "upgrade id %s is unique" % upgrade.id)
		seen[upgrade.id] = true

	for id_any in CARD_PATHS:
		var id := StringName(id_any)
		var card: UpgradeDef = load(String(CARD_PATHS[id_any]))
		assert_not_null(card, "%s upgrade card loads" % id)
		if card == null:
			continue
		assert_eq(card.id, id)
		assert_eq(String(card.effects.get("laser_weapon", "")), String(id),
			"%s card references its new weapon" % id)
		var rules := RuleSet.from_upgrades([card])
		assert_eq(rules.s("laser_weapon"), String(id), "%s card grants through RuleSet" % id)
		var granted := WeaponLibrary.get_weapon(id)
		assert_not_null(granted, "%s card references a loadable weapon" % id)
		if granted != null:
			assert_eq(granted.id, id)
