extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")


func _world() -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, Autopilot.new())
	return world


func _stage() -> StageDef:
	var stage := StageDef.new()
	stage.id = &"sector_rank_test"
	stage.display_name = "Sector Rank Test"
	stage.duration = 60.0
	stage.scroll_speed = 0.0
	return stage


func test_begin_sector_keeps_rank_for_difficulty() -> void:
	var world := _world()
	var rules := RuleSet.new()
	world.begin_sector(_stage(), rules, SeededRng.new(7), 4, null, 1)
	assert_eq(world.sector_number, 4)
	assert_almost_eq(world.ctx.rank, 4.0, 0.0001)


func test_sector_index_is_the_run_sector_when_given() -> void:
	var world := _world()
	var rules := RuleSet.new()
	world.begin_sector(_stage(), rules, SeededRng.new(7), 4, null, 1)
	assert_eq(world.sector_index, 1)
	world.begin_sector(_stage(), rules, SeededRng.new(7), 3)
	assert_eq(world.sector_index, 3)
	assert_eq(world.sector_number, 3)


func test_same_rank_sectors_get_distinct_sector_index() -> void:
	var world := _world()
	var rules := RuleSet.new()
	world.begin_sector(_stage(), rules, SeededRng.new(7), 2, null, 1)
	var first_index := world.sector_index
	var first_rank := world.ctx.rank
	world.begin_sector(_stage(), rules, SeededRng.new(7), 2, null, 2)
	assert_eq(first_index, 1)
	assert_eq(world.sector_index, 2)
	assert_ne(world.sector_index, first_index)
	assert_eq(world.sector_number, 2)
	assert_almost_eq(world.ctx.rank, first_rank, 0.0001)
