extends GutTest
## FIX-RESULTSFIT: the results panel keeps its title and buttons on screen at
## 1600x900 by scrolling the variable block, and Stats stops repeating the rows
## the Detail block already shows.

const EndScreenScript := preload("res://src/ui/end_screen.gd")
const EndScreenScene := preload("res://src/ui/end_screen.tscn")
const VIEWPORT_SIZE := Vector2i(1600, 900)


func _long_stats() -> Dictionary:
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
		"upgrades": ["Rail Driver", "Twin Cursor", "Missile Swarm",
			"Phase Dash", "Shield Cap", "Scrap Magnet"],
		"discovered": ["Neon Bloom", "Glass Cannon", "Iron Lotus"],
		"mode_label": "Normal",
	}


func test_scroll_max_height_formula() -> void:
	assert_almost_eq(EndScreenScript.PANEL_MAX_FRAC, 0.92, 0.0001)
	assert_eq(EndScreenScript.MIN_SCROLL_PX, 120)
	assert_almost_eq(EndScreenScript.scroll_max_height(900.0, 300.0), 528.0, 0.001)
	assert_almost_eq(EndScreenScript.scroll_max_height(900.0, 0.0), 828.0, 0.001)
	assert_almost_eq(EndScreenScript.scroll_max_height(100.0, 500.0),
		float(EndScreenScript.MIN_SCROLL_PX), 0.001)


func test_results_panel_fits_1600x900() -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEWPORT_SIZE
	add_child_autofree(viewport)
	var screen: EndScreen = EndScreenScene.instantiate()
	viewport.add_child(screen)
	await get_tree().process_frame
	screen._on_run_ended(false, _long_stats())
	for _frame in 4:
		await get_tree().process_frame
	var view_rect := Rect2(Vector2.ZERO, Vector2(VIEWPORT_SIZE))
	var title := screen.get_node("%Title") as Control
	var retry := screen.get_node("%RetryButton") as Control
	var new_button := screen.get_node("%NewButton") as Control
	assert_true(view_rect.encloses(title.get_global_rect()),
		"GAME OVER title stays fully on screen: %s" % title.get_global_rect())
	assert_true(view_rect.encloses(retry.get_global_rect()),
		"Retry button stays fully on screen: %s" % retry.get_global_rect())
	assert_true(view_rect.encloses(new_button.get_global_rect()),
		"New Run button stays fully on screen: %s" % new_button.get_global_rect())


func test_core_stats_not_listed_twice() -> void:
	var detail_keys := PackedStringArray()
	for spec in RunStatsModel.ROW_ORDER:
		detail_keys.append(String(spec.get("key", "")))
	var lines: PackedStringArray = EndScreenScript.summary_lines(_long_stats(), detail_keys)
	var text := "\n".join(lines)
	for label in ["Score", "Kills", "Best chain", "Grazes", "Capsules", "Seed"]:
		assert_false(text.contains(label + "  "), "Stats must not repeat %s" % label)
	assert_string_contains(text, "Scrap  215")
	assert_string_contains(text, "Relics  Hollow Bell")
