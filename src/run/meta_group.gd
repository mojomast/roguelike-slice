class_name MetaGroup
extends RefCounted
## Session glue for LoadoutPresets, DraftBalancer and GhostTrail.
## MetaShell owns one instance. RunController reads it once the shell is on
## the UI layer. Nothing here is an autoload, and an empty selection leaves
## the run on the classic deck with the vanilla draft.

var presets := LoadoutPresets.new()
var balancer := DraftBalancer.new()
var live_trail := GhostTrail.new()
var best_trail: GhostTrail
var selected := ""
var preset_path := ""
var ghost_path := ""
var run_seed := 0
var ghost: GhostShip

var _shape_serial := 0


func load_files() -> void:
	_load_presets()
	_load_ghost()
	if presets.presets().is_empty():
		_seed_builtins()
		save_presets()


func save_presets() -> void:
	if preset_path == "":
		return
	var body := presets.to_dict()
	body["selected"] = selected
	var file := FileAccess.open(preset_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(body))


## Steps through the saved names and then back to "no preset".
func cycle(direction: int) -> String:
	var names := presets.presets()
	if names.is_empty():
		selected = ""
		save_presets()
		return selected
	var index := names.find(selected)
	if selected == "" or index < 0:
		selected = names[0] if direction >= 0 else names[names.size() - 1]
	else:
		var step := 1 if direction >= 0 else -1
		var next := index + step
		if next < 0 or next >= names.size():
			selected = ""
		else:
			selected = names[next]
	save_presets()
	return selected


func select_name(preset_name: String) -> bool:
	var clean := preset_name.strip_edges()
	if clean == "":
		selected = ""
		save_presets()
		return true
	if not presets.presets().has(clean):
		return false
	selected = clean
	save_presets()
	return true


## The selected preset validated against the caller's known ids.
## Empty selection returns an empty dictionary (found is absent).
func applied(known_weapons: Array, known_modifiers: Array) -> Dictionary:
	if selected == "":
		return {}
	return presets.apply(selected, known_weapons, known_modifiers)


func begin_run(seed: int) -> void:
	run_seed = seed
	_shape_serial = 0
	balancer = DraftBalancer.new()
	live_trail = GhostTrail.new()


func next_salt() -> int:
	_shape_serial += 1
	return SeededRng.derive(run_seed, "shape:%d" % _shape_serial)


## Adds the loadout weapon and modifier patches. Options are granted later,
## once the power bar exists.
func grant_rules(run: RunState, loadout: Dictionary) -> void:
	var weapon := StringName(String(loadout.get("weapon", "")))
	if weapon != &"" and WeaponLibrary.get_weapon(weapon) != null:
		if run.rules().s("shot_weapon") != String(weapon):
			var gun := UpgradeDef.new()
			gun.id = &"loadout_weapon"
			gun.display_name = "Loadout"
			gun.effects = {"shot_weapon": String(weapon)}
			run.add_upgrade(gun)
	var mods: Variant = loadout.get("modifiers", [])
	if not mods is Array:
		return
	var mod_list: Array = mods
	var known := {}
	for def in ModifierDef.load_all():
		known[String(def.id)] = def
	for item in mod_list:
		var id := String(item)
		if not known.has(id):
			continue
		var mod: ModifierDef = known[id] as ModifierDef
		if mod == null:
			continue
		var patch := UpgradeDef.new()
		patch.id = StringName("loadout_%s" % id)
		patch.display_name = mod.display_name
		patch.effects = mod.effects.duplicate()
		run.add_upgrade(patch)


func grant_options(world: GameWorld, loadout: Dictionary) -> void:
	var count := int(loadout.get("options", 0))
	if count <= 0 or world == null or world.controller == null:
		return
	var bar := world.controller.receiver.bar
	var cap := bar.max_level(&"option")
	bar.levels[&"option"] = clampi(count, 0, cap)


func attach_ghost(world: GameWorld) -> void:
	if world == null:
		return
	var old := world.get_node_or_null("GhostShip")
	if old != null:
		world.remove_child(old)
		old.free()
	ghost = GhostShip.new()
	ghost.name = "GhostShip"
	ghost.live = live_trail
	ghost.best = best_trail
	world.add_child(ghost)


## Writes the live trail when it is long enough to replay.
func keep_best() -> bool:
	if live_trail.sample_count() < 2 or ghost_path == "":
		return false
	var bytes := live_trail.to_packed()
	best_trail = GhostTrail.from_packed(bytes)
	var file := FileAccess.open(ghost_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	if ghost != null and is_instance_valid(ghost):
		ghost.best = best_trail
	return true


## Replaces a vanilla draft once the run has tags or recent offers.
## The first offer of a fresh run is returned unchanged.
func balance_offer(registry: UpgradeRegistry, owned_ids: Array, salt: int, vanilla: Array) -> Array:
	var tags := _tags_for(registry, owned_ids)
	if tags.is_empty() and _recent_ids().is_empty():
		_note_defs(vanilla)
		return vanilla
	var count := vanilla.size()
	if count <= 0:
		count = RunState.DRAFT_SIZE
	var living := _living(_upgrade_candidates(registry, owned_ids), tags, count)
	if living.is_empty():
		_note_defs(vanilla)
		return vanilla
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var picked: Array = balancer.draft(rng, living, tags, count)
	var out: Array = []
	for id in picked:
		var def := registry.get_def(StringName(String(id)))
		if def != null:
			out.append(def)
	if out.is_empty():
		return vanilla
	return out


## Shop stock with duplicate and off-theme cards removed when the pool allows.
func prepare_shop_pool(pool: Array, owned: Dictionary, min_count: int) -> Array:
	var living := _living(pool, owned, min_count)
	var weights := balancer.weights_for(living, owned)
	var tuned: Array = []
	for item in living:
		if not item is Dictionary:
			continue
		var entry: Dictionary = (item as Dictionary).duplicate(true)
		var id := String(entry.get("id", ""))
		if weights.has(id):
			entry["weight"] = float(weights[id])
		tuned.append(entry)
	return tuned


func note_ids(ids: Array) -> void:
	if ids.is_empty():
		return
	balancer.note_offered(ids)


## Redraws a boon offer with the same balancer. A rarity floor that the new
## set misses keeps the original offer and its history.
func shape_boon(offer: BoonOffer, registry: UpgradeRegistry, owned_ids: Array, sector: int) -> void:
	var tags := _tags_for(registry, owned_ids)
	if tags.is_empty() and _recent_ids().is_empty():
		return
	var count := offer.current_offer().size()
	if count <= 0:
		return
	var pool := offer.pool()
	var candidates: Array = []
	for boon in pool:
		var boon_tags: Array = []
		var raw_tags: Variant = boon.get("tags", [])
		if raw_tags is Array:
			for tag in raw_tags:
				boon_tags.append(String(tag))
		candidates.append({
			"id": BoonOffer.boon_id(boon),
			"tags": boon_tags,
			"weight": BoonOffer.rarity_weight(BoonOffer.boon_rarity(boon)),
		})
	var living := _living(candidates, tags, count)
	if living.is_empty():
		return
	var saved := balancer.to_dict()
	var rng := RandomNumberGenerator.new()
	rng.seed = SeededRng.derive(run_seed, "boon-balance:%d" % sector)
	var picked: Array = balancer.draft(rng, living, tags, count)
	var by_id := {}
	for boon in pool:
		by_id[BoonOffer.boon_id(boon)] = boon
	var next: Array[Dictionary] = []
	for id in picked:
		var key := String(id)
		if by_id.has(key):
			next.append(by_id[key])
	var floor := offer.floor_rarity()
	if next.size() != count or (floor != "" and not _meets_floor(next, floor)):
		balancer.from_dict(saved)
		return
	_prefer_relic(next)
	offer.set_offer(next)


func _seed_builtins() -> void:
	presets.save_preset("Standard", {
		"ship": &"standard",
		"weapon": &"shot",
		"options": 0,
		"modifiers": [],
	})
	var vanguard_mods: Array[StringName] = [&"pulse_drive"]
	presets.save_preset("Vanguard", {
		"ship": &"vanguard",
		"weapon": &"rail",
		"options": 1,
		"modifiers": vanguard_mods,
	})
	presets.save_preset("Salvo", {
		"ship": &"salvo",
		"weapon": &"missile",
		"options": 2,
		"modifiers": [],
	})


func _load_presets() -> void:
	selected = ""
	if preset_path == "" or not FileAccess.file_exists(preset_path):
		return
	var file := FileAccess.open(preset_path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	var body: Dictionary = parsed
	if not presets.from_dict(body):
		return
	var name := String(body.get("selected", ""))
	if presets.presets().has(name):
		selected = name


func _load_ghost() -> void:
	best_trail = null
	if ghost_path == "" or not FileAccess.file_exists(ghost_path):
		return
	var file := FileAccess.open(ghost_path, FileAccess.READ)
	if file == null:
		return
	var trail := GhostTrail.from_packed(file.get_buffer(file.get_length()))
	if trail.sample_count() >= 2:
		best_trail = trail


func _upgrade_candidates(registry: UpgradeRegistry, owned_ids: Array) -> Array:
	var owned := {}
	for raw in owned_ids:
		owned[String(raw)] = true
	var pool: Array = []
	for def in registry.all():
		if registry.is_banished(def.id):
			continue
		if not def.stackable and owned.has(String(def.id)):
			continue
		var tags: Array = []
		for tag in def.tags:
			tags.append(String(tag))
		pool.append({"id": String(def.id), "tags": tags, "weight": def.rarity_weight()})
	return pool


## Drops ids offered in the recent window, and off-theme cards when the build
## already has tags and enough on-theme cards remain to fill the offer.
func _living(candidates: Array, owned: Dictionary, min_count: int) -> Array:
	var recent := _recent_ids()
	var synergy: Array = []
	var fresh: Array = []
	for entry in candidates:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		if recent.has(String(item.get("id", ""))):
			continue
		fresh.append(item)
		if owned.is_empty() or _shares(item, owned):
			synergy.append(item)
	if not owned.is_empty() and synergy.size() >= min_count:
		return synergy
	if fresh.size() >= min_count:
		return fresh
	return candidates


func _recent_ids() -> Dictionary:
	var ids := {}
	var raw: Variant = balancer.to_dict().get("recent", [])
	if raw is Array:
		for entry in raw:
			if entry is Array:
				for id in entry:
					ids[String(id)] = true
	return ids


func _tags_for(registry: UpgradeRegistry, owned_ids: Array) -> Dictionary:
	var tags := {}
	if registry == null:
		return tags
	for raw in owned_ids:
		var def := registry.get_def(StringName(String(raw)))
		if def == null:
			continue
		for tag in def.tags:
			tags[String(tag)] = true
	return tags


func _shares(item: Dictionary, owned: Dictionary) -> bool:
	var raw: Variant = item.get("tags", [])
	if not raw is Array:
		return false
	for tag in raw:
		if owned.has(String(tag)):
			return true
	return false


func _note_defs(offer: Array) -> void:
	var ids: Array = []
	for item in offer:
		if item is UpgradeDef:
			ids.append(String((item as UpgradeDef).id))
	note_ids(ids)


func _meets_floor(offer: Array[Dictionary], floor: String) -> bool:
	var rank := BoonOffer.rarity_rank(floor)
	if rank < 0:
		return true
	for boon in offer:
		if BoonOffer.rarity_rank(BoonOffer.boon_rarity(boon)) >= rank:
			return true
	return false


func _prefer_relic(offer: Array[Dictionary]) -> void:
	if offer.is_empty() or BoonOffer.boon_id(offer[0]) != "scrap_windfall":
		return
	for i in range(1, offer.size()):
		if BoonOffer.boon_id(offer[i]) == "scrap_windfall":
			continue
		var first: Dictionary = offer[0]
		offer[0] = offer[i]
		offer[i] = first
		return
