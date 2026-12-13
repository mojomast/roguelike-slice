extends GutTest
## BAL-2D: pin the Dreadnought Broadside fire interval after the level-2
## balance probe (data/bosses/dreadnought.tres, subresource Phase_broadside).
## The probe tried 1.4 -> 1.8 over seeds 0-7. It kept 8/8 clears and the same
## total lives lost (3), but tests/sim/test_level2_boss_defeats.gd already
## requires the Dreadnought to die on every seed and seed 3 left it alive, so
## the value was reverted. This test pins the original 1.4. Full before and
## after tables live in docs/progress/BAL-2D.md.

const DREADNOUGHT: BossDef = preload("res://data/bosses/dreadnought.tres")
const BROADSIDE_INDEX := 0
const EXPECTED_FIRE_INTERVAL := 1.4


func test_dreadnought_fire_interval_is_pinned() -> void:
	assert_gt(DREADNOUGHT.phases.size(), BROADSIDE_INDEX,
		"the Dreadnought has a Broadside phase")
	if DREADNOUGHT.phases.size() <= BROADSIDE_INDEX:
		return
	var phase := DREADNOUGHT.phases[BROADSIDE_INDEX]
	assert_eq(phase.display_name, "Broadside", "phase 0 is the Broadside phase")
	assert_almost_eq(phase.fire_interval, EXPECTED_FIRE_INTERVAL, 0.0001,
		"Broadside fire interval is pinned to the original value by the BAL-2D probe")
