class_name RunVariety
extends RefCounted
## Seeded per-run variety. A normal run (variety_seed >= 0) draws region-weighted,
## synergy-weighted drafts, and a short capsule ladder that is that seed's gun
## recipe (BuildRecipe), not the shared catalog,
## a rotating mod queue, one enemy variant and one featured pickup per sector,
## a run mutator and a starting focus. variety_seed < 0 keeps the classic roller
## so existing autopilot sims stay on the path they were tuned for.

const REGIONS := 5
const SHOWCASE_SLOTS := 3
const MODS_PER_RUN := 3
const LOADOUTS: Array[StringName] = [&"standard", &"vanguard", &"salvo"]
const FOCUSES: Array[String] = ["spread", "rail", "missile", "poison", "shock", "orbit"]
const PICKUP_TYPES: Array[StringName] = [
	&"capsule", &"medal", &"bomb",
	&"essence_arc", &"essence_beam", &"essence_blast",
	&"essence_kinetic", &"essence_pierce", &"essence_split", &"essence_wave",
]


static func roll_offer(run: RunState, registry: UpgradeRegistry) -> Array[UpgradeDef]:
	var rng := run._draft_rng
	var owned: Array = run.upgrade_ids
	var require := "weapon" if run.sector == 0 else ""
	var region := featured_region(run.variety_seed, run.sector)
	var focus := focus_id(run.variety_seed)
	var pool: Array[UpgradeDef] = []
	var weights: Array[float] = []
	for def in registry.all():
		if registry.is_banished(def.id):
			continue
		if not _build_eligible(def, run):
			continue
		if not def.stackable and owned.has(def.id) and def.archetype_id == &"" and def.modifier_id == &"":
			continue
		pool.append(def)
		weights.append(_weight(def, run, region, focus))
	var out: Array[UpgradeDef] = []
	if require != "":
		var tagged: Array[UpgradeDef] = []
		var tagged_w: Array[float] = []
		for k in pool.size():
			if require in pool[k].tags:
				tagged.append(pool[k])
				tagged_w.append(weights[k])
		if not tagged.is_empty():
			var first: UpgradeDef = rng.weighted_pick(tagged, tagged_w)
			_take(pool, weights, first)
			out.append(first)
	while out.size() < RunState.DRAFT_SIZE and not pool.is_empty():
		var pick: UpgradeDef = rng.weighted_pick(pool, weights)
		_take(pool, weights, pick)
		out.append(pick)
	var identity: UpgradeDef
	if run.sector == 0:
		identity = registry.get_def(&"archetype_mirror_engine")
	elif run.sector == 1:
		identity = registry.get_def(&"archetype_solar_lance")
	else:
		var identities := ArchetypeAdmission.ids()
		if not identities.is_empty():
			var id := identities[posmod(run.variety_seed + run.sector * 5, identities.size())]
			identity = registry.get_def(StringName("archetype_%s" % id))
	# Reserve identity and showcase independently, even when the roller already
	# picked one of them. Never inject a banished or unusable card.
	if identity != null and not registry.is_banished(identity.id) and _build_eligible(identity, run):
		_inject(out, identity, 1)
	var feature := registry.get_def(legendary_id(registry, run.variety_seed) if run.sector == 2 \
		else showcase_id(registry, run.variety_seed, run.sector))
	if feature != null and not registry.is_banished(feature.id) and _build_eligible(feature, run) \
			and (feature.stackable or not owned.has(feature.id)):
		_inject(out, feature)
	var evolution := ArchetypeEvolutionPolicy.offer(run, registry)
	if evolution != null:
		_inject(out, evolution)
	else:
		var opportunity := ArchetypeEvolutionPolicy.modifier_offer(run, registry)
		if opportunity != null:
			_inject(out, opportunity)
	return out


static func _build_eligible(card: UpgradeDef, run: RunState) -> bool:
	if card.archetype_id != &"" or card.modifier_id != &"":
		for build in run.rack.slots:
			if build.can_install(card):
				return true
		return false
	return true


## Session balancing can replace a whole hand from the context-free registry.
## Preserve the seeded identity opportunities and accept only ordinary swaps.
static func balanced(rolled: Array[UpgradeDef], shaped: Array) -> Array[UpgradeDef]:
	var out := rolled.duplicate()
	for index in mini(shaped.size(), out.size()):
		var card := shaped[index] as UpgradeDef
		if card == null or card.archetype_id != &"" or card.modifier_id != &"" or out.has(card):
			continue
		if out[index].archetype_id == &"" and out[index].modifier_id == &"":
			out[index] = card
	return out


static func simulate(seed: int, registry: UpgradeRegistry) -> Dictionary:
	var run := RunState.new(seed)
	run.variety_seed = seed
	var cards: Array[StringName] = []
	for sector in RunState.TOTAL_SECTORS:
		run.sector = sector
		for def in run.roll_draft(registry):
			if not cards.has(def.id):
				cards.append(def.id)
	var combo := featured_combo(seed)
	var variants: Array[StringName] = []
	var pickups: Array[StringName] = [&"capsule"]
	for sector in RunState.TOTAL_SECTORS:
		variants.append(variant_id(seed, sector))
		var pickup := featured_pickup(seed, sector)
		if not pickups.has(pickup):
			pickups.append(pickup)
	return {
		"cards": cards,
		"mods": mods_slotted(seed, MODS_PER_RUN),
		"variants": variants,
		"pickups": pickups,
		"combo": combo.id if combo != null else &"",
		"focus": focus_id(seed),
		"mutator": mutator_id(seed),
		"loadout": starting_loadout(seed),
		"ladder": capsule_ladder(seed),
		"legendary": legendary_id(registry, seed),
	}


static func capsule_ladder(seed: int) -> Array[StringName]:
	return BuildRecipe.gun_recipe(seed, 0)


static func featured_combo(seed: int) -> WeaveComboDef:
	var all := _sorted_combos()
	if all.is_empty():
		return null
	return all[posmod(seed, all.size())]


static func mod_queue(seed: int) -> Array[StringName]:
	return _rotate(mod_ids(), seed)


static func mods_slotted(seed: int, count: int) -> Array[StringName]:
	var queue := mod_queue(seed)
	var out: Array[StringName] = []
	for i in mini(count, queue.size()):
		out.append(queue[i])
	return out


static func variant_id(seed: int, sector: int) -> StringName:
	var ids := variant_ids()
	if ids.is_empty():
		return &""
	return ids[posmod(seed * 3 + sector, ids.size())]


static func variant_def(seed: int, sector: int) -> EnemyDef:
	var id := variant_id(seed, sector)
	var path := "res://data/enemies/%s.tres" % String(id)
	if id == &"" or not ResourceLoader.exists(path):
		return null
	return load(path) as EnemyDef


static func featured_pickup(seed: int, sector: int) -> StringName:
	return PICKUP_TYPES[posmod(seed + sector * 7, PICKUP_TYPES.size())]


static func mutator_id(seed: int) -> StringName:
	var ids := mutator_ids()
	if ids.is_empty():
		return &""
	return ids[posmod(seed, ids.size())]


static func mutator_def(seed: int) -> ModifierDef:
	var id := mutator_id(seed)
	for def in ModifierDef.load_all():
		if def.id == id:
			return def
	return null


static func starting_loadout(seed: int) -> StringName:
	return LOADOUTS[posmod(seed, LOADOUTS.size())]


static func focus_id(seed: int) -> String:
	return FOCUSES[posmod(seed, FOCUSES.size())]


static func featured_region(seed: int, sector: int) -> int:
	return posmod(seed + sector, REGIONS)


static func showcase_id(registry: UpgradeRegistry, seed: int, sector: int) -> StringName:
	var slot := -1
	if sector == 0:
		slot = 0
	elif sector == 1:
		slot = 1
	elif sector == 3:
		slot = 2
	if slot < 0:
		return &""
	var ids := card_ids(registry)
	var index := seed + slot * 50
	if index < 0 or index >= ids.size():
		return &""
	return ids[index]


static func legendary_id(registry: UpgradeRegistry, seed: int) -> StringName:
	var ids := rare_ids(registry)
	if ids.is_empty():
		return &""
	return ids[posmod(seed, ids.size())]


static func rare_ids(registry: UpgradeRegistry) -> Array[StringName]:
	var texts: Array[String] = []
	for def in registry.all():
		if def.rarity == UpgradeDef.Rarity.RARE and def.archetype_id == &"" and def.modifier_id == &"":
			texts.append(String(def.id))
	texts.sort()
	return _as_names(texts)


static func card_ids(registry: UpgradeRegistry) -> Array[StringName]:
	var texts: Array[String] = []
	for def in registry.all():
		if def.evolution_id != &"":
			continue
		if def.archetype_id != &"" and not ArchetypeAdmission.permits(def.archetype_id):
			continue
		texts.append(String(def.id))
	texts.sort()
	return _as_names(texts)


static func mod_ids() -> Array[StringName]:
	var texts: Array[String] = []
	for item in LayerLibrary.mods():
		var mod := item as LayerModDef
		if mod != null:
			texts.append(String(mod.id))
	texts.sort()
	return _as_names(texts)


static func variant_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in EndlessPool.SWARM_IDS:
		out.append(id)
	for id in EndlessPool.HEAVY_IDS:
		out.append(id)
	for id in EndlessPool.ELITE_IDS:
		out.append(id)
	return out


static func mutator_ids() -> Array[StringName]:
	var texts: Array[String] = []
	for def in ModifierDef.load_all():
		texts.append(String(def.id))
	texts.sort()
	return _as_names(texts)


static func _weight(def: UpgradeDef, run: RunState, region: int, focus: String) -> float:
	var w := def.rarity_weight()
	if _home(def.id) == region:
		w *= 3.0
	if _focus_hit(def, focus):
		w *= 2.2
	if _shares(def, run.upgrades):
		w *= 1.8
	if def.rarity == UpgradeDef.Rarity.RARE and run.sector == 2:
		w *= 4.0
	return w


static func _inject(offer: Array[UpgradeDef], def: UpgradeDef, slot: int = -1) -> void:
	if def == null or offer.is_empty():
		return
	var target := offer.size() - 1 if slot < 0 else mini(slot, offer.size() - 1)
	for index in offer.size():
		if offer[index].id == def.id:
			if slot >= 0:
				offer[index] = offer[target]
				offer[target] = def
			return
	offer[target] = def


static func _take(pool: Array[UpgradeDef], weights: Array[float], pick: UpgradeDef) -> void:
	var idx := pool.find(pick)
	if idx < 0:
		return
	pool.remove_at(idx)
	weights.remove_at(idx)


static func _shares(def: UpgradeDef, owned: Array[UpgradeDef]) -> bool:
	for card in owned:
		for tag in card.tags:
			if tag in def.tags:
				return true
	return false


static func _focus_hit(def: UpgradeDef, focus: String) -> bool:
	var blob := "%s %s" % [String(def.id), def.display_name.to_lower()]
	match focus:
		"spread":
			return _has_any(blob, ["spread", "scatter", "wave", "splat"])
		"rail":
			return _has_any(blob, ["rail", "pierce", "lance", "laser"])
		"missile":
			return _has_any(blob, ["missile", "swarm"])
		"poison":
			return _has_any(blob, ["poison", "hemo", "blood", "clot", "bleed"])
		"shock":
			return _has_any(blob, ["arc", "shock", "synapse"])
		_:
			return _has_any(blob, ["orbit", "hive", "option", "drone"])


static func _has_any(blob: String, words: Array) -> bool:
	for word in words:
		if blob.contains(String(word)):
			return true
	return false


static func _home(id: StringName) -> int:
	var acc := 0
	var text := String(id)
	for i in text.length():
		acc = (acc * 33 + text.unicode_at(i)) % 1000003
	return acc % REGIONS


static func _rotate(ids: Array[StringName], seed: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if ids.is_empty():
		return out
	var start := posmod(seed, ids.size())
	for i in ids.size():
		out.append(ids[(start + i) % ids.size()])
	return out


static func _sorted_combos() -> Array[WeaveComboDef]:
	var texts: Array[String] = []
	var by_id: Dictionary = {}
	for combo in LayerLibrary.combos():
		texts.append(String(combo.id))
		by_id[String(combo.id)] = combo
	texts.sort()
	var out: Array[WeaveComboDef] = []
	for id in texts:
		out.append(by_id[id] as WeaveComboDef)
	return out


static func _as_names(texts: Array[String]) -> Array[StringName]:
	var out: Array[StringName] = []
	for text in texts:
		out.append(StringName(text))
	return out
