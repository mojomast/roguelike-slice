class_name RunState
extends RefCounted
## Everything that persists across sectors in one run. Pure data; the
## RunController node drives it. Three sectors replay the stage remixed with
## rising rank; a draft of rule-bending upgrades follows each sector.

const TOTAL_SECTORS := 3
const START_LIVES := 3
const DRAFT_SIZE := 3

var run_seed: int
var sector := 0
var upgrade_ids: Array[StringName] = []
var upgrades: Array[UpgradeDef] = []
var score := 0
var stats := {"kills": 0, "grazes": 0, "deaths": 0, "capsules": 0, "max_chain": 0, "sectors_cleared": 0}

var _draft_rng: SeededRng


func _init(p_seed: int) -> void:
	run_seed = p_seed
	_draft_rng = SeededRng.new(SeededRng.derive(p_seed, "draft"))


func is_final_sector() -> bool:
	return sector >= TOTAL_SECTORS - 1


func rules() -> RuleSet:
	return RuleSet.from_upgrades(upgrades)


func start_lives() -> int:
	return START_LIVES + rules().i("extra_lives")


func sector_rng() -> SeededRng:
	return SeededRng.new(SeededRng.derive(run_seed, "sector:%d" % sector))


## The first draft always offers one weapon-transforming card so every run
## gets to see the slot rewiring (Balatro shops always show a Joker).
func roll_draft(registry: UpgradeRegistry) -> Array[UpgradeDef]:
	var tag := "weapon" if sector == 0 else ""
	return registry.roll_offer(_draft_rng, upgrade_ids, DRAFT_SIZE, tag)


func add_upgrade(def: UpgradeDef) -> void:
	upgrade_ids.append(def.id)
	upgrades.append(def)


func record_sector(world_stats: Dictionary, world_score: int, max_chain: int, cleared: bool) -> void:
	score = world_score
	for k in ["kills", "grazes", "deaths", "capsules"]:
		stats[k] = int(world_stats.get(k, 0))
	stats.max_chain = maxi(stats.max_chain, max_chain)
	if cleared:
		stats.sectors_cleared += 1


func advance() -> void:
	sector += 1
