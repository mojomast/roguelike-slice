class_name WeaponBuild
extends RefCounted
## One of the two guns the ship carries. Upgrades, fusion essences and the
## weave banks live here. The active build is what RunState.rules() reads.

var label := "A"
var upgrade_ids: Array[StringName] = []
var upgrades: Array[UpgradeDef] = []
var absorbed: Array[StringName] = []
var infused: Array[StringName] = []
var manual: Array[StringName] = []
var from_capsules: Array[StringName] = []
var seen_combos: Array[StringName] = []
var capsules := 0
## Layers this gun walks and stacks. Empty on a classic rack with no recipe.
var recipe: Array[StringName] = []
## Last weave line, kept so the dimmed HUD slot still names the parked gun.
var summary := ""
## Explicit catalog equipment. Empty preserves the legacy power-bar wiring.
var primary_id: StringName = &""
var secondary_id: StringName = &""
## Last live power-bar inputs, separate from explicit catalog overrides. A
## parked build keeps its own observation until it re-enters the shared bar.
var bar_main_rule := "shot_weapon"
var bar_main_level := 0
var bar_missile_level := 0
## Mechanic identity is per gun, never a global rule. Empty means the stock gun.
var archetype_id: StringName = &""
var evolution_ids: Array[StringName] = []
var modifier_picks: Array[Dictionary] = []
var mechanic_state: Dictionary = {}
var identity_revision := 0
var revision := 0
var _family_plan: Dictionary = {}
var _family_plan_revision := -1


func install(def: UpgradeDef) -> bool:
	if def == null:
		return false
	if not def.stackable and upgrade_ids.has(def.id):
		return false
	if def.evolution_id != &"":
		if not ArchetypeEvolutionPolicy.can_install(self, def):
			return false
		var selected := evolution_ids.duplicate()
		if ArchetypeRuntimeCatalog.spec(archetype_id).get("evolutions", &"") == &"single":
			selected.clear()
		selected.append(def.evolution_id)
		if not set_archetype(archetype_id, selected):
			return false
	elif def.archetype_id != &"" and not set_archetype(def.archetype_id):
		return false
	if def.modifier_id != &"":
		var selected := BuildFamilySelection.with_modifier(self, def.modifier_id)
		if selected.is_empty():
			return false
		set_modifier_picks(selected)
	upgrade_ids.append(def.id)
	upgrades.append(def)
	revision += 1
	_family_plan = {}
	_family_plan_revision = -1
	return true


func can_install(def: UpgradeDef) -> bool:
	if def == null or (not def.stackable and upgrade_ids.has(def.id)):
		return false
	if def.evolution_id != &"":
		return ArchetypeEvolutionPolicy.can_install(self, def)
	if def.archetype_id != &"":
		return ArchetypeAdmission.permits(def.archetype_id)
	if def.modifier_id != &"":
		return not BuildFamilySelection.with_modifier(self, def.modifier_id).is_empty()
	return true


func set_archetype(id: StringName, evolutions: Array[StringName] = []) -> bool:
	if id == archetype_id and evolutions == evolution_ids:
		return true
	var definition := ArchetypeAdmission.definition(id)
	if definition == null:
		return false
	for evolution_id in evolutions:
		var found := false
		for evolution in definition.evolutions:
			if StringName(String(evolution.get("id", ""))) == evolution_id:
				found = true
				break
		if not found:
			return false
	if id != archetype_id:
		mechanic_state.clear()
		identity_revision += 1
	elif evolutions != evolution_ids:
		identity_revision += 1
	archetype_id = id
	evolution_ids = evolutions.duplicate()
	revision += 1
	_family_plan = {}
	_family_plan_revision = -1
	return true


func set_modifier_picks(picks: Array[Dictionary]) -> void:
	if picks == modifier_picks:
		return
	modifier_picks = picks.duplicate(true)
	revision += 1
	_family_plan = {}
	_family_plan_revision = -1


func equip(entry: WeaponOfferCatalog.Entry) -> bool:
	if entry == null or entry.weapon == null:
		return false
	if entry.is_secondary():
		secondary_id = entry.weapon_id
	else:
		primary_id = entry.weapon_id
		clear_archetype()
	revision += 1
	_family_plan = {}
	_family_plan_revision = -1
	return true


func clear_archetype() -> void:
	if archetype_id == &"":
		return
	archetype_id = &""
	evolution_ids.clear()
	mechanic_state.clear()
	identity_revision += 1
	revision += 1


func family_plan_input() -> Dictionary:
	return {
		"revision": revision,
		"identity_revision": identity_revision,
		"archetype_id": archetype_id,
		"evolution_ids": evolution_ids.duplicate(),
		"modifier_picks": modifier_picks.duplicate(true),
	}


func cache_family_plan(plan: Dictionary) -> void:
	_family_plan = plan
	_family_plan_revision = revision


func cached_family_plan() -> Dictionary:
	return _family_plan if _family_plan_revision == revision else {}


func note_bar(bar: PowerBar) -> void:
	bar_main_rule = "shot_weapon"
	bar_main_level = 0
	bar_missile_level = bar.level(&"missile")
	for slot in bar.layout.slots:
		if slot.exclusive_group == &"main" and slot.weapon_rule != "" and bar.level(slot.id) > 0:
			bar_main_rule = slot.weapon_rule
			bar_main_level = bar.level(slot.id)
			break


## Continue starts with a new bar. Restore only its weapon inputs; buying the
## slots again would emit purchase events and clear acquired identities.
func restore_bar(bar: PowerBar) -> void:
	for slot in bar.layout.slots:
		if slot.id == &"missile":
			bar.levels[slot.id] = clampi(bar_missile_level, 0, bar.max_level(slot.id))
		elif slot.exclusive_group == &"main" and slot.weapon_rule == bar_main_rule:
			bar.levels[slot.id] = clampi(bar_main_level, 0, bar.max_level(slot.id))


func to_dict() -> Dictionary:
	return {
		"label": label,
		"upgrade_ids": _strings(upgrade_ids),
		"absorbed": _strings(absorbed),
		"infused": _strings(infused),
		"manual": _strings(manual),
		"capsules": _strings(from_capsules),
		"seen_combos": _strings(seen_combos),
		"capsule_count": capsules,
		"recipe": _strings(recipe),
		"summary": summary,
		"primary_id": String(primary_id),
		"secondary_id": String(secondary_id),
		"bar_main_rule": bar_main_rule,
		"bar_main_level": bar_main_level,
		"bar_missile_level": bar_missile_level,
		"archetype_id": String(archetype_id),
		"evolution_ids": _strings(evolution_ids),
		"modifier_picks": modifier_picks.duplicate(true),
		"mechanic_state": mechanic_state.duplicate(true),
		"identity_revision": identity_revision,
		"revision": revision,
	}


func from_dict(data: Dictionary, registry: UpgradeRegistry) -> void:
	label = String(data.get("label", label))
	upgrade_ids = _names(data.get("upgrade_ids", []))
	upgrades.clear()
	if registry != null:
		for id in upgrade_ids:
			var def := registry.get_def(id)
			if def != null:
				upgrades.append(def)
	absorbed = _names(data.get("absorbed", []))
	infused = _names(data.get("infused", []))
	manual = _names(data.get("manual", []))
	from_capsules = _names(data.get("capsules", []))
	seen_combos = _names(data.get("seen_combos", []))
	capsules = int(data.get("capsule_count", 0))
	recipe = _names(data.get("recipe", []))
	summary = String(data.get("summary", ""))
	primary_id = _equipment_id(data.get("primary_id", ""), &"primary")
	secondary_id = _equipment_id(data.get("secondary_id", ""), &"secondary")
	bar_main_level = maxi(0, int(data.get("bar_main_level", 0)))
	bar_missile_level = maxi(0, int(data.get("bar_missile_level", 0)))
	bar_main_rule = String(data.get("bar_main_rule", "shot_weapon"))
	if bar_main_level == 0 or bar_main_rule not in ["double_weapon", "laser_weapon"]:
		bar_main_rule = "shot_weapon"
		bar_main_level = 0
	archetype_id = &""
	evolution_ids.clear()
	modifier_picks.clear()
	mechanic_state.clear()
	identity_revision = int(data.get("identity_revision", 0))
	revision = int(data.get("revision", 0))
	var saved_id := StringName(String(data.get("archetype_id", "")))
	var saved_picks: Variant = data.get("modifier_picks", [])
	if saved_picks is Array:
		for pick: Variant in saved_picks:
			if pick is Dictionary:
				modifier_picks.append((pick as Dictionary).duplicate(true))
	if saved_id != &"":
		var saved_evolutions := _names(data.get("evolution_ids", []))
		if set_archetype(saved_id):
			evolution_ids = ArchetypeEvolutionPolicy.restored(self, saved_evolutions, registry)
			var saved_state: Variant = data.get("mechanic_state", {})
			if saved_state is Dictionary:
				mechanic_state = (saved_state as Dictionary).duplicate(true)
	identity_revision = int(data.get("identity_revision", 0))
	revision = int(data.get("revision", 0))
	_family_plan = {}
	_family_plan_revision = -1


static func _equipment_id(raw: Variant, category: StringName) -> StringName:
	if not (raw is String or raw is StringName) or String(raw).is_empty():
		return &""
	var id := StringName(raw)
	var entry := WeaponOfferCatalog.load_live().get_entry(id)
	return id if entry != null and entry.category == category else &""


static func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		out.append(String(value))
	return out


static func _names(value: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	var rows: Array = value
	for row in rows:
		out.append(StringName(String(row)))
	return out
