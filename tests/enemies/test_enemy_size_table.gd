extends GutTest
## LIVE-ENEMIES: the size tier data and the table's eligibility rules.

const HORNET := preload("res://data/enemies/hornet.tres")
const SWARMLING := preload("res://data/enemies/swarmling.tres")
const MINE := preload("res://data/enemies/mine.tres")
const SPINNER := preload("res://data/enemies/spinner.tres")
const HATCH := preload("res://data/enemies/hatch.tres")

var table: EnemySizeTable


func before_each() -> void:
	table = EnemySizeTable.default()


func test_table_ships_brute_elite_and_giant() -> void:
	assert_not_null(table)
	for id in [&"brute", &"elite", &"giant"]:
		assert_not_null(table.tier(id), "%s tier exists" % id)


func test_scale_bands_match_the_design() -> void:
	var brute := table.tier(&"brute")
	var elite := table.tier(&"elite")
	var giant := table.tier(&"giant")
	assert_gte(brute.scale_min, 1.3)
	assert_lte(brute.scale_max, 1.8)
	assert_gte(elite.scale_min, 1.3)
	assert_lte(elite.scale_max, 1.8)
	assert_gte(giant.scale_min, 2.0)
	assert_lte(giant.scale_max, 2.5)
	assert_almost_eq(brute.scale_for(0.0), brute.scale_min, 0.0001)
	assert_almost_eq(giant.scale_for(1.0), giant.scale_max, 0.0001)


func test_elite_tier_matches_the_factory_constants() -> void:
	var elite := table.tier(&"elite")
	assert_almost_eq(elite.hp_mult, EnemyFactory.ELITE_HP_MULT, 0.0001)
	assert_almost_eq(elite.points_mult, EnemyFactory.ELITE_POINTS_MULT, 0.0001)


func test_tiers_order_by_rank_and_pay_more() -> void:
	var brute := table.tier(&"brute")
	var elite := table.tier(&"elite")
	var giant := table.tier(&"giant")
	assert_lt(brute.tier_rank, elite.tier_rank)
	assert_lt(elite.tier_rank, giant.tier_rank)
	assert_gt(giant.scrap, brute.scrap)
	assert_gt(giant.points_mult, brute.points_mult)
	assert_lt(giant.tempo_mult, brute.tempo_mult, "bigger is slower")


func test_rank_zero_rolls_open_after_the_warmup() -> void:
	var brute := table.tier(&"brute")
	var giant := table.tier(&"giant")
	assert_eq(brute.chance_for(0.0, 5.0), 0.0, "plain opening")
	assert_gt(brute.chance_for(0.0, brute.min_time), 0.0, "rank zero rolls brutes after warmup")
	assert_gt(giant.chance_for(0.0, giant.min_time), 0.0, "and the occasional giant")
	assert_lt(giant.chance_for(0.0, 60.0), brute.chance_for(0.0, 60.0), "giants stay rarer")
	assert_lte(brute.min_time, 12.0)
	assert_lte(giant.min_time, 12.0)
	assert_lte(brute.chance_for(99.0, 60.0), brute.chance_cap)


func test_chance_grows_with_rank() -> void:
	var brute := table.tier(&"brute")
	assert_gt(brute.chance_for(4.0, 60.0), brute.chance_for(0.0, 60.0))


func test_auto_cap_rules() -> void:
	assert_eq(table.cap_for(HORNET), 2, "a mid-weight flyer can be a giant")
	assert_eq(table.cap_for(SWARMLING), 0, "swarm units never grow")
	assert_eq(table.cap_for(SPINNER), 0, "already heavy")
	assert_eq(table.cap_for(HATCH), 0, "scene-built ground units stay put")
	assert_eq(table.cap_for(MINE), 0, "explicit size_cap wins")
	assert_eq(table.cap_for(null), 0)


func test_explicit_size_cap_overrides_auto() -> void:
	var def := EnemyDef.new()
	def.hp = 3.0
	def.hitbox_radius = 14.0
	def.size_cap = 1
	assert_eq(table.cap_for(def), 1)
	def.size_cap = -1
	assert_eq(table.cap_for(def), 2)


func test_hitbox_radius_is_capped() -> void:
	var giant := table.tier(&"giant")
	var r := table.radius_for(HORNET, giant, giant.scale_max)
	assert_lte(r, giant.max_hitbox_radius)
	assert_gt(r, HORNET.hitbox_radius)
	var wide := HORNET.duplicate() as EnemyDef
	wide.hitbox_radius = 60.0
	assert_eq(table.radius_for(wide, giant, giant.scale_max), giant.max_hitbox_radius)
