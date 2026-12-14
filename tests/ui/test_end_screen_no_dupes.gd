extends GutTest
## FIX-ENDDUP: the results screen shows every stat exactly once. The Stats
## block owns the core headline rows; the Detail ("RUN STATS") block lists the
## remaining rows, so no "Label  value" row label appears in both.

const EndScreenScene := preload("res://src/ui/end_screen.tscn")
const CORE_LABELS := ["Score", "Kills", "Best chain", "Grazes", "Capsules", "Seed"]


func _stats() -> Dictionary:
	return {
		"seed": 7,
		"score": 91278,
		"kills": 140,
		"max_chain": 26,
		"grazes": 4,
		"capsules": 27,
		"scrap": 215,
		"sector": 1,
		"total_sectors": 5,
		"relics": "Hollow Bell, Iron Root, Salt Lens, Ember Chain",
		"unlocks": ["Launch Day"],
		"upgrades": ["Rail Driver", "Twin Cursor", "Missile Swarm"],
		"discovered": ["Neon Bloom", "Glass Cannon"],
		"mode_label": "Normal",
	}


func _driven_screen() -> EndScreen:
	var screen: EndScreen = EndScreenScene.instantiate()
	add_child_autofree(screen)
	screen._on_run_ended(false, _stats())
	return screen


## Every "Label  value" line in `text`, reduced to its label. Heading and
## history lines have no double-space separator and are skipped.
func _row_labels(text: String) -> Array[String]:
	var labels: Array[String] = []
	for line in text.split("\n"):
		if not line.contains("  "):
			continue
		labels.append(line.split("  ", false, 1)[0])
	return labels


func _all_row_labels(screen: EndScreen) -> Array[String]:
	var labels: Array[String] = _row_labels(screen.stats_label.text)
	labels.append_array(_row_labels(screen.detail.text))
	return labels


func test_results_rows_listed_once() -> void:
	var screen := _driven_screen()
	await get_tree().process_frame
	await get_tree().process_frame
	var labels := _all_row_labels(screen)
	assert_gt(labels.size(), 0, "the screen lists result rows: %s" % str(labels))
	var seen: Dictionary = {}
	for label in labels:
		assert_false(seen.has(label), "row label %s appears twice" % label)
		seen[label] = true


func test_results_still_show_core_stats() -> void:
	var screen := _driven_screen()
	await get_tree().process_frame
	await get_tree().process_frame
	var labels := _all_row_labels(screen)
	for core in CORE_LABELS:
		assert_eq(labels.count(core), 1, "core stat %s appears once" % core)
