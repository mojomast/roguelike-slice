extends GutTest
## DATA-HYG: no-gameplay-change cleanups for the shipped stage timelines.
##
## Stage 4 used to declare sixteen stage 2 enemy ext_resources that no wave or
## typing roster reached. Stage 3's raw wave array stays in authored order
## because tests/levels/test_level_3.gd indexes it against stage 2, so part (2)
## (chronological reorder) is intentionally skipped. The snapshots below pin
## the time-sorted spawn schedule taken from main, proving both cleanups change
## no spawn.

const STAGE_3_PATH := "res://data/stages/stage_3.tres"
const STAGE_4_PATH := "res://data/stages/stage_4.tres"
const ENEMY_DIR_PREFIX := "res://data/enemies/"

const STAGE_3_SCHEDULE: Array[String] = [
	"1.50|plasma_cell|5",
	"4.20|plasma_cell|5",
	"7.00|eosinophil|4",
	"8.60|bile_spitter|2",
	"10.00|vein_crawler|2",
	"11.20|antibody|2",
	"12.50|plasma_cell|5",
	"15.50|thrombus|1",
	"18.00|platelet_mine|3",
	"19.00|marrow_turret|2",
	"20.20|basophil|1",
	"21.50|eosinophil|4",
	"22.50|mast_cell|1",
	"23.50|neutrophil|2",
	"25.00|weaver|1",
	"26.50|platelet_mine|3",
	"27.20|dendritic_cell|2",
	"28.00|marrow_turret|3",
	"28.40|sickle_cell|2",
	"30.00|plasma_cell|5",
	"33.00|thrombus|1",
	"36.00|eosinophil|5",
	"37.00|neutrophil|2",
	"38.50|clotter|1",
	"41.00|plasma_cell|6",
	"42.30|prion|2",
	"43.50|marrow_turret|2",
	"45.50|leech|7",
	"47.50|lymph_node|1",
	"47.70|clotter|1",
	"55.00|parasite|10",
	"57.20|fibrin_weaver|1",
	"58.50|sickle_cell|3",
	"62.00|bile_spitter|2",
	"65.50|antibody|4",
	"67.60|fibrin_weaver|1",
	"69.00|platelet_mine|3",
	"72.50|parasite|12",
	"76.00|tapeworm_head|1",
	"80.00|sickle_cell|4",
	"84.00|bile_spitter|2",
	"85.50|antibody|4",
	"87.20|macrophage|1",
	"89.00|parasite|10",
	"90.50|platelet_mine|2",
	"92.00|fibrin_weaver|1",
	"94.00|tapeworm_head|1",
	"97.00|sickle_cell|3",
]

const STAGE_4_SCHEDULE: Array[String] = [
	"1.50|sticker_swarm|5",
	"4.20|sticker_swarm|5",
	"7.00|jelly_blob|4",
	"8.60|balloon_bomber|2",
	"10.00|eraser_block|2",
	"11.20|pencil_dart|2",
	"12.50|sticker_swarm|5",
	"15.50|balloon_bomber|1",
	"18.00|comic_bubble|3",
	"19.00|paint_can|2",
	"20.20|eraser_block|1",
	"21.50|jelly_blob|4",
	"22.50|stamp_press|1",
	"23.50|ink_blot|2",
	"25.00|stamp_press|1",
	"26.50|comic_bubble|3",
	"27.20|comic_bubble|2",
	"28.00|paint_can|3",
	"28.40|crayon_sprinter|2",
	"30.00|sticker_swarm|5",
	"33.00|balloon_bomber|1",
	"36.00|jelly_blob|5",
	"37.00|ink_blot|2",
	"38.50|stamp_press|1",
	"41.00|sticker_swarm|6",
	"42.30|windup_toy|2",
	"43.50|paint_can|2",
	"45.50|sticker_swarm|7",
	"47.50|glue_gunner|1",
	"47.70|eraser_block|1",
	"55.00|pencil_dart|5",
	"58.50|sticker_swarm|3",
	"62.00|ink_blot|2",
	"65.50|windup_toy|3",
	"69.00|crayon_sprinter|4",
	"72.00|eraser_block|1",
	"75.50|jelly_blob|3",
	"86.00|balloon_bomber|2",
	"90.00|stamp_press|1",
	"94.00|rubber_drone|6",
	"98.00|dart|2",
	"102.00|comic_bubble|4",
	"106.00|glue_gunner|1",
	"110.00|crayon_sprinter|5",
	"114.00|weaver|2",
	"118.00|stamp_press|1",
	"122.00|scribble_wisp|5",
	"126.00|origami_crane|4",
	"130.00|rubber_drone|6",
	"133.00|ink_blot|3",
	"136.00|comic_bubble|4",
	"139.00|spinner|1",
	"142.00|balloon_bomber|2",
	"145.00|crayon_sprinter|5",
]


func test_stage4_declares_only_used_enemies() -> void:
	var stage := load(STAGE_4_PATH) as StageDef
	assert_not_null(stage, "stage_4.tres loads as StageDef")
	if stage == null:
		return
	var used := {}
	for wave: WaveDef in stage.waves:
		if wave != null and wave.enemy != null:
			used[wave.enemy.id] = true
	for segment: TypingSegmentDef in stage.typing_segments:
		if segment == null:
			continue
		for enemy: EnemyDef in segment.roster:
			if enemy != null:
				used[enemy.id] = true

	var declared := _declared_enemy_paths(STAGE_4_PATH)
	assert_gt(declared.size(), 0, "stage_4 declares at least one enemy ext_resource")
	for path: String in declared:
		var enemy := load(path) as EnemyDef
		assert_not_null(enemy, "%s loads as EnemyDef" % path)
		if enemy == null:
			continue
		assert_true(used.has(enemy.id),
			"declared enemy '%s' (%s) is referenced by a wave or typing segment"
			% [enemy.id, path])


func test_stage3_waves_chronological() -> void:
	# Part (2) intentionally skipped: tests/levels/test_level_3.gd indexes
	# stage_3.waves[i] against stage_2.waves[i], and the HOOK-9/10 tests treat
	# waves after STAGE_2.waves.size() as the extra stretch, so reordering the
	# raw array would break those read-only contract tests.
	pending("Part (2) skipped: stage_3 waves are indexed by position in tests/levels/test_level_3.gd and tests/levels/test_stage_3_hook9.gd, so the chronological reorder is not applied.")
	return


func test_stage_spawn_schedule_unchanged() -> void:
	var stage3 := load(STAGE_3_PATH) as StageDef
	var stage4 := load(STAGE_4_PATH) as StageDef
	assert_not_null(stage3, "stage_3.tres loads as StageDef")
	assert_not_null(stage4, "stage_4.tres loads as StageDef")
	if stage3 == null or stage4 == null:
		return
	assert_eq(_schedule_signature(stage3), STAGE_3_SCHEDULE,
		"stage_3 sorted (time, enemy, count) spawn schedule is unchanged")
	assert_eq(_schedule_signature(stage4), STAGE_4_SCHEDULE,
		"stage_4 sorted (time, enemy, count) spawn schedule is unchanged")


func _declared_enemy_paths(path: String) -> Array[String]:
	var out: Array[String] = []
	var text := FileAccess.get_file_as_string(path)
	assert_false(text.is_empty(), "%s is readable" % path)
	for line: String in text.split("\n"):
		if not line.begins_with("[ext_resource"):
			continue
		if not line.contains("type=\"Resource\""):
			continue
		var res_path := _ext_resource_path(line)
		if res_path.begins_with(ENEMY_DIR_PREFIX):
			out.append(res_path)
	return out


func _ext_resource_path(line: String) -> String:
	var marker := "path=\""
	var start := line.find(marker)
	if start < 0:
		return ""
	start += marker.length()
	var end := line.find("\"", start)
	if end < 0:
		return ""
	return line.substr(start, end - start)


func _schedule_signature(stage: StageDef) -> Array[String]:
	var entries: Array[Dictionary] = []
	for i in stage.waves.size():
		var wave: WaveDef = stage.waves[i]
		if wave == null:
			continue
		entries.append({
			"time": wave.time,
			"index": i,
			"id": String(wave.enemy.id) if wave.enemy != null else "",
			"count": wave.count,
		})
	entries.sort_custom(_comes_before)
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append("%.2f|%s|%d" % [
			float(entry["time"]), String(entry["id"]), int(entry["count"]),
		])
	return out


func _comes_before(a: Dictionary, b: Dictionary) -> bool:
	var a_time := float(a["time"])
	var b_time := float(b["time"])
	if is_equal_approx(a_time, b_time):
		return int(a["index"]) < int(b["index"])
	return a_time < b_time
