extends GutTest
## HOOK-2A contract: the mine and sniper enemies are hooked into the shipped
## stage timelines, late, inside the stage duration and clear of carriers.

const STAGE_1 := preload("res://data/stages/stage_1.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")

const MINE_ID := &"mine"
const SNIPER_ID := &"sniper"
const CARRIER_ID := &"carrier"
const BOSS_ID := &"core_warden"

## stage_1's new enemies live in the back half of the timeline.
const STAGE_1_LATE := 28.0
## stage_2 keeps new waves this far from any carrier spawn.
const CARRIER_CLEARANCE := 2.0
## A few authored seeds/ranks prove the director keeps the schedule valid.
const SCHEDULE_SEEDS := [0, 1, 3, 7]
const SCHEDULE_RANKS := [0.0, 1.0]


func _waves_with(stage: StageDef, enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in stage.waves:
		if wave != null and wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func test_stage_1_uses_mine_and_sniper_late() -> void:
	var mines := _waves_with(STAGE_1, MINE_ID)
	var snipers := _waves_with(STAGE_1, SNIPER_ID)
	assert_true(mines.size() >= 2, "stage_1 adds at least two mine waves")
	assert_true(mines.size() <= 3, "stage_1 adds at most three mine waves")
	assert_eq(snipers.size(), 1, "stage_1 adds exactly one sniper wave")
	assert_eq(snipers[0].count, 2, "the sniper wave is a pair")

	for wave in mines:
		assert_gt(wave.time, STAGE_1_LATE, "mine wave at %.1fs is late" % wave.time)
		assert_lt(wave.time, STAGE_1.duration, "mine wave starts before the boss")
		assert_true(wave.count >= 2, "mine wave is a drifting group, not a lone mine")
	for wave in snipers:
		assert_gt(wave.time, STAGE_1_LATE, "sniper wave at %.1fs is late" % wave.time)
		assert_lt(wave.time, STAGE_1.duration, "sniper wave starts before the boss")


func test_stage_2_uses_sniper_and_mine() -> void:
	var mines := _waves_with(STAGE_2, MINE_ID)
	var snipers := _waves_with(STAGE_2, SNIPER_ID)
	var carriers := _waves_with(STAGE_2, CARRIER_ID)
	assert_true(mines.size() >= 1, "stage_2 adds mine waves")
	assert_true(snipers.size() >= 1, "stage_2 adds sniper waves")
	assert_eq(mines.size() + snipers.size(), 4, "stage_2 adds four mixed waves")
	assert_eq(carriers.size(), 2, "both authored carrier waves remain")
	assert_not_null(STAGE_2.boss, "stage_2 still ends with a boss")
	assert_eq(STAGE_2.boss.id, BOSS_ID, "stage_2 still ends with the Core Warden")

	for wave in mines:
		_assert_clear_of_carriers(wave, carriers)
	for wave in snipers:
		_assert_clear_of_carriers(wave, carriers)


func _assert_clear_of_carriers(wave: WaveDef, carriers: Array[WaveDef]) -> void:
	for carrier in carriers:
		var gap := absf(wave.time - carrier.time)
		assert_gte(gap, CARRIER_CLEARANCE,
			"wave at %.1fs stays clear of the carrier at %.1fs" % [wave.time, carrier.time])


func test_new_waves_are_inside_stage_duration() -> void:
	var stages: Array[StageDef] = [STAGE_1, STAGE_2]
	for stage in stages:
		assert_gt(_waves_with(stage, MINE_ID).size(), 0, "stage has mine waves")
		assert_gt(_waves_with(stage, SNIPER_ID).size(), 0, "stage has sniper waves")
		for seed in SCHEDULE_SEEDS:
			for rank: float in SCHEDULE_RANKS:
				_assert_schedule_valid(stage, int(seed), rank)


func _assert_schedule_valid(stage: StageDef, seed: int, rank: float) -> void:
	var schedule := StageDirector.build_schedule(stage, SeededRng.new(seed), rank)
	assert_false(schedule.is_empty(), "schedule for %s is non-empty" % stage.id)
	var previous := -1.0
	for entry: Dictionary in schedule:
		var at: float = entry.get("time", -1.0)
		var enemy: EnemyDef = entry.get("enemy")
		assert_gte(at, 0.0, "spawn time is never negative in %s" % stage.id)
		assert_gte(at, previous, "schedule for %s stays sorted" % stage.id)
		previous = at
		assert_not_null(enemy, "scheduled spawn names an enemy in %s" % stage.id)
		if enemy.id == MINE_ID or enemy.id == SNIPER_ID:
			assert_lt(at, stage.duration,
				"%s wave spawns at %.2fs before the %.1fs boss" % [enemy.id, at, stage.duration])
