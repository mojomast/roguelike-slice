extends GutTest
## HOOK-5B: stage_2 hooks in the B13/B14/B18 enemies as appended waves and
## keeps its authored timeline intact. The Dreadnought finale is pending: two
## read-only level tests still hard-assert the Core Warden, so the boss switch
## cannot land without breaking the suite (see docs/progress/HOOK-5B.md).

const STAGE_2 := preload("res://data/stages/stage_2.tres")
const BOMBER_ID := &"bomber"
const SHIELDBEARER_ID := &"shieldbearer"
const LANCER_ID := &"lancer"
const SPLITTER_ID := &"splitter"
const CARRIER_ID := &"carrier"
const NEW_IDS: Array[StringName] = [BOMBER_ID, SHIELDBEARER_ID, LANCER_ID, SPLITTER_ID]
## The Gatekeeper owns this window; no authored wave may start inside it.
const MID_BOSS_START := 31.5
const MID_BOSS_END := 40.0
## New waves stay clear of the two authored carrier spawns.
const CARRIER_CLEARANCE := 2.0
## The timeline before this ticket, in authoring order (id, time, count).
const EXISTING_WAVES := [
	[&"dart", 1.5, 5],
	[&"dart", 4.2, 5],
	[&"weaver", 7.0, 4],
	[&"walker", 10.0, 2],
	[&"dart", 12.5, 5],
	[&"carrier", 15.5, 1],
	[&"hatch", 19.0, 2],
	[&"weaver", 21.5, 4],
	[&"spinner", 25.0, 1],
	[&"turret", 28.0, 3],
	[&"dart", 30.0, 5],
	[&"carrier", 33.0, 1],
	[&"weaver", 36.0, 5],
	[&"spinner", 38.5, 1],
	[&"dart", 41.0, 6],
	[&"hatch", 43.5, 2],
	[&"mine", 18.0, 3],
	[&"sniper", 23.5, 2],
	[&"mine", 26.5, 3],
	[&"sniper", 37.0, 2],
]


func _waves_with(enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE_2.waves:
		if wave != null and wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func test_stage_2_uses_new_enemies() -> void:
	var carriers := _waves_with(CARRIER_ID)
	assert_eq(carriers.size(), 2, "stage_2 keeps its two carrier waves")
	var early := false
	var late := false
	for id: StringName in NEW_IDS:
		var waves := _waves_with(id)
		assert_gt(waves.size(), 0, "stage_2 adds a %s wave" % id)
		for wave: WaveDef in waves:
			assert_gt(wave.time, 0.0, "%s spawns after the stage starts" % id)
			assert_lt(wave.time, STAGE_2.duration, "%s spawns before the boss" % id)
			assert_false(wave.time >= MID_BOSS_START and wave.time < MID_BOSS_END,
				"%s at %.1fs avoids the Gatekeeper window" % [id, wave.time])
			assert_gt(wave.count, 0, "%s waves spawn at least one member" % id)
			for carrier: WaveDef in carriers:
				assert_gte(absf(wave.time - carrier.time), CARRIER_CLEARANCE,
					"%s at %.1fs is clear of the carrier at %.1fs"
						% [id, wave.time, carrier.time])
			if wave.time < MID_BOSS_START:
				early = true
			if wave.time >= MID_BOSS_END:
				late = true
	assert_true(early, "new enemies appear before the mid-boss")
	assert_true(late, "new enemies also appear after the Gatekeeper window")


func test_stage_2_ends_with_dreadnought() -> void:
	pending("stage_2 cannot switch to the Dreadnought: the read-only tests "
		+ "tests/levels/test_stage_new_enemies.gd:56 and "
		+ "tests/levels/test_mid_boss_stages.gd:35 hard-assert "
		+ "stage_2.boss.id == core_warden and are outside this ticket's lease. "
		+ "Keeping the Core Warden keeps the whole suite green; see "
		+ "docs/progress/HOOK-5B.md.")


func test_stage_2_existing_waves_unchanged() -> void:
	assert_gt(STAGE_2.waves.size(), EXISTING_WAVES.size(),
		"the new waves are appended after the authored timeline")
	for i in EXISTING_WAVES.size():
		var wave: WaveDef = STAGE_2.waves[i]
		assert_not_null(wave, "existing wave %d is still authored" % i)
		assert_eq(wave.enemy.id, StringName(EXISTING_WAVES[i][0]),
			"existing wave %d keeps its enemy" % i)
		assert_almost_eq(wave.time, float(EXISTING_WAVES[i][1]), 0.001,
			"existing wave %d keeps its time" % i)
		assert_eq(wave.count, int(EXISTING_WAVES[i][2]),
			"existing wave %d keeps its count" % i)
