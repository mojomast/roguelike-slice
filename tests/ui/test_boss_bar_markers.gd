extends GutTest
## LIVE-BOSSES: the HUD boss bar draws each boss's own phase breaks instead of
## one hard-coded pair.


func test_markers_follow_each_boss_phase_thresholds() -> void:
	var def := load("res://data/bosses/core_warden.tres") as BossDef
	var marks := BossBarMarkers.for_boss(def.display_name)
	assert_eq(marks.size(), def.phases.size() - 1, "one tick per phase after the first")
	for i in marks.size():
		assert_almost_eq(marks[i], def.phases[i + 1].starts_below, 0.0001)


func test_two_phase_boss_gets_one_tick() -> void:
	var def := load("res://data/bosses/gatekeeper.tres") as BossDef
	assert_eq(BossBarMarkers.from_def(def).size(), def.phases.size() - 1)
	var two := load("res://data/bosses/hive_guardian.tres") as BossDef
	assert_eq(BossBarMarkers.for_boss(two.display_name).size(), 1)


func test_unknown_boss_keeps_the_default_breaks() -> void:
	assert_eq(BossBarMarkers.for_boss("No Such Boss"), BossBarMarkers.DEFAULT_BREAKS)
