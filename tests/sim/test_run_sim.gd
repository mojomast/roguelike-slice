extends GutTest
## Whole-run contract tests: deterministic simulation and an autopilot that
## can actually play the slice (what --autoplay films).

const RunSim := preload("res://tests/helpers/run_sim.gd")


func _play(run_seed: int, sectors: int) -> Dictionary:
	var sim := RunSim.new(self)
	var out := sim.play(run_seed, sectors)
	sim.dispose()
	return out


func test_same_seed_same_sector() -> void:
	var a := _play(11, 1)
	var b := _play(11, 1)
	assert_eq(a.score, b.score)
	assert_eq(a.kills, b.kills)
	assert_eq(a.ticks, b.ticks)


func test_autopilot_clears_the_first_sector() -> void:
	var out := _play(5, 1)
	assert_eq(out.cleared, 1, str(out))
	assert_gt(int(out.kills), 40)


func test_autopilot_wins_a_full_run_with_a_weapon_draft() -> void:
	var out := _play(7, RunState.TOTAL_SECTORS)
	assert_eq(out.outcome, true, str(out))
	var picks: Array = out.picks
	assert_true(picks.has("arc_coil") or picks.has("rail_driver"), "first draft took a weapon card")
