class_name RunState
extends RefCounted
## Everything that persists across sectors in one run. Pure data; the
## RunController node drives it. Five sectors play the five levels with rising
## rank; a draft of rule-bending upgrades and a branching sector route choice
## follow each sector.

const TOTAL_SECTORS := 5
const START_LIVES := 3
const DRAFT_SIZE := 3
const MAP_COLUMNS := TOTAL_SECTORS
const MIN_NODES_PER_COLUMN := 2
const MAX_NODES_PER_COLUMN := 3
const ROUTE_CHOICES := 2
const DEFAULT_DECK_ID := &"classic"

## Data-driven route archetypes used to populate the seeded sector map.
## Rule keys must exist in RuleSet.DEFAULTS.
const ROUTE_ARCHETYPES: Array[Dictionary] = [
	{
		"kind": &"hot_sector",
		"display_name": "Hot Sector",
		"description": "Rank +1  ·  Rarer draft cards",
		"rank_delta": 1,
		"rarity_bonus": 1.5,
		"rule_effects": {},
		"color": Color(1.0, 0.35, 0.38),
		"glyph": "▲",
	},
	{
		"kind": &"salvage_run",
		"display_name": "Salvage Run",
		"description": "More capsules  ·  Fewer points",
		"rank_delta": 0,
		"rarity_bonus": 0.0,
		"rule_effects": {"capsule_drop_bonus": 0.25, "score_mult": 0.75},
		"color": Color(0.35, 0.95, 0.72),
		"glyph": "◈",
	},
	{
		"kind": &"bounty_corridor",
		"display_name": "Bounty Corridor",
		"description": "Score x1.35  ·  Faster enemy fire",
		"rank_delta": 0,
		"rarity_bonus": 0.0,
		"rule_effects": {"score_mult": 1.35, "bullet_speed_mult": 1.12},
		"color": Color(1.0, 0.85, 0.32),
		"glyph": "★",
	},
	{
		"kind": &"standard_sector",
		"display_name": "Standard Sector",
		"description": "Steady rank  ·  Balanced drops",
		"rank_delta": 0,
		"rarity_bonus": 0.0,
		"rule_effects": {},
		"color": Color(0.45, 0.85, 1.0),
		"glyph": "◆",
	},
]


## One node on the branching sector map. Data-only Resource so route effects
## live in exported fields rather than scattered code constants.
class RouteNode extends Resource:
	@export var id: StringName = &""
	@export var kind: StringName = &""
	@export var display_name: String = ""
	@export var description: String = ""
	@export var column: int = 0
	@export var row: int = 0
	@export var level_id: StringName = &""
	@export var rank_delta: int = 0
	@export var rarity_bonus: float = 0.0
	@export var rule_effects: Dictionary = {}
	@export var next_ids: Array[StringName] = []
	@export var color: Color = Color(0.45, 0.85, 1.0)
	@export var glyph: String = "◆"


var run_seed: int
var sector := 0
var rank_bonus := 0
var deck_id: StringName = DEFAULT_DECK_ID
var start_level_id: StringName = &""
var upgrade_ids: Array[StringName] = []
var upgrades: Array[UpgradeDef] = []
var score := 0
var stats := {"kills": 0, "grazes": 0, "deaths": 0, "capsules": 0, "max_chain": 0, "sectors_cleared": 0}
var sector_map: Array = []
var current_route: RouteNode = null
var active_route: RouteNode = null
var visited_route_ids: Array[StringName] = []
## Pew Pressure level (0 = classic rules) and its cumulative conditions.
var pressure := 0
var pressure_conditions: Array[UpgradeDef] = []
## "YYYYMMDD" for a Daily Run, "" otherwise.
var daily_date := ""
## 1 keeps the shipped level order. 2-4 rotate regions 1-4 and leave the finale last.
var campaign_start := 1
## -1 keeps the classic draft roller. A live run sets this to run_seed.
var variety_seed := -1
## Two guns. `upgrades` is always the active slot's array.
var rack := WeaponRack.new()
## Optional acquisition progress; old Continue snapshots skip the fresh opening.
var weapon_opening_done := false
var weapon_offer_sector := -1

var _draft_rng: SeededRng
var _route_by_id: Dictionary = {}
var _effect_engine: EffectEngine = null


func _init(p_seed: int, p_start_level: StringName = &"", p_deck_id: StringName = DEFAULT_DECK_ID,
		p_campaign_start: int = 1) -> void:
	run_seed = p_seed
	start_level_id = p_start_level
	deck_id = p_deck_id if p_deck_id != &"" else DEFAULT_DECK_ID
	campaign_start = StageCampaign.clamp_start(p_campaign_start)
	_draft_rng = SeededRng.new(SeededRng.derive(p_seed, "draft"))
	upgrades = rack.current().upgrades
	upgrade_ids = rack.current().upgrade_ids
	_build_sector_map()


func is_final_sector() -> bool:
	return sector >= TOTAL_SECTORS - 1


## Effective rank index passed to GameWorld.begin_sector(). Route choices such
## as Hot Sector shift this relative to the base sector index.
func sector_rank() -> int:
	return maxi(0, sector + rank_bonus)


func current_level_id() -> StringName:
	return current_route.level_id if current_route != null else &""


## Applies Pew Pressure conditions 1..level. Level 0 leaves rules untouched.
func set_pressure(level: int) -> void:
	pressure = clampi(level, 0, RunOptions.MAX_PRESSURE)
	pressure_conditions = RunOptions.conditions(pressure)


func is_daily() -> bool:
	return daily_date != ""


func mode() -> String:
	return RunOptions.mode_for(pressure, is_daily())


func rules() -> RuleSet:
	var rs := RuleSet.from_upgrades(upgrades)
	for condition in pressure_conditions:
		rs.apply(condition)
	if active_route != null and not active_route.rule_effects.is_empty():
		var route_patch := UpgradeDef.new()
		route_patch.id = active_route.id
		route_patch.effects = active_route.rule_effects
		rs.apply(route_patch)
	if _effect_engine != null and not _effect_engine.active().is_empty():
		rs.values = _effect_engine.apply_to_rules(rs.values)
	return rs


func start_lives() -> int:
	return START_LIVES + rules().i("extra_lives")


func sector_rng() -> SeededRng:
	return SeededRng.new(SeededRng.derive(run_seed, "sector:%d" % sector))


## The first draft always offers one weapon-transforming card so every run
## gets to see the slot rewiring (Balatro shops always show a Joker).
func roll_draft(registry: UpgradeRegistry) -> Array[UpgradeDef]:
	if variety_seed >= 0:
		return RunVariety.roll_offer(self, registry)
	var tag := "weapon" if sector == 0 else ""
	var rarity_bonus := active_route.rarity_bonus if active_route != null else 0.0
	if rarity_bonus <= 0.0:
		# Classic seeds predate mechanic identities. Their pool and RNG sequence
		# stay stable; live campaigns opt into identities through RunVariety.
		return registry.roll_offer(_draft_rng, upgrade_ids, DRAFT_SIZE, tag, false)
	return _roll_boosted_draft(registry, tag, rarity_bonus)


func _roll_boosted_draft(registry: UpgradeRegistry, require_tag: String,
		rarity_bonus: float) -> Array[UpgradeDef]:
	var pool: Array[UpgradeDef] = []
	var weights: Array[float] = []
	for def in registry.all():
		if def.archetype_id != &"" or def.modifier_id != &"":
			continue
		if registry.is_banished(def.id):
			continue
		if not def.stackable and upgrade_ids.has(def.id):
			continue
		pool.append(def)
		weights.append(def.rarity_weight() * (1.0 + float(def.rarity) * rarity_bonus))
	var out: Array[UpgradeDef] = []
	if require_tag != "":
		var tagged: Array[UpgradeDef] = []
		var tagged_w: Array[float] = []
		for k in pool.size():
			if require_tag in pool[k].tags:
				tagged.append(pool[k])
				tagged_w.append(weights[k])
		if not tagged.is_empty():
			var first: UpgradeDef = _draft_rng.weighted_pick(tagged, tagged_w)
			var idx := pool.find(first)
			pool.remove_at(idx)
			weights.remove_at(idx)
			out.append(first)
	while out.size() < DRAFT_SIZE and not pool.is_empty():
		var pick: UpgradeDef = _draft_rng.weighted_pick(pool, weights)
		var idx := pool.find(pick)
		pool.remove_at(idx)
		weights.remove_at(idx)
		out.append(pick)
	return out


func add_upgrade(def: UpgradeDef) -> void:
	if def.archetype_id != &"" or def.modifier_id != &"":
		rack.current().install(def)
		return
	upgrade_ids.append(def.id)
	upgrades.append(def)


func add_conditional_effect(def: ConditionalEffect) -> bool:
	if _effect_engine == null:
		_effect_engine = EffectEngine.new()
	return _effect_engine.add_effect(def)


func notify_effect(trigger: ConditionalEffect.Trigger, ctx: Dictionary = {}) -> int:
	if _effect_engine == null:
		return 0
	return _effect_engine.notify(trigger, ctx)


func tick_effects(dt: float) -> void:
	if _effect_engine != null:
		_effect_engine.tick(dt)


func record_sector(world_stats: Dictionary, world_score: int, max_chain: int, cleared: bool) -> void:
	score = world_score
	for k in ["kills", "grazes", "deaths", "capsules"]:
		stats[k] = int(world_stats.get(k, 0))
	stats.max_chain = maxi(stats.max_chain, max_chain)
	if cleared:
		stats.sectors_cleared += 1


func advance() -> void:
	sector += 1


func route_by_id(id: StringName) -> RouteNode:
	return _route_by_id.get(id) as RouteNode


## The two routes reachable from the current node in the next column.
func offered_routes() -> Array[RouteNode]:
	var out: Array[RouteNode] = []
	if is_final_sector() or current_route == null:
		return out
	for next_id in current_route.next_ids:
		var node := route_by_id(next_id)
		if node != null:
			out.append(node)
	return out


## Commits a route choice from offered_routes(), updating rank_bonus and the
## active route modifiers for the next sector.
func choose_route(route_id: StringName) -> RouteNode:
	for node in offered_routes():
		if node.id == route_id:
			current_route = node
			active_route = node
			rank_bonus += node.rank_delta
			visited_route_ids.append(node.id)
			return node
	return null


## Deterministic compact summary of the generated map (for tests and logging).
func map_signature() -> Array[String]:
	var out: Array[String] = []
	for col_any in sector_map:
		var col: Array = col_any
		for node_any in col:
			var node: RouteNode = node_any
			var edges := PackedStringArray()
			for nid in node.next_ids:
				edges.append(String(nid))
			out.append("%s:%s:%s->%s" % [String(node.id), String(node.kind), String(node.level_id), ",".join(edges)])
	return out


func _build_sector_map() -> void:
	sector_map.clear()
	_route_by_id.clear()
	visited_route_ids.clear()
	var rng := SeededRng.new(SeededRng.derive(run_seed, "sector_map"))
	for col in MAP_COLUMNS:
		var count := rng.randi_range(MIN_NODES_PER_COLUMN, MAX_NODES_PER_COLUMN)
		var kinds := _column_kinds(col, count, rng)
		var col_nodes: Array[RouteNode] = []
		for row in count:
			var node := _make_route_node(col, row, kinds[row], rng)
			col_nodes.append(node)
			_route_by_id[node.id] = node
		sector_map.append(col_nodes)
	for col in MAP_COLUMNS - 1:
		_connect_columns(sector_map[col], sector_map[col + 1], col == 0, rng)
	current_route = sector_map[0][0]
	active_route = null
	visited_route_ids.append(current_route.id)


func _column_kinds(col: int, count: int, rng: SeededRng) -> Array[StringName]:
	if col == 0:
		var entry: Array[StringName] = [&"standard_sector"]
		var extras: Array = rng.shuffled([&"salvage_run", &"bounty_corridor", &"hot_sector"])
		for i in range(1, count):
			entry.append(extras[i - 1] as StringName)
		return entry
	var pool: Array = [&"hot_sector", &"salvage_run"]
	if count >= 3:
		pool.append(&"bounty_corridor")
	var shuffled: Array = rng.shuffled(pool)
	var out: Array[StringName] = []
	for k in shuffled:
		out.append(k as StringName)
	return out


func _make_route_node(col: int, row: int, kind: StringName, rng: SeededRng) -> RouteNode:
	var arch := _archetype_for(kind)
	var node := RouteNode.new()
	node.id = StringName("c%d_r%d" % [col, row])
	node.kind = kind
	node.display_name = String(arch.get("display_name", "Sector"))
	node.description = String(arch.get("description", ""))
	node.column = col
	node.row = row
	node.level_id = _pick_level_id(col, rng, start_level_id)
	# The pick above still burns the map RNG so a region-1 run stays identical.
	# A later start only replaces the level id; the route graph is unchanged.
	if campaign_start > 1:
		var rotated := StageCampaign.level_id_for_column(campaign_start, col)
		if rotated != &"":
			node.level_id = rotated
	node.rank_delta = int(arch.get("rank_delta", 0))
	node.rarity_bonus = float(arch.get("rarity_bonus", 0.0))
	var effects_src: Dictionary = arch.get("rule_effects", {})
	node.rule_effects = effects_src.duplicate()
	node.color = arch.get("color", Color(0.45, 0.85, 1.0)) as Color
	node.glyph = String(arch.get("glyph", "◆"))
	return node


func _connect_columns(from_col: Array, to_col: Array, is_entry_col: bool, rng: SeededRng) -> void:
	var incoming := {}
	for i in from_col.size():
		var src: RouteNode = from_col[i]
		var picked: Array[RouteNode] = []
		if to_col.size() <= ROUTE_CHOICES:
			for dst_any in to_col:
				picked.append(dst_any as RouteNode)
		elif is_entry_col and i == 0:
			var hot: RouteNode = null
			var others: Array[RouteNode] = []
			for dst_any in to_col:
				var dst: RouteNode = dst_any
				if dst.kind == &"hot_sector" and hot == null:
					hot = dst
				else:
					others.append(dst)
			if hot != null:
				picked.append(hot)
			if not others.is_empty():
				picked.append(rng.pick(others) as RouteNode)
		else:
			var shuffled: Array = rng.shuffled(to_col)
			for k in mini(ROUTE_CHOICES, shuffled.size()):
				picked.append(shuffled[k] as RouteNode)
		picked.sort_custom(func(a: RouteNode, b: RouteNode) -> bool: return a.row < b.row)
		src.next_ids.clear()
		for dst in picked:
			src.next_ids.append(dst.id)
			incoming[dst.id] = int(incoming.get(dst.id, 0)) + 1
	# Ensure every destination node has at least one incoming path.
	for dst_any in to_col:
		var dst: RouteNode = dst_any
		if int(incoming.get(dst.id, 0)) > 0:
			continue
		var fallback: RouteNode = from_col[from_col.size() - 1]
		if fallback.next_ids.size() >= ROUTE_CHOICES:
			fallback.next_ids[fallback.next_ids.size() - 1] = dst.id
		else:
			fallback.next_ids.append(dst.id)


static func _archetype_for(kind: StringName) -> Dictionary:
	for arch in ROUTE_ARCHETYPES:
		if (arch.get("kind", &"") as StringName) == kind:
			return arch
	return ROUTE_ARCHETYPES[ROUTE_ARCHETYPES.size() - 1]


## Picks a LevelDef id for a map column from LevelLibrary. If multiple levels
## share the same depth (`order`), the seeded RNG chooses between them; with
## one level today every node resolves to level 1.
static func _pick_level_id(column: int, rng: SeededRng, start_level: StringName = &"") -> StringName:
	var base := LevelLibrary.for_sector(column, start_level)
	if base == null:
		return &""
	var same_depth: Array[LevelDef] = []
	for lvl in LevelLibrary.all():
		if lvl.order == base.order:
			same_depth.append(lvl)
	if same_depth.size() <= 1:
		return base.id
	var chosen: LevelDef = rng.pick(same_depth)
	return chosen.id if chosen != null else base.id
