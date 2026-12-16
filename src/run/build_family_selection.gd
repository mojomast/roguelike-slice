class_name BuildFamilySelection
extends RefCounted

static var _catalog: ModifierCatalog
## Pure reconstruction for parked builds and Continue, through the same resolver
## as the live presenter. No process-wide WeaveMods banks are changed here.


static func inventory(build: WeaponBuild) -> LayerStack:
	if build == null:
		return LayerStack.new()
	var rules := RuleSet.from_upgrades(build.upgrades)
	var primary := build.primary_id
	if primary == &"":
		primary = StringName(rules.s(build.bar_main_rule))
	var secondary := build.secondary_id
	if secondary == &"" and build.bar_missile_level > 0:
		secondary = StringName(rules.s("missile_weapon"))
	var mods: Array[StringName] = []
	var drafts: Array[StringName] = []
	WeaveMods.resolve_cards(build.upgrades, build.recipe, mods, drafts)
	return WeaveMods.assemble(primary, build.absorbed, build.infused, secondary,
		mods, build.manual, build.from_capsules, drafts)


static func plan(build: WeaponBuild) -> Dictionary:
	if build == null:
		return {}
	# Power, fusion and capsule banks can change without a card revision.
	var stack := inventory(build)
	var cached := build.cached_family_plan()
	if not cached.is_empty() and cached.get("resolution_key") == "%d|%s|%s" % [
			build.revision, stack.signature(), WeaveVolley.selection_key(build.modifier_picks)]:
		return cached
	return WeaveVolley.resolve(stack, build.modifier_picks, build.revision)


static func families(build: WeaponBuild) -> Array[StringName]:
	var resolved := plan(build)
	var out: Array[StringName] = []
	for key in [&"delivery", &"movement", &"transformation"]:
		var selected := StringName(resolved.get(key, &""))
		if selected not in [&"", &"none", &"standard"]:
			out.append(key)
	for key in [&"element", &"trigger"]:
		var selected: Array = resolved.get(String(key) + "s", [])
		if not selected.is_empty():
			out.append(key)
	return out


static func with_modifier(build: WeaponBuild, id: StringName) -> Array[Dictionary]:
	if _catalog == null:
		_catalog = ModifierCatalog.load_dir()
	var catalog := _catalog
	var family := catalog.family_of(id)
	if family == &"":
		return []
	var definition := ArchetypeAdmission.definition(build.archetype_id)
	if definition != null and not catalog.compatible_with_archetype(definition, id):
		return []
	var picks := build.modifier_picks.duplicate(true)
	if picks.is_empty():
		picks = LegacyLayerBridge.picks(inventory(build))
	# Single family slots are deliberate replacements, not competing raw picks.
	if family in [&"delivery", &"movement", &"transformation"]:
		for index in range(picks.size() - 1, -1, -1):
			if StringName(picks[index].get("family", &"")) == family:
				picks.remove_at(index)
	var selected: Array[StringName] = []
	for pick in picks:
		selected.append(StringName(pick.get("id", &"")))
	if not bool(catalog.can_add(selected, id).get("ok", false)):
		return []
	var entry := catalog.modifier(id)
	picks.append({"family": family, "id": id, "params": (entry.get("params", {}) as Dictionary).duplicate(true)})
	return picks
