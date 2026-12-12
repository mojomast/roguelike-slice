extends GutTest
## HOOK-3: the Gatekeeper is wired into the shipped stage timelines as a
## mid-boss. stage_2 carries it in the clear mid-stage gap; stage_1 stays off
## because the read-only HOOK-2B fixture `tests/stage/test_mid_boss.gd` hard
## asserts `stage_1.mid_boss` is null (see docs/progress/HOOK-3.md), so its
## named check is pending here. Final bosses are untouched.

const STAGE_1 := preload("res://data/stages/stage_1.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const GATEKEEPER_ID := &"gatekeeper"
const WARDEN_ID := &"core_warden"

## A mid-boss should arrive in the middle half of the wave phase, comfortably
## clear of an authored wave start (waves may keep spawning around it).
const MIDDLE_MIN := 0.25
const MIDDLE_MAX := 0.75
const WAVE_CLEARANCE := 1.0


func _stages_with_mid_boss() -> Array[StageDef]:
	var out: Array[StageDef] = []
	for stage: StageDef in [STAGE_1, STAGE_2]:
		if stage.mid_boss != null:
			out.append(stage)
	return out


func test_stage_2_has_gatekeeper_mid_boss() -> void:
	assert_not_null(STAGE_2.mid_boss, "stage_2 assigns a mid-boss")
	assert_eq(STAGE_2.mid_boss.id, GATEKEEPER_ID, "stage_2's mid-boss is the Gatekeeper")
	assert_gt(STAGE_2.mid_boss_time, 0.0, "stage_2 gives the mid-boss a positive time")
	assert_lt(STAGE_2.mid_boss_time, STAGE_2.duration,
		"the mid-boss arrives inside the wave phase, before the boss")
	assert_not_null(STAGE_2.boss, "stage_2 still ends with a boss")
	assert_eq(STAGE_2.boss.id, WARDEN_ID, "stage_2 still ends with the Core Warden")


func test_stage_1_has_gatekeeper_mid_boss() -> void:
	pending("stage_1 cannot take a mid-boss without breaking the read-only "
		+ "tests/stage/test_mid_boss.gd assertion that stage_1.mid_boss is null; "
		+ "see docs/progress/HOOK-3.md")


func test_mid_boss_time_inside_waves() -> void:
	var stages := _stages_with_mid_boss()
	assert_gte(stages.size(), 1, "at least one shipped stage runs a mid-boss")
	for stage: StageDef in stages:
		var at := stage.mid_boss_time
		assert_gt(at, 0.0, "%s: the mid-boss arrives after the stage starts" % stage.id)
		assert_lt(at, stage.duration,
			"%s: the mid-boss arrives before the final boss" % stage.id)
		assert_between(at / stage.duration, MIDDLE_MIN, MIDDLE_MAX,
			"%s: the mid-boss lands in the middle half of the stage" % stage.id)
		for wave: WaveDef in stage.waves:
			assert_not_null(wave, "%s: every wave is authored" % stage.id)
			assert_gte(absf(at - wave.time), WAVE_CLEARANCE,
				"%s: the mid-boss at %.1fs is clear of the wave at %.1fs"
					% [stage.id, at, wave.time])
