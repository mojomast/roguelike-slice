class_name WeaponLabRandomizer
extends RefCounted
## One roll owns its catalog snapshots and borrows only the editor's RNG stream.
## Never edit the source, even temporarily: it may still be displayed or equipped.

const DRAFT_ATTEMPTS := 5
const FIELDS: Array[StringName] = [
	&"primary", &"missile", &"absorbed", &"infused", &"weave", &"upgrades", &"archetype", &"evolution",
]

var _rng: SeededRng
var _open: Array[StringName] = []
var _weapons: Array[StringName] = []
var _missiles: Array[StringName] = [&""]
var _essences: Array[StringName] = []
var _layers: Array[StringName] = []
var _cards: Array[StringName] = []
var _modifiers: Array[StringName] = []
var _identities: Array[StringName] = [&""]
var _evolutions: Dictionary = {}


static func roll(source: WeaponLabConfig.BuildConfig, locked_fields: Dictionary,
		rng: SeededRng) -> WeaponLabConfig.BuildConfig:
	if source == null:
		return WeaponLabConfig.default_build(WeaponLabConfig.SLOT_A)
	var picker := WeaponLabRandomizer.new()
	for field in FIELDS:
		if not locked_fields.get(field, false):
			picker._open.append(field)
	# An evolution belongs to its identity. A locked empty selection is different:
	# it still allows any identity, but only in its base form.
	if not picker._open.has(&"evolution") and not source.evolution_ids.is_empty():
		picker._open.erase(&"archetype")
	if picker._open.is_empty() or rng == null:
		return source.duplicate_config()
	picker._rng = rng
	picker._load_catalogs()
	return picker._search(source)


func _load_catalogs() -> void:
	_weapons = WeaponLabConfig.weapon_ids()
	for id in _weapons:
		if WeaponLibrary.get_weapon(id).kind == WeaponDef.Kind.MISSILE:
			_missiles.append(id)
	for row in WeaponLabConfig.essence_catalog():
		_essences.append(row.id)
	for row in WeaponLabConfig.layer_catalog():
		_layers.append(row.id)
	for row in WeaponLabConfig.archetype_catalog():
		_identities.append(row.id)
		_evolutions[row.id] = row.evolutions
	# As in the editor, identity and evolution cards have dedicated rows.
	var cards := WeaponLabConfig.registry().all()
	cards.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool: return String(a.id) < String(b.id))
	for card in cards:
		if card.archetype_id != &"":
			continue
		if card.modifier_id != &"":
			_modifiers.append(card.id)
		else:
			_cards.append(card.id)


func _search(source: WeaponLabConfig.BuildConfig) -> WeaponLabConfig.BuildConfig:
	var original := source.to_dict()
	if _open == [&"evolution"]:
		return _try_one_edit(source)
	for _attempt in DRAFT_ATTEMPTS:
		var draft := source.duplicate_config()
		if _open.has(&"primary"):
			draft.primary = _rng.pick(_weapons)
		if _open.has(&"missile"):
			draft.missile = _rng.pick(_missiles)
		if _open.has(&"archetype"):
			draft.archetype_id = &"" if _rng.chance(0.2) else _rng.pick(_identities)
		if _open.has(&"evolution"):
			draft.evolution_ids.clear()
		var needs := _required_families(draft)
		if _open.has(&"upgrades"):
			_roll_cards(draft, needs.has(&"transformation"))
		if _open.has(&"absorbed"):
			var cap := mini(draft.rules().i("fusion_slots"), _weapons.size())
			draft.absorbed.assign(_rng.shuffled(_weapons).slice(0, _rng.randi_range(0, cap)))
		if _open.has(&"infused"):
			var count := _rng.randi_range(0, WeaponLabConfig.MAX_INFUSED)
			draft.infused.assign(_rng.shuffled(_essences).slice(0, count))
		if _open.has(&"weave"):
			_roll_weave(draft, needs)
		elif not _weave_fits(draft):
			continue
		if _open.has(&"evolution"):
			_roll_evolutions(draft)
		if draft.to_dict() != original and draft.validate().is_empty():
			return draft
	# Only do incremental edits from a known-good starting point. An invalid
	# locked id could otherwise force full validation of every catalog entry.
	if not source.validate().is_empty():
		return source.duplicate_config()
	return _try_one_edit(source)


func _required_families(draft: WeaponLabConfig.BuildConfig) -> Array[StringName]:
	var needs: Array[StringName] = []
	for row: Dictionary in _evolutions.get(draft.archetype_id, []):
		if draft.evolution_ids.has(row.id):
			for family: StringName in row.requires:
				if not needs.has(family):
					needs.append(family)
	return needs


func _roll_cards(draft: WeaponLabConfig.BuildConfig, needs_modifier: bool) -> void:
	# A locked fusion bank may rely on multiple copies of a capacity card.
	var previous := draft.upgrade_ids.duplicate()
	draft.upgrade_ids.clear()
	if not _open.has(&"absorbed") and draft.absorbed.size() > draft.rules().i("fusion_slots"):
		for id in previous:
			var card := WeaponLabConfig.registry().get_def(id)
			if card != null and card.effects.has("fusion_slots"):
				draft.upgrade_ids.append(id)
	if not _modifiers.is_empty() and (needs_modifier or _rng.chance(0.65)):
		draft.upgrade_ids.append(_rng.pick(_modifiers))
	var count := _rng.randi_range(0, 4)
	for id: StringName in _rng.shuffled(_cards):
		if count == 0 or draft.upgrade_ids.size() >= WeaponLabConfig.MAX_UPGRADES:
			break
		if not draft.upgrade_ids.has(id):
			draft.upgrade_ids.append(id)
			count -= 1


func _roll_weave(draft: WeaponLabConfig.BuildConfig, needs: Array[StringName]) -> void:
	draft.weave_layers.clear()
	var pool := _rng.shuffled(_layers)
	# Give locked prerequisites first use of the remaining kind/stack capacity.
	for family in needs:
		for id: StringName in pool:
			if ModifierCatalog.LAYER_FAMILY.get(id) == family \
					and WeaponLabConfig.can_add_weave_layer(draft, id).is_empty():
				draft.weave_layers.append(id)
				break
	var count := _rng.randi_range(1, 5)
	for id: StringName in pool:
		if draft.weave_layers.size() >= count:
			break
		if not draft.weave_layers.has(id) and WeaponLabConfig.can_add_weave_layer(draft, id).is_empty():
			draft.weave_layers.append(id)


func _roll_evolutions(draft: WeaponLabConfig.BuildConfig, force_change: bool = false) -> void:
	var previous := draft.evolution_ids.duplicate()
	draft.evolution_ids.clear()
	var rows: Array = _evolutions.get(draft.archetype_id, [])
	if rows.is_empty():
		return
	var prepared := WeaponLabConfig.build_from_config(draft, WeaponLabConfig.SLOT_A, false)
	var single: bool = ArchetypeRuntimeCatalog.spec(draft.archetype_id).get("evolutions") == &"single"
	for row: Dictionary in _rng.shuffled(rows):
		var id := ArchetypeEvolutionPolicy.card_id(draft.archetype_id, row.id)
		if not prepared.can_install(WeaponLabConfig.registry().get_def(id)):
			continue
		if force_change and previous.has(row.id):
			continue
		if force_change or _rng.chance(0.75):
			draft.evolution_ids.append(row.id)
			if single or force_change:
				break


# Reject collisions with implicit weapon, essence or card layers before the
# more expensive full identity and evolution checks.
func _weave_fits(draft: WeaponLabConfig.BuildConfig) -> bool:
	var defs: Array[UpgradeDef] = []
	for id in draft.upgrade_ids:
		var card := WeaponLabConfig.registry().get_def(id)
		if card != null:
			defs.append(card)
	return WeaponLabConfig.validate_weave_layers(draft, defs).is_empty()


# Dense locked Weaves can reject a whole reroll even when one row has room.
# Try a single edit against the original, bounded by the finite catalog sizes.
func _try_one_edit(source: WeaponLabConfig.BuildConfig) -> WeaponLabConfig.BuildConfig:
	var options := {
		&"primary": _weapons, &"missile": _missiles, &"archetype": _identities,
		&"absorbed": _weapons, &"infused": _essences, &"weave": _layers, &"upgrades": _cards + _modifiers,
	}
	var properties := {
		&"weave": &"weave_layers", &"upgrades": &"upgrade_ids", &"archetype": &"archetype_id",
	}
	for field: StringName in _rng.shuffled(_open):
		if field == &"evolution":
			var evolved := source.duplicate_config()
			_roll_evolutions(evolved, true)
			if evolved.evolution_ids != source.evolution_ids and evolved.validate().is_empty():
				return evolved
			continue
		var key: StringName = properties.get(field, field)
		for id: StringName in _rng.shuffled(options[field]):
			var draft := source.duplicate_config()
			if draft[key] is Array:
				var values: Array[StringName] = draft[key]
				if values.has(id):
					values.erase(id)
				else:
					values.append(id)
			elif draft[key] != id:
				draft[key] = id
			else:
				continue
			if _weave_fits(draft) and draft.validate().is_empty():
				return draft
	return source.duplicate_config()
