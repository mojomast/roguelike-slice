class_name BuildShowcase
extends RefCounted
## Results contain only values, never references to the live rack or inventory.

static func lines(rack: WeaponRack, relics: RelicInventory) -> PackedStringArray:
	var result := PackedStringArray()
	for slot in rack.slots:
		var parts := PackedStringArray()
		for card in slot.upgrades:
			parts.append(card.display_name)
		if not slot.summary.is_empty():
			parts.append(slot.summary)
		var label := slot.label + (" • ACTIVE" if slot == rack.current() else "")
		result.append("%s   /   %s" % [label, " · ".join(parts) if not parts.is_empty() else "Stock"])
	var tiers := {}
	if relics != null:
		for synergy in relics.active_synergies():
			var tag := String(synergy["tag"])
			tiers[tag] = maxi(int(synergy["tier"]), int(tiers.get(tag, 0)))
	var bonuses := PackedStringArray()
	for tag: String in tiers:
		bonuses.append("%s T%d" % [tag.capitalize(), tiers[tag]])
	if not bonuses.is_empty():
		result.append("Synergies   /   " + " · ".join(bonuses))
	return result


static func comparison(slot: WeaponBuild, card: UpgradeDef) -> String:
	if not card.stackable and slot.upgrade_ids.has(card.id):
		return "Already installed"
	if card.evolution_id != &"":
		var needs := ArchetypeEvolutionPolicy.missing(slot, card.archetype_id, card.evolution_id)
		return "Ready to evolve · %s" % card.description if needs.is_empty() else " · ".join(needs)
	if card.modifier_id != &"":
		return card.description if not BuildFamilySelection.with_modifier(slot, card.modifier_id).is_empty() \
			else "Incompatible with this build"
	if card.archetype_id != &"":
		var definition := ArchetypeLibrary.load_dir().get_def(card.archetype_id)
		if definition != null:
			var before := "Stock gun" if slot.archetype_id == &"" else String(slot.archetype_id).capitalize()
			return "%s → %s  ·  %s" % [before, definition.display_name, definition.mechanic_summary]
		return card.description
	var rules := RuleSet.from_upgrades(slot.upgrades)
	var before := rules.values.duplicate()
	rules.apply(card)
	var changes := PackedStringArray()
	for key: Variant in card.effects:
		if before.has(key) and before[key] != rules.values[key]:
			changes.append("%s: %s → %s" % [String(key).capitalize(), _value(before[key]), _value(rules.values[key])])
	return "  ·  ".join(changes)


static func _value(value: Variant) -> String:
	if value is bool:
		return "On" if value else "Off"
	if value is float:
		return String.num(float(value), 3)
	return str(value) if str(value) != "" else "—"
