extends GutTest
## RESULTS-FIT: a fully populated results card, win or loss, stays inside the
## viewport at the sizes the game is played and filmed at. Nothing scrolls and
## nothing is clipped.

const EndScreenScene := preload("res://src/ui/end_screen.tscn")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]


class QuietShell extends MetaShell:
	func _ready() -> void:
		pass


func after_each() -> void:
	for size in SIZES:
		_wipe("user://test_results_fit_win_%s.cfg" % size.x)
		_wipe("user://test_results_fit_loss_%s.cfg" % size.x)


func test_worst_case_results_fit_inside_the_viewport() -> void:
	for size in SIZES:
		await _assert_fits(size, true)
		await _assert_fits(size, false)


func _assert_fits(size: Vector2i, won: bool) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	add_child_autofree(viewport)
	var shell := QuietShell.new()
	shell.name = "MetaShell"
	shell.last_rank = 1
	shell.last_duration_s = 3725.0
	shell.history.add(_record(250000, 50, true))
	viewport.add_child(shell)
	var screen: EndScreen = EndScreenScene.instantiate()
	var tag := "win" if won else "loss"
	var ach_path := "user://test_results_fit_%s_%s.cfg" % [tag, size.x]
	_wipe(ach_path)
	screen.achievement_tracker = AchievementTracker.new(ach_path)
	screen.history = _history()
	viewport.add_child(screen)
	var gore := screen.get_node("GoreStats") as GoreStats
	gore._blood_litres = 18.75
	gore._gibs = 240
	await get_tree().process_frame
	screen._on_run_ended(won, _worst_stats())
	for _frame in 6:
		await get_tree().process_frame
	var view := Rect2(Vector2.ZERO, Vector2(size))
	var content := screen.scroll.get_child(0) as Control
	_assert_inside(view, screen.panel, "panel %s %s" % [size, tag])
	_assert_inside(view, content, "content %s %s" % [size, tag])
	_assert_inside(view, screen.title, "title %s %s" % [size, tag])
	_assert_inside(view, screen.retry_button, "retry %s %s" % [size, tag])
	_assert_inside(view, screen.new_button, "new run %s %s" % [size, tag])
	var achievements := screen.meta_box.get_node_or_null("Achievements") as Control
	assert_not_null(achievements, "worst case announces achievements (%s)" % tag)
	_assert_inside(view, achievements, "achievements %s %s" % [size, tag])
	assert_eq(screen.scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED,
		"the results card does not scroll")
	assert_lte(content.get_global_rect().size.y, screen.scroll.get_global_rect().size.y + 1.0,
		"stats are clipped inside the card at %s (%s): content %s scroll %s" % [
			size, tag, content.get_global_rect(), screen.scroll.get_global_rect()])
	assert_string_contains(screen.stats_label.text, "GRADE:")
	assert_string_contains(screen.stats_label.text, "Difficulty")
	assert_string_contains(screen.stats_label.text, "Blood spilled")
	assert_string_contains(screen.detail.text, "RUN STATS")


func _assert_inside(view: Rect2, control: Control, what: String) -> void:
	var rect := control.get_global_rect()
	assert_true(rect.size.x > 1.0 and rect.size.y > 1.0, "%s has no size: %s" % [what, rect])
	assert_true(rect.position.x >= -1.0 and rect.position.y >= -1.0
		and rect.end.x <= view.size.x + 1.0 and rect.end.y <= view.size.y + 1.0,
		"%s sits outside %s: %s" % [what, view.size, rect])


func _worst_stats() -> Dictionary:
	return {
		"seed": 7,
		"score": 250000,
		"kills": 500,
		"max_chain": 40,
		"grazes": 80,
		"capsules": 45,
		"scrap": 9999,
		"sector": 5,
		"total_sectors": 5,
		"sectors_cleared": 5,
		"deaths": 0,
		"duration_s": 3725.0,
		"relics": "Magnet Coil, Hull Patch, Salvage Rig, Overcharger, Iron Root, Salt Lens",
		"relic_count": 6,
		"unlocks": ["Launch Day", "Core Breaker", "Glass Wing", "Iron Lotus"],
		"upgrades": ["Rail Driver", "Twin Cursor", "Missile Swarm", "Phase Dash",
			"Shield Cap", "Scrap Magnet", "Glass Cannon", "Extra Ship"],
		"discovered": ["Neon Bloom", "Glass Cannon", "Iron Lotus", "Blood Nova", "Orbit Storm"],
		"mode": "pressure_8",
		"mode_label": "Pressure 8",
		"new_best": true,
		"endless_waves": 24,
		"checkpoint": 5,
		"objectives": "Rescue the courier, Hold the gate, No damage",
		"bonus_payout": 5000,
		"extends": 3,
		"continues_used": 2,
		"difficulty_label": "Nightmare",
		"unranked": true,
	}


func _history() -> RunHistory:
	var history := RunHistory.new()
	history.add(_record(180000, 10, false))
	history.add(_record(210000, 20, true))
	history.add(_record(250000, 30, true))
	return history


func _record(score: int, at_unix: int, won: bool) -> Dictionary:
	return {
		"score": score,
		"mode": "pressure_8",
		"seed": 7,
		"sector_reached": 5,
		"duration_s": 3725.0,
		"won": won,
		"lives_lost": 0,
		"at_unix": at_unix,
		"difficulty": "nightmare",
	}


func _wipe(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
