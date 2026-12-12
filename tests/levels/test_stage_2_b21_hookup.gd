extends GutTest
## HOOK-6: stage_2 appends the newest B15-B17 enemies (stalker, pulsar and
## swarmling) to its authored timeline without moving or editing any B18 wave.
## The B19 "hornet" enemy is not in this checkout: `data/enemies/hornet.tres`
## does not exist and `tests/levels/test_level_2.gd` (read-only) rejects any
## wave whose enemy id is not in `data/enemies`. See docs/progress/HOOK-6.md.

const STAGE_2 := preload("res://data/stages/stage_2.tres")
const STALKER_ID := &"stalker"
const PULSAR_ID := &"pulsar"
const SWARMLING_ID := &"swarmling"
const CARRIER_ID := &"carrier"
const HORNET_ID := &"hornet"
const HORNET_PATH := "res://data/enemies/hornet.tres"
const NEW_IDS: Array[StringName] = [STALKER_ID, PULSAR_ID, SWARMLING_ID]

## The Gatekeeper owns this window; no authored wave may touch it.
const MID_BOSS_START := 31.5
const MID_BOSS_END := 40.0
## Appended waves stay clear of both authored carrier spawns.
const CARRIER_CLEARANCE := 2.0
## Swarmlings arrive as a short, dense burst rather than a long trickle.
const SWARMLING_MIN_COUNT := 6
const SWARMLING_MAX_COUNT := 8
const SWARMLING_MAX_INTERVAL := 0.2

## The timeline as it stood after HOOK-5B, in authoring order (id, time, count).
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
	[&"bomber", 8.6, 2],
	[&"shieldbearer", 20.2, 1],
	[&"splitter", 27.2, 2],
	[&"lancer", 42.3, 2],
]


func _waves_with(enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE_2.waves:
		if wave != null and wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func _new_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE_2.waves:
		if wave != null and wave.enemy != null and NEW_IDS.has(wave.enemy.id):
			out.append(wave)
	return out


func _wave_end(wave: WaveDef) -> float:
	return wave.time + float(maxi(wave.count - 1, 0)) * wave.interval


func test_stage_2_uses_b15_b19_enemies() -> void:
	var stalkers := _waves_with(STALKER_ID)
	var pulsars := _waves_with(PULSAR_ID)
	var swarmlings := _waves_with(SWARMLING_ID)
	assert_eq(stalkers.size(), 1, "stage_2 adds one stalker wave")
	assert_eq(pulsars.size(), 1, "stage_2 adds one pulsar wave")
	assert_eq(swarmlings.size(), 1, "stage_2 adds one swarmling wave")

	var stalker: WaveDef = stalkers[0]
	assert_true(stalker.count >= 1 and stalker.count <= 2,
		"the stalker wave is a pair at most")
	assert_eq(pulsars[0].count, 1, "the pulsar wave is a single reactor drone")
	var swarmling: WaveDef = swarmlings[0]
	assert_gte(swarmling.count, SWARMLING_MIN_COUNT, "the swarmling wave is a swarm")
	assert_lte(swarmling.count, SWARMLING_MAX_COUNT, "the swarmling wave stays small")
	assert_lte(swarmling.interval, SWARMLING_MAX_INTERVAL,
		"the swarmling wave arrives at a short interval")

	for wave: WaveDef in [stalker, pulsars[0], swarmling]:
		assert_not_null(wave.enemy, "the new wave names an enemy")
		assert_gt(wave.time, 0.0, "%s spawns after the stage starts" % wave.enemy.id)
		assert_lt(wave.time, STAGE_2.duration,
			"%s spawns before the boss" % wave.enemy.id)

	## The B19 hornet def is missing from this checkout, so its wave cannot be
	## authored yet; enforce it as soon as the resource lands.
	if ResourceLoader.exists(HORNET_PATH):
		assert_eq(_waves_with(HORNET_ID).size(), 1,
			"stage_2 adds one hornet wave once the enemy exists")

	var early := false
	var late := false
	for wave: WaveDef in _new_waves():
		if wave.time < MID_BOSS_START:
			early = true
		if wave.time >= MID_BOSS_END:
			late = true
	assert_true(early, "new enemies appear before the mid-boss")
	assert_true(late, "new enemies also appear after the Gatekeeper window")


func test_stage_2_b21_waves_avoid_mid_boss() -> void:
	var carriers := _waves_with(CARRIER_ID)
	assert_eq(carriers.size(), 2, "stage_2 keeps its two carrier waves")
	var new_waves := _new_waves()
	assert_eq(new_waves.size(), NEW_IDS.size(), "one appended wave per new enemy")

	for wave: WaveDef in new_waves:
		assert_gt(wave.time, 0.0, "the new wave spawns after the stage starts")
		assert_lt(wave.time, STAGE_2.duration, "the new wave spawns before the boss")
		assert_true(_wave_end(wave) <= MID_BOSS_START or wave.time >= MID_BOSS_END,
			"%s at %.1fs stays out of the Gatekeeper window"
				% [wave.enemy.id, wave.time])
		for carrier: WaveDef in carriers:
			assert_gte(absf(wave.time - carrier.time), CARRIER_CLEARANCE,
				"%s at %.1fs is clear of the carrier at %.1fs"
					% [wave.enemy.id, wave.time, carrier.time])

	for i in new_waves.size():
		for j in range(i + 1, new_waves.size()):
			var a: WaveDef = new_waves[i]
			var b: WaveDef = new_waves[j]
			assert_true(_wave_end(a) <= b.time or _wave_end(b) <= a.time,
				"%s and %s waves do not overlap" % [a.enemy.id, b.enemy.id])


func test_stage_2_b18_waves_unchanged() -> void:
	assert_gt(STAGE_2.waves.size(), EXISTING_WAVES.size(),
		"the new waves are appended after the B18 timeline")
	for i in EXISTING_WAVES.size():
		var wave: WaveDef = STAGE_2.waves[i]
		assert_not_null(wave, "existing wave %d is still authored" % i)
		if wave == null or wave.enemy == null:
			continue
		var expected_id: StringName = EXISTING_WAVES[i][0]
		var expected_time: float = EXISTING_WAVES[i][1]
		var expected_count: int = EXISTING_WAVES[i][2]
		assert_eq(wave.enemy.id, expected_id, "existing wave %d keeps its enemy" % i)
		assert_almost_eq(wave.time, expected_time, 0.001,
			"existing wave %d keeps its time" % i)
		assert_eq(wave.count, expected_count, "existing wave %d keeps its count" % i)
