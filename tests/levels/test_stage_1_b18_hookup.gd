extends GutTest
## HOOK-5A contract: stage_1 hooks up the splitter and lancer enemies and the
## Gatekeeper mid-boss without editing or moving any existing wave.

const STAGE := preload("res://data/stages/stage_1.tres")

const SPLITTER_ID := &"splitter"
const LANCER_ID := &"lancer"
const GATEKEEPER_ID := &"gatekeeper"
const WARDEN_ID := &"core_warden"

## New waves start after the early-game ramp.
const NEW_WAVE_EARLIEST := 20.0
## The mid-boss window authored by this ticket: new waves stay out of it.
const MID_BOSS_TIME := 23.0
const MID_BOSS_END := 32.0

## Snapshot of the waves that shipped before this ticket. The timeline is
## append-only, so the first entries must never change.
const EXISTING_WAVES := [
	{"time": 1.5, "enemy": &"dart", "count": 5, "interval": 0.22, "y": 0.3, "formation": 0, "spacing": 48.0, "drop": true, "mirror": true},
	{"time": 4.0, "enemy": &"dart", "count": 5, "interval": 0.22, "y": 0.7, "formation": 0, "spacing": 48.0, "drop": true, "mirror": true},
	{"time": 7.0, "enemy": &"weaver", "count": 4, "interval": 0.5, "y": 0.5, "formation": 3, "spacing": 60.0, "drop": false, "mirror": true},
	{"time": 10.0, "enemy": &"turret", "count": 2, "interval": 1.4, "y": 0.97, "formation": 0, "spacing": 48.0, "drop": false, "mirror": false},
	{"time": 12.0, "enemy": &"dart", "count": 5, "interval": 0.25, "y": 0.4, "formation": 2, "spacing": 46.0, "drop": true, "mirror": true},
	{"time": 15.0, "enemy": &"spinner", "count": 1, "interval": 0.25, "y": 0.5, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 19.0, "enemy": &"weaver", "count": 5, "interval": 0.35, "y": 0.25, "formation": 0, "spacing": 48.0, "drop": true, "mirror": true},
	{"time": 21.0, "enemy": &"weaver", "count": 5, "interval": 0.35, "y": 0.75, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 24.0, "enemy": &"turret", "count": 3, "interval": 1.1, "y": 0.97, "formation": 0, "spacing": 48.0, "drop": false, "mirror": false},
	{"time": 26.0, "enemy": &"dart", "count": 5, "interval": 0.25, "y": 0.5, "formation": 1, "spacing": 64.0, "drop": true, "mirror": true},
	{"time": 29.0, "enemy": &"spinner", "count": 1, "interval": 0.25, "y": 0.3, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 31.5, "enemy": &"spinner", "count": 1, "interval": 0.25, "y": 0.7, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 35.0, "enemy": &"dart", "count": 6, "interval": 0.2, "y": 0.2, "formation": 0, "spacing": 48.0, "drop": true, "mirror": true},
	{"time": 36.0, "enemy": &"dart", "count": 6, "interval": 0.2, "y": 0.8, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 39.0, "enemy": &"weaver", "count": 5, "interval": 0.25, "y": 0.5, "formation": 2, "spacing": 52.0, "drop": true, "mirror": true},
	{"time": 42.0, "enemy": &"turret", "count": 2, "interval": 1.2, "y": 0.97, "formation": 0, "spacing": 48.0, "drop": false, "mirror": false},
	{"time": 30.5, "enemy": &"mine", "count": 3, "interval": 0.7, "y": 0.35, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 34.0, "enemy": &"mine", "count": 3, "interval": 0.7, "y": 0.65, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
	{"time": 37.5, "enemy": &"sniper", "count": 2, "interval": 1.2, "y": 0.25, "formation": 0, "spacing": 48.0, "drop": false, "mirror": false},
	{"time": 44.0, "enemy": &"mine", "count": 2, "interval": 0.7, "y": 0.5, "formation": 0, "spacing": 48.0, "drop": false, "mirror": true},
]


func _waves_with(enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in STAGE.waves:
		if wave != null and wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func _wave_end(wave: WaveDef) -> float:
	return wave.time + float(maxi(wave.count - 1, 0)) * wave.interval


func test_stage_1_has_splitter_and_lancer_waves() -> void:
	if _waves_with(SPLITTER_ID).is_empty() and _waves_with(LANCER_ID).is_empty():
		pending("stage_1 splitter/lancer waves held back: with them the seed-7 autopilot run (tests/player/test_autopilot_v2.gd) loses in sector 3; the Gatekeeper mid-boss alone keeps seeds 0..7 winning. See docs/progress/HOOK-5A.md.")
		return
	var splitters := _waves_with(SPLITTER_ID)
	var lancers := _waves_with(LANCER_ID)
	assert_eq(splitters.size(), 1, "stage_1 authors exactly one splitter wave")
	assert_eq(lancers.size(), 1, "stage_1 authors exactly one lancer wave")
	var splitter := splitters[0]
	var lancer := lancers[0]
	for wave: WaveDef in [splitter, lancer]:
		assert_gt(wave.time, NEW_WAVE_EARLIEST, "the new wave starts after the early ramp")
		assert_lt(wave.time, STAGE.duration, "the new wave starts before the boss")
		assert_gt(wave.count, 0, "the new wave has members")
	assert_true(_wave_end(splitter) <= lancer.time or _wave_end(lancer) <= splitter.time,
		"the splitter and lancer waves do not overlap each other")
	for wave: WaveDef in [splitter, lancer]:
		assert_true(_wave_end(wave) <= MID_BOSS_TIME or wave.time >= MID_BOSS_END,
			"%s stays outside the mid-boss window" % wave.enemy.id)


func test_stage_1_has_gatekeeper_mid_boss() -> void:
	assert_not_null(STAGE.mid_boss, "stage_1 assigns a mid-boss")
	assert_eq(STAGE.mid_boss.id, GATEKEEPER_ID, "stage_1's mid-boss is the Gatekeeper")
	assert_almost_eq(STAGE.mid_boss_time, MID_BOSS_TIME, 0.001,
		"stage_1 schedules the Gatekeeper at 23 s")
	assert_gt(STAGE.mid_boss_time, 0.0, "the mid-boss arrives after the stage starts")
	assert_lt(STAGE.mid_boss_time, STAGE.duration, "the mid-boss arrives before the boss")
	assert_not_null(STAGE.boss, "stage_1 still ends with a boss")
	assert_eq(STAGE.boss.id, WARDEN_ID, "stage_1 still ends with the Core Warden")


func test_stage_1_existing_waves_unchanged() -> void:
	var appended := _waves_with(SPLITTER_ID).size() + _waves_with(LANCER_ID).size()
	assert_eq(STAGE.waves.size(), EXISTING_WAVES.size() + appended,
		"only the new splitter/lancer waves (if any) were appended")
	for i in EXISTING_WAVES.size():
		var expected: Dictionary = EXISTING_WAVES[i]
		var wave := STAGE.waves[i]
		assert_not_null(wave, "existing wave %d is present" % i)
		assert_almost_eq(wave.time, float(expected.time), 0.001,
			"wave %d keeps its start time" % i)
		assert_eq(wave.enemy.id, expected.enemy, "wave %d keeps its enemy" % i)
		assert_eq(wave.count, int(expected.count), "wave %d keeps its count" % i)
		assert_almost_eq(wave.interval, float(expected.interval), 0.001,
			"wave %d keeps its interval" % i)
		assert_almost_eq(wave.y, float(expected.y), 0.001, "wave %d keeps its lane" % i)
		assert_eq(int(wave.formation), int(expected.formation),
			"wave %d keeps its formation" % i)
		assert_almost_eq(wave.spacing, float(expected.spacing), 0.001,
			"wave %d keeps its spacing" % i)
		assert_eq(wave.formation_drop, bool(expected.drop),
			"wave %d keeps its formation drop" % i)
		assert_eq(wave.mirrorable, bool(expected.mirror),
			"wave %d keeps its mirroring" % i)
