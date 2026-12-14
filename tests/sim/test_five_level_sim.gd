extends GutTest
## SIM-R12 contract: the headless RunSim can follow the real five-level path
## through LevelLibrary.for_sector, while its default mode keeps replaying
## stage_1 so existing sim results do not move.

const RunSim := preload("res://tests/helpers/run_sim.gd")
const STAGE_IDS: Array[StringName] = [
	&"stage_1", &"stage_2", &"stage_3", &"stage_4", &"stage_5",
]
const SEED := 0

## One full five-level run feeds both the level-order and the reached-sector
## assertions so the file stays under its 120 s budget: a run that clears five
## sectors necessarily entered the fourth.
var _levels_runs: Dictionary = {}


func _play(run_seed: int, sectors: int, levels_mode: bool) -> Dictionary:
	var sim := RunSim.new(self)
	sim.levels_mode = levels_mode
	var out := sim.play(run_seed, sectors)
	var ids := sim.stage_ids.duplicate()
	sim.dispose()
	out["stage_ids"] = ids
	return out


func _levels_run(run_seed: int) -> Dictionary:
	if not _levels_runs.has(run_seed):
		_levels_runs[run_seed] = _play(run_seed, RunState.TOTAL_SECTORS, true)
	return _levels_runs[run_seed]


func test_levels_mode_plays_each_level_once() -> void:
	var out := _levels_run(SEED)
	assert_eq(out.stage_ids, STAGE_IDS, str(out))


func test_default_mode_still_plays_stage_1() -> void:
	## Two sectors are enough to prove the default repeats stage_1; existing
	## whole-run sims keep the five-sector default covered without a second
	## long run in this file.
	var out := _play(SEED, 2, false)
	assert_eq(out.stage_ids, [&"stage_1", &"stage_1"], str(out))


func test_levels_mode_seed_0_reaches_sector_3() -> void:
	var out := _levels_run(SEED)
	assert_gte(int(out.stage_ids.size()), 4,
		"furthest sector reached: %d; run: %s" % [int(out.stage_ids.size()) - 1, str(out)])
