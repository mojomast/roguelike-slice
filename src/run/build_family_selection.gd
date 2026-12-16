class_name BuildFamilySelection
extends RefCounted

static var _catalog: ModifierCatalog
## Pure reconstruction for parked builds and Continue, through the same resolver
## as the live presenter. No process-wide WeaveMods banks are changed here.


static func inventory(build: WeaponBuild) -> LayerStack:
	var stack := LayerStack.new()
	if build == null:
		return stack
	var rules := RuleSet.from_upgrades(build.upgrades)
	stack.merge_weapon(build.primary_id if build.primary_id != &"" else StringName(rules.s("shot_weapon")))
	for id in build.absorbed:
		stack.merge_weapon(id)
	for id in build.infused:
		stack.merge_essence(id)
	if build.secondary_id != &"":
		stack.merge_weapon(build.secondary_id)
	for id in build.manual:
		stack.slot_mod(id)
	for id in build.from_capsules:
		stack.add_layer(id)
	var draft_counts: Dictionary = {}
	for card in build.upgrades:
		var mod := LayerLibrary.mod_for_upgrade(card.id)
		if mod != null:
			stack.slot_mod(mod.id)
		else:
			var pool: Array[StringName] = build.recipe if not build.recipe.is_empty() else WeaveMods.DRAFT_LAYERS
			var id := pool[WeaveMods._index(card.id, pool.size())]
			var definition := LayerLibrary.layer(id)
			var cap := maxi(1, definition.stack_cap) if definition != null else 1
			if int(draft_counts.get(id, 0)) < cap:
				stack.add_layer(id)
				draft_counts[id] = int(draft_counts.get(id, 0)) + 1
	return stack


static func plan(build: WeaponBuild) -> Dictionary:
	if build == null:
		return {}
	var cached := build.cached_family_plan()
	return cached if not cached.is_empty() else WeaveVolley.resolve(inventory(build), build.modifier_picks, build.revision)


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
	var definition := ArchetypeLibrary.load_dir().get_def(build.archetype_id)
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
