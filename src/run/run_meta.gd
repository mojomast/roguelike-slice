class_name RunMeta
extends RefCounted
## Glue between the pure run-loop modules and RunController.
## One instance per run. It does not touch the scene tree; the controller
## applies lives, upgrades and spawns, and RunMetaPanel draws the prompts.

const LOOT: Array = [
	{"id": "scrap_chip", "weight": 70.0, "rarity": "common"},
	{"id": "scrap_cache", "weight": 22.0, "rarity": "uncommon"},
	{"id": "hull_patch", "weight": 8.0, "rarity": "common"},
	{"id": "salvage_rig", "weight": 5.0, "rarity": "uncommon"},
	{"id": "magnet_coil", "weight": 3.0, "rarity": "rare"},
	{"id": "overcharger", "weight": 2.0, "rarity": "rare"},
]
const RELICS: Array[Dictionary] = [
	{"id": "magnet_coil", "name": "Magnet Coil", "rarity": "rare", "tags": ["salvage"],
		"blurb": "Capsules drift toward the ship.", "effects": {"capsule_magnet": 48.0}},
	{"id": "overcharger", "name": "Overcharger", "rarity": "rare", "tags": ["weapon"],
		"blurb": "Shots hit a little harder.", "effects": {"damage_mult": 1.08}},
	{"id": "salvage_rig", "name": "Salvage Rig", "rarity": "uncommon", "tags": ["salvage"],
		"blurb": "Wrecks drop more capsules.", "effects": {"capsule_drop_bonus": 0.08}},
	{"id": "chain_lens", "name": "Chain Lens", "rarity": "uncommon", "tags": ["score"],
		"blurb": "Chains linger a little longer.", "effects": {"chain_window": 0.15}},
	{"id": "hull_patch", "name": "Hull Patch", "rarity": "common", "tags": ["hull"],
		"blurb": "One extra shield hit.", "effects": {"shield_hits": 1}},
	{"id": "slim_frame", "name": "Slim Frame", "rarity": "common", "tags": ["hull"],
		"blurb": "A slightly smaller hitbox.", "effects": {"hitbox_mult": 0.92}},
]
const SYNERGY_EFFECTS := {
	"salvage": {"capsule_drop_bonus": 0.05},
	"weapon": {"damage_mult": 1.05},
	"hull": {"shield_hits": 1},
	"score": {"score_mult": 1.05},
}
const MARK := "\nNext: "
const CLEAR_SCRAP := 36
const CLEAR_SCRAP_STEP := 4
const WINDFALL := 15

var graph: SectorGraph
var scrap := ScrapEconomy.new()
var shop_inv: ShopInventory
var relics := RelicInventory.new()
var unlocks := UnlockTracker.new()
var loot: LootRoller
var endless: EndlessDirector
var boons: BoonOffer
var run: RunState
var registry: UpgradeRegistry
var node_id: StringName = &""
var prompt := ""
var stock: Array[UpgradeDef] = []
var prices: Array[int] = []
var beats: Array[String] = []
var boon_ids: Array[String] = []
var last_unlock_titles: Array[String] = []
var rarity_scales: Dictionary = {}
var grunt: EnemyDef
var boss_def: BossDef
var endless_active := false
var campaign_cleared := false
var shop_waiting := false
var endless_waves := 0
var loot_rolls := 0
var shop_buys := 0
var lives_granted := 0
var checkpoints := CheckpointPlanner.new()
var rarities := RarityRoller.new()
var last_drop := ""
## Set by RunController when the meta shell is live. Null keeps the vanilla shop.
var shaper: MetaGroup

var _rarity_rng := RandomNumberGenerator.new()
var _variety_rng := RandomNumberGenerator.new()
var _enemy_cache: Dictionary = {}

var _pressure_ready := false
var _base_bullet := 1.0
var _base_rank := 1.0


func begin(p_run: RunState, p_profile: Profile, p_registry: UpgradeRegistry) -> void:
	run = p_run
	registry = p_registry
	graph = _with_showcase(SectorGraph.generate(p_run.run_seed, RunState.TOTAL_SECTORS, 2))
	node_id = &"L0_0"
	var rng := RandomNumberGenerator.new()
	rng.seed = SeededRng.derive(p_run.run_seed, "loot")
	loot = LootRoller.new(LOOT, rng)
	_rarity_rng.seed = SeededRng.derive(p_run.run_seed, "rarity")
	var tier_weights := rarities.weights_for(0.0, 0)
	rarity_scales = {
		"common": float(tier_weights[RarityRoller.Tier.COMMON]),
		"uncommon": float(tier_weights[RarityRoller.Tier.UNCOMMON]),
		"rare": float(tier_weights[RarityRoller.Tier.RARE]),
	}
	for rarity_name: String in rarity_scales:
		loot.weight_scale(rarity_name, float(rarity_scales[rarity_name]))
	var saved: Array = []
	if p_profile != null:
		for id in p_profile.unlock_ids:
			saved.append(String(id))
	unlocks.from_dict({"unlocked": saved})


func on_kill() -> String:
	loot_rolls += 1
	var id := loot.roll()
	if id.begins_with("scrap_"):
		scrap.earn(4 if id == "scrap_cache" else 1, "loot")
	elif id != "":
		var relic := _catalog(id)
		if relic.is_empty() or not relics.add(relic):
			scrap.earn(2, "loot_sold")
	var tier := rarities.roll(_rarity_rng, 0.0, run.sector if run != null else 0)
	last_drop = RarityRoller.tier_name(tier)
	if tier >= RarityRoller.Tier.RARE:
		var bonus := "overcharger" if tier > RarityRoller.Tier.RARE else "magnet_coil"
		var extra := _catalog(bonus)
		if not extra.is_empty():
			relics.add(extra)
	return id


func on_sector_cleared(sector: int) -> void:
	scrap.earn(CLEAR_SCRAP + sector * CLEAR_SCRAP_STEP, "sector")
	var next_level := sector + 1
	if checkpoints.should_checkpoint(next_level, false, 0):
		checkpoints.record(next_level, 0)


func kind_for(route_index: int) -> StringName:
	var id := _edge_id(route_index)
	return _kind_of(id) if id != &"" else SectorGraph.COMBAT


func annotate(routes: Array) -> void:
	for i in routes.size():
		var node: RunState.RouteNode = routes[i]
		var desc := node.description
		var at := desc.find(MARK)
		if at >= 0:
			desc = desc.substr(0, at)
		node.description = desc + MARK + beat_label(kind_for(i))


func commit(route_index: int) -> StringName:
	if route_index < 0:
		return SectorGraph.COMBAT
	var id := _edge_id(route_index)
	if id == &"":
		return SectorGraph.COMBAT
	node_id = id
	var kind := _kind_of(id)
	beats.append(String(kind))
	return kind


func needs_prompt(kind: StringName) -> bool:
	return kind == SectorGraph.SHOP or kind == SectorGraph.ELITE \
		or kind == SectorGraph.EVENT or kind == SectorGraph.REST


static func beat_label(kind: StringName) -> String:
	match kind:
		SectorGraph.SHOP:
			return "Shop"
		SectorGraph.EVENT:
			return "Boon"
		SectorGraph.REST:
			return "Rest"
		SectorGraph.ELITE:
			return "Elite salvage"
		SectorGraph.BOSS:
			return "Boss"
		_:
			return "Fight"


## Builds the shop or the boon offer for this arrival. Rest also grants a ship.
func present(kind: StringName, world: GameWorld) -> String:
	if kind == SectorGraph.REST:
		_grant_life(world)
	if kind == SectorGraph.SHOP or kind == SectorGraph.ELITE:
		if kind == SectorGraph.ELITE:
			scrap.earn(10, "elite")
		prepare_shop()
		return "shop"
	prepare_boon(kind)
	return "boon"


func resolve(kind: StringName, world: GameWorld) -> void:
	if present(kind, world) == "shop":
		_buy_best(world)
		close_shop()
	else:
		pick_boon(0)


func prepare_shop() -> void:
	prompt = "shop"
	scrap.new_shop()
	if shop_inv == null:
		shop_inv = ShopInventory.new()
	shop_inv.new_visit()
	_fill_stock()


func close_shop() -> void:
	scrap.interest(0.1, 4)


func buy(index: int, world: GameWorld) -> bool:
	if index < 0 or index >= stock.size():
		return false
	var def := stock[index]
	if def.modifier_id != &"" and not run.rack.current().can_install(def):
		return false
	var pre_scrap := scrap.scrap
	if not scrap.buy(def.id, prices[index]):
		return false
	if shop_inv != null:
		shop_inv.purchase(def.id, pre_scrap)
	var before := run.rules().i("extra_lives")
	run.add_upgrade(def)
	var gained := run.rules().i("extra_lives") - before
	if gained > 0:
		world.lives += gained
		EventBus.lives_changed.emit(world.lives)
	shop_buys += 1
	stock.remove_at(index)
	prices.remove_at(index)
	return true


func reroll_prompt() -> bool:
	if prompt == "shop":
		if shop_inv == null or run == null:
			return false
		var cost := shop_inv.reroll_cost()
		if not scrap.can_buy(cost):
			return false
		var rng := RandomNumberGenerator.new()
		rng.seed = SeededRng.derive(run.run_seed, "shop-reroll:%d:%d" % [run.sector, cost])
		var result := shop_inv.reroll(rng, _shaped_shop_pool(), maxi(run.sector, 1), scrap.scrap)
		if not bool(result.get("ok", false)):
			return false
		scrap.earn(int(result.get("wallet", scrap.scrap)) - scrap.scrap, "reroll")
		_sync_shop_stock()
		_note_shop()
		return true
	if boons == null:
		return false
	var cost := boons.reroll_cost()
	if cost > 0 and not scrap.can_buy(cost):
		return false
	if cost > 0:
		scrap.earn(-cost, "")
	boons.reroll()
	return true


func prepare_boon(kind: StringName) -> void:
	prompt = "boon"
	var rng := SeededRng.new(SeededRng.derive(run.run_seed, "boon:%d" % run.sector))
	boons = BoonOffer.new(_boon_pool(), rng)
	var floor := "uncommon" if kind == SectorGraph.REST else ""
	boons.make_offer(BoonOffer.DEFAULT_OFFER_COUNT, floor)
	if shaper != null and registry != null and run != null:
		shaper.shape_boon(boons, registry, _owned_ids(), run.sector)


func pick_boon(index: int) -> Dictionary:
	if boons == null:
		return {}
	var picked := boons.pick(index)
	if picked.is_empty():
		return {}
	var id := BoonOffer.boon_id(picked)
	boon_ids.append(id)
	if id == "scrap_windfall":
		scrap.earn(WINDFALL, "boon")
	else:
		var relic := _catalog(id)
		if not relic.is_empty():
			relics.add(relic)
	return picked


func skip_boon() -> int:
	if boons == null or boons.is_locked():
		return 0
	var reward := boons.skip()
	if reward > 0:
		scrap.earn(reward, "boon_skip")
	return reward


func display_name(id: String) -> String:
	return _name_of(id)


func apply_relics(rules: RuleSet) -> RuleSet:
	if relics.size() == 0:
		return rules
	var patched := RuleSet.new()
	patched.values = rules.values.duplicate()
	for item in relics.items():
		_apply_effects(patched, String(item["id"]), _effects_of(String(item["id"])))
	var seen := {}
	for syn in relics.active_synergies():
		var tag := String(syn["tag"])
		if seen.has(tag):
			continue
		seen[tag] = true
		var bonus: Dictionary = SYNERGY_EFFECTS.get(tag, {})
		_apply_effects(patched, StringName(String(syn["id"])), bonus)
	return patched


func finish_unlocks(profile: Profile) -> void:
	if profile == null:
		return
	var newly := unlocks.evaluate(profile.unlock_stats())
	profile.unlock_ids = PackedStringArray()
	for id in unlocks.unlocked_ids():
		profile.unlock_ids.append(id)
	last_unlock_titles.clear()
	for id in newly:
		last_unlock_titles.append(unlocks.title_of(id))
	profile.save()


func stamp_stats(stats: Dictionary) -> void:
	stats["scrap"] = scrap.scrap
	var names := PackedStringArray()
	for item in relics.items():
		names.append(_name_of(String(item["id"])))
	stats["relics"] = ", ".join(names)
	stats["unlocks"] = last_unlock_titles.duplicate()
	stats["endless_waves"] = endless_waves
	stats["meta_beats"] = ", ".join(beats)
	var saved := checkpoints.latest()
	if not saved.is_empty():
		var depth := int(saved.get("level_index", 0))
		var penalty := checkpoints.respawn_penalty(depth, 0)
		stats["checkpoint"] = depth
		stats["checkpoint_score_mult"] = float(penalty.get("score_mult", 1.0))


func start_endless(p_grunt: EnemyDef, p_boss: BossDef) -> void:
	endless = EndlessDirector.new()
	endless_active = true
	campaign_cleared = true
	grunt = p_grunt
	boss_def = p_boss
	_pressure_ready = false
	_enemy_cache.clear()
	var seed_value := run.run_seed if run != null else 0
	_variety_rng.seed = SeededRng.derive(seed_value, "endless-variety")


func on_endless_tick(world: GameWorld, dt: float, alive: int) -> void:
	if endless == null:
		return
	var report := endless.tick(dt, alive)
	_apply_pressure(world, report)
	var request := String(report.get("request", ""))
	if request == "spawn_wave":
		_spawn_wave(world, report)
	elif request == "spawn_boss":
		if not _spawn_endless_boss(world, int(report.get("wave_index", 0)) + 1):
			_spawn_wave(world, report)
		endless_waves = endless.wave_index + 1
	elif request == "offer_shop":
		shop_waiting = true


func wallet_text() -> String:
	var text := "SCRAP %d" % scrap.scrap
	if relics.size() > 0:
		text += "   ·   %d RELICS" % relics.size()
	if endless_active:
		text += "   ·   ENDLESS %d" % (endless_waves + 1)
	var saved := checkpoints.latest()
	if not saved.is_empty():
		text += "   ·   CHK %d" % int(saved.get("level_index", 0))
	if last_drop != "":
		text += "   ·   %s DROP" % last_drop
	return text


func _fill_stock() -> void:
	if registry == null or run == null:
		stock.clear()
		prices.clear()
		return
	if shop_inv == null:
		shop_inv = ShopInventory.new()
	var rng := RandomNumberGenerator.new()
	var visit := int(shop_inv.to_dict().get("rerolls_used", 0))
	rng.seed = SeededRng.derive(run.run_seed, "shop:%d:%d" % [run.sector, visit])
	shop_inv.generate(rng, _shaped_shop_pool(), maxi(run.sector, 1), RunState.DRAFT_SIZE)
	_sync_shop_stock()
	_note_shop()


func _shaped_shop_pool() -> Array:
	var pool := _shop_pool()
	if shaper == null:
		return pool
	return shaper.prepare_shop_pool(pool, _owned_tags(), RunState.DRAFT_SIZE)


func _note_shop() -> void:
	if shaper == null:
		return
	var ids: Array = []
	for def in stock:
		ids.append(String(def.id))
	shaper.note_ids(ids)


func _owned_ids() -> Array:
	var ids: Array = []
	if run == null:
		return ids
	for raw in run.upgrade_ids:
		ids.append(raw)
	return ids


func _owned_tags() -> Dictionary:
	var tags := {}
	if registry == null or run == null:
		return tags
	for raw in run.upgrade_ids:
		var def := _upgrade_by_id(StringName(raw))
		if def == null:
			continue
		for tag in def.tags:
			tags[String(tag)] = true
	return tags


func _shop_pool() -> Array:
	var pool: Array = []
	if registry == null or run == null:
		return pool
	for def in registry.all():
		# First-proof identities enter through authored drafts; preserve the
		# ordinary upgrade shop's seeded stock and economy.
		if def.archetype_id != &"":
			continue
		# Classic shop draws retain their pre-identity pool, like classic drafts.
		if run.variety_seed < 0 and def.modifier_id != &"":
			continue
		if def.id == &"" or run.upgrade_ids.has(def.id) or scrap.owns(def.id):
			continue
		var tags: Array[String] = []
		for tag in def.tags:
			tags.append(String(tag))
		pool.append({
			"id": String(def.id),
			"base_price": scrap.price_for(def.rarity_name(), 1),
			"weight": def.rarity_weight(),
			"tags": tags,
		})
	return pool


func _sync_shop_stock() -> void:
	stock.clear()
	prices.clear()
	if shop_inv == null or registry == null:
		return
	for entry_any in shop_inv.stock():
		var entry: Dictionary = entry_any
		var def := _upgrade_by_id(StringName(String(entry.get("id", ""))))
		if def == null:
			continue
		stock.append(def)
		prices.append(int(entry.get("price", 1)))


func _upgrade_by_id(id: StringName) -> UpgradeDef:
	if registry == null:
		return null
	for def in registry.all():
		if def.id == id:
			return def
	return null


func _buy_best(world: GameWorld) -> void:
	var best := -1
	var best_rank := -1
	for i in stock.size():
		if not scrap.can_buy(prices[i]):
			continue
		var rank := BoonOffer.rarity_rank(stock[i].rarity_name())
		if rank > best_rank:
			best_rank = rank
			best = i
	if best >= 0:
		buy(best, world)


func _spawn_wave(world: GameWorld, report: Dictionary) -> void:
	if grunt == null:
		return
	var count := clampi(int(round(float(report.get("budget", 8.0)) / EndlessDirector.BASE_BUDGET)), 1, 5)
	var wave := int(report.get("wave_index", 0)) + 1
	var ids := EndlessPool.pick_enemy_ids(wave, _variety_rng.randf())
	for i in count:
		world.spawn_extra(_enemy_for_slot(ids, i), Vector2(1260.0, 120.0 + float(i) * 110.0))
	if endless != null:
		endless_waves = endless.wave_index + 1


func _enemy_for_slot(ids: Array[StringName], slot: int) -> EnemyDef:
	if ids.is_empty():
		return grunt
	var def := _load_enemy(ids[slot % ids.size()])
	return def if def != null else grunt


func _load_enemy(id: StringName) -> EnemyDef:
	if id == &"":
		return null
	if _enemy_cache.has(id):
		return _enemy_cache[id] as EnemyDef
	var def: EnemyDef = null
	var path := "res://data/enemies/%s.tres" % String(id)
	if ResourceLoader.exists(path):
		def = load(path) as EnemyDef
	_enemy_cache[id] = def
	return def


func _spawn_endless_boss(world: GameWorld, wave: int) -> bool:
	var def := boss_def
	var path := EndlessPool.pick_boss_path(wave)
	if path != "" and ResourceLoader.exists(path):
		var picked := load(path) as BossDef
		if picked != null:
			def = picked
	if def == null:
		return false
	world.spawn_extra_boss(def)
	return true


func _apply_pressure(world: GameWorld, report: Dictionary) -> void:
	if world.ctx.rules == null:
		return
	if not _pressure_ready:
		_base_bullet = world.ctx.rules.f("bullet_speed_mult")
		_base_rank = world.ctx.rules.f("rank_rate")
		_pressure_ready = true
	world.ctx.rules.values["bullet_speed_mult"] = _base_bullet * float(report.get("bullet_mult", 1.0))
	world.ctx.rules.values["rank_rate"] = _base_rank * float(report.get("speed_mult", 1.0))


func _grant_life(world: GameWorld) -> void:
	world.lives += 1
	lives_granted += 1
	EventBus.lives_changed.emit(world.lives)


func _edge_id(route_index: int) -> StringName:
	if graph == null or route_index < 0:
		return &""
	var edges := graph.edges_from(node_id)
	if edges.is_empty():
		return &""
	return edges[mini(route_index, edges.size() - 1)]


func _kind_of(id: StringName) -> StringName:
	if graph == null:
		return SectorGraph.COMBAT
	for node in graph.nodes():
		if StringName(String(node["id"])) == id:
			return StringName(String(node["kind"]))
	return SectorGraph.COMBAT


func _boon_pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for relic in RELICS:
		pool.append({
			"id": String(relic["id"]),
			"rarity": String(relic["rarity"]),
			"tags": relic["tags"],
		})
	pool.append({"id": "scrap_windfall", "rarity": "common", "tags": ["scrap"]})
	return pool


func _catalog(id: String) -> Dictionary:
	for relic in RELICS:
		if String(relic["id"]) == id:
			return relic.duplicate(true)
	return {}


func _effects_of(id: String) -> Dictionary:
	var relic := _catalog(id)
	var effects: Variant = relic.get("effects", {})
	return effects if effects is Dictionary else {}


func _name_of(id: String) -> String:
	if id == "scrap_windfall":
		return "Scrap Windfall"
	var relic := _catalog(id)
	return String(relic.get("name", id))


func boon_blurb(id: String) -> String:
	if id == "scrap_windfall":
		return "Bank %d scrap and fly on." % WINDFALL
	var relic := _catalog(id)
	return String(relic.get("blurb", ""))


func _apply_effects(rules: RuleSet, id: StringName, effects: Dictionary) -> void:
	if effects.is_empty():
		return
	var patch := UpgradeDef.new()
	patch.id = id
	patch.effects = effects
	rules.apply(patch)


## The generated graph stays seeded. The first two junctions always offer a
## shop and a boon on the default route so a normal run actually opens them.
func _with_showcase(source: SectorGraph) -> SectorGraph:
	var data := source.to_dict()
	var nodes: Array = data["nodes"]
	for i in nodes.size():
		var node: Dictionary = nodes[i]
		var id := String(node.get("id", ""))
		if id == "L1_0":
			node["kind"] = "shop"
		elif id == "L1_1":
			node["kind"] = "event"
		elif id == "L2_0":
			node["kind"] = "rest"
		nodes[i] = node
	data["nodes"] = nodes
	var edges: Dictionary = data["edges"]
	var ordered: Array[String] = ["L1_0", "L1_1"]
	var raw: Array = edges.get("L0_0", [])
	for item in raw:
		var edge := String(item)
		if edge != "L1_0" and edge != "L1_1":
			ordered.append(edge)
	edges["L0_0"] = ordered
	data["edges"] = edges
	return SectorGraph.from_dict(data)
