class_name ArchetypeEvolutionPolicy
extends RefCounted
## Evolution prerequisites come from accepted family selections, not raw owned
## inventory or mechanic snapshots. Campaign and lab share this install gate.


static func card_id(archetype: StringName, evolution: StringName) -> StringName:
	return StringName("archetype_%s_%s" % [archetype, evolution])


static func missing(build: WeaponBuild, archetype: StringName, evolution: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if build == null or build.archetype_id != archetype:
		out.append("Equip %s" % String(archetype).capitalize())
		return out
	var definition := ArchetypeLibrary.load_dir().get_def(archetype)
	var row := definition.evolution(evolution) if definition != null else {}
	if row.is_empty():
		out.append("Unknown evolution")
		return out
	var selected := BuildFamilySelection.families(build)
	for requirement: Variant in row.get("requires", []):
		if not selected.has(StringName(requirement)):
			out.append("Select %s" % String(requirement).capitalize())
	return out


static func can_install(build: WeaponBuild, card: UpgradeDef) -> bool:
	return card != null and card.evolution_id != &"" and build != null \
		and build.archetype_id == card.archetype_id \
		and ArchetypeAdmission.permits(card.archetype_id) \
		and not build.upgrade_ids.has(card.id) \
		and missing(build, card.archetype_id, card.evolution_id).is_empty()


static func eligible(run: RunState, registry: UpgradeRegistry) -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	if run == null or run.rack == null:
		return out
	for card in registry.all():
		if card.evolution_id == &"" or registry.is_banished(card.id):
			continue
		for build in run.rack.slots:
			if can_install(build, card):
				out.append(card)
				break
	out.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool: return String(a.id) < String(b.id))
	return out


static func offer(run: RunState, registry: UpgradeRegistry) -> UpgradeDef:
	var choices := eligible(run, registry)
	if choices.is_empty():
		return null
	var rng := SeededRng.new(SeededRng.derive(run.run_seed, "evolution:%d" % run.sector))
	return choices[rng.randi_range(0, choices.size() - 1)]


static func restored(build: WeaponBuild, ids: Array[StringName], registry: UpgradeRegistry) -> Array[StringName]:
	var out: Array[StringName] = []
	if registry == null:
		return out
	for id in ids:
		var card := registry.get_def(card_id(build.archetype_id, id))
		if card == null or card.evolution_id != id or not build.upgrade_ids.has(card.id):
			continue
		if missing(build, build.archetype_id, id).is_empty() and not out.has(id):
			out.append(id)
	return out
