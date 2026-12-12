extends GutTest
## HOOK-7: stage_2 appends the B26 orbiter and sentinel as single-member waves
## without moving or editing any earlier wave. Both arrive in the narrow free
## slot at the very end of the authored timeline, clear of the Gatekeeper
## mid-boss window.

const STAGE_2 := preload("res://data/stages/stage_2.tres")
const ORBITER_ID := &"orbiter"
const SENTINEL_ID := &"sentinel"
const NEW_IDS: Array[StringName] = [ORBITER_ID, SENTINEL_ID]

## The Gatekeeper owns this window; no appended wave may touch it.
const MID_BOSS_START := 31.5
const MID_BOSS_END := 40.0
## Appended waves stay at least this far from every earlier wave's start.
const WAVE_CLEARANCE := 2.0


func _waves_with(enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE_2.waves:
		if wave != null and wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func _earlier_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE_2.waves:
		if wave != null and wave.enemy != null and not NEW_IDS.has(wave.enemy.id):
			out.append(wave)
	return out


func _wave_end(wave: WaveDef) -> float:
	return wave.time + float(maxi(wave.count - 1, 0)) * wave.interval


func _assert_clear_of_earlier_waves(wave: WaveDef) -> void:
	for earlier: WaveDef in _earlier_waves():
		assert_gte(absf(wave.time - earlier.time), WAVE_CLEARANCE,
			"%s at %.1fs is clear of the earlier wave at %.1fs"
				% [wave.enemy.id, wave.time, earlier.time])


func test_stage_2_adds_one_orbiter_wave() -> void:
	var orbiters := _waves_with(ORBITER_ID)
	assert_eq(orbiters.size(), 1, "stage_2 adds one orbiter wave")
	var orbiter: WaveDef = orbiters[0]
	assert_eq(orbiter.count, 1, "the orbiter wave is a single emitter drone")
	assert_gt(orbiter.time, 0.0, "the orbiter spawns after the stage starts")
	assert_lt(orbiter.time, STAGE_2.duration, "the orbiter spawns before the boss")
	assert_true(_wave_end(orbiter) <= MID_BOSS_START or orbiter.time >= MID_BOSS_END,
		"the orbiter stays out of the Gatekeeper window")
	_assert_clear_of_earlier_waves(orbiter)


func test_stage_2_adds_one_sentinel_wave() -> void:
	var sentinels := _waves_with(SENTINEL_ID)
	assert_eq(sentinels.size(), 1, "stage_2 adds one sentinel wave")
	var sentinel: WaveDef = sentinels[0]
	assert_eq(sentinel.count, 1, "the sentinel wave is a single mini-gunship")
	assert_gt(sentinel.time, 0.0, "the sentinel spawns after the stage starts")
	assert_lt(sentinel.time, STAGE_2.duration, "the sentinel spawns before the boss")
	assert_true(_wave_end(sentinel) <= MID_BOSS_START or sentinel.time >= MID_BOSS_END,
		"the sentinel stays out of the Gatekeeper window")
	_assert_clear_of_earlier_waves(sentinel)


func test_stage_2_b26_waves_avoid_mid_boss() -> void:
	var new_waves: Array[WaveDef] = []
	new_waves.append_array(_waves_with(ORBITER_ID))
	new_waves.append_array(_waves_with(SENTINEL_ID))
	assert_eq(new_waves.size(), NEW_IDS.size(), "one appended wave per B26 enemy")

	var earlier := _earlier_waves()
	assert_gt(STAGE_2.waves.size(), earlier.size(),
		"the B26 waves are appended after the earlier timeline")
	for wave: WaveDef in new_waves:
		assert_gt(wave.time, 0.0, "the B26 wave spawns after the stage starts")
		assert_lt(wave.time, STAGE_2.duration, "the B26 wave spawns before the boss")
		assert_true(_wave_end(wave) <= MID_BOSS_START or wave.time >= MID_BOSS_END,
			"%s at %.1fs stays out of the Gatekeeper window"
				% [wave.enemy.id, wave.time])
		## The authored timeline leaves no second >= 4 s gap, so the only
		## free start slot is 47.5..47.99 s: both B26 waves share it but stay
		## clear of every earlier wave.
		assert_gte(wave.time, 47.5,
			"%s uses the free slot at the end of the timeline" % wave.enemy.id)
		_assert_clear_of_earlier_waves(wave)
