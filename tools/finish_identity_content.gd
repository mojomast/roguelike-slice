extends SceneTree
## Reproducible card generation; runtime admission still gates these resources.


func _init() -> void:
	for folder in ["res://data/archetypes", "res://data/archetypes_pending"]:
		for resource in ResourceDirectory.load_all(folder):
			var definition := resource as ArchetypeDef
			if definition == null:
				continue
			var identity := UpgradeDef.new()
			identity.id = StringName("archetype_%s" % definition.id)
			identity.display_name = definition.display_name
			identity.description = definition.mechanic_summary
			identity.rarity = UpgradeDef.Rarity.UNCOMMON
			identity.tags = PackedStringArray(["weapon", "archetype"])
			identity.archetype_id = definition.id
			identity.glyph = String(definition.id).substr(0, 2).to_upper()
			_save_new(identity)
			for row in definition.evolutions:
				var card := UpgradeDef.new()
				card.archetype_id = definition.id
				card.evolution_id = StringName(row["id"])
				card.id = StringName("archetype_%s_%s" % [definition.id, card.evolution_id])
				card.display_name = String(row["name"])
				var needs := PackedStringArray()
				for family: Variant in row["requires"]:
					needs.append(String(family).capitalize())
				card.description = "%s Requires %s with %s." % [row["effect_summary"], definition.display_name, " + ".join(needs)]
				card.rarity = UpgradeDef.Rarity.RARE
				card.tags = PackedStringArray(["weapon", "archetype", "evolution"])
				card.glyph = "EV"
				_save_new(card)
	var catalog := ModifierCatalog.load_dir()
	for row in catalog.modifiers_of(&"transformation"):
		var card := UpgradeDef.new()
		card.modifier_id = StringName(row["id"])
		card.id = StringName("family_%s" % card.modifier_id)
		card.display_name = String(row["display_name"])
		card.description = String(row["summary"]) + " Replaces this gun's transformation slot."
		card.rarity = UpgradeDef.Rarity.UNCOMMON
		card.tags = PackedStringArray(["weapon", "modifier", "transformation"])
		card.glyph = "TF"
		_save_new(card)
	quit()


func _save_new(card: UpgradeDef) -> void:
	var path := "res://data/upgrades/%s.tres" % card.id
	if not FileAccess.file_exists(path):
		var error := ResourceSaver.save(card, path)
		assert(error == OK, "Could not save %s" % path)
