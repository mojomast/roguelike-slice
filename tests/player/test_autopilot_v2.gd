extends GutTest
## BOT-1 contract: the autopilot reads boss beam telegraphs, clears every
## seed in the slice, and stays deterministic.

const RunSim := preload("res://tests/helpers/run_sim.gd")
const SPEED := 260.0


func _world(player: Vector2) -> WorldContext:
	var w := WorldContext.new()
	w.player_pos = player
	return w


func _play(run_seed: int, sectors: int) -> Dictionary:
	# This contract is about the shooter autopilot over repeated sector 1 runs.
	# Typing segments (covered by the typing tests and the level 3 and 5 sims)
	# are switched off so a typing break cannot reshuffle which seeds are marginal.
	var settings := Settings.instance()
	var was_enabled := settings.typing_segments_enabled
	settings.typing_segments_enabled = false
	var sim := RunSim.new(self)
	var out := sim.play(run_seed, sectors)
	sim.dispose()
	settings.typing_segments_enabled = was_enabled
	return out


func test_bot_dodges_telegraphed_beam() -> void:
	var band := Rect2(0, 330, 1280, 40)
	var w := _world(Vector2(300, 360))
	w.hazards = [band]
	var intent := Autopilot.new(null, func() -> float: return SPEED).read(w, false)
	var next := w.player_pos + intent.move.normalized() * SPEED * 0.12
	assert_false(band.grow(8.0).has_point(next), "moves out of the telegraphed beam band")


func test_seeds_zero_to_seven_win() -> void:
	for run_seed in range(8):
		var out := _play(run_seed, RunState.TOTAL_SECTORS)
		assert_eq(out.outcome, true, "seed %d: %s" % [run_seed, str(out)])


func test_bot_is_deterministic() -> void:
	var a := _play(7, RunState.TOTAL_SECTORS)
	var b := _play(7, RunState.TOTAL_SECTORS)
	assert_eq(a.score, b.score)
	assert_eq(a.kills, b.kills)
	assert_eq(a.ticks, b.ticks)
