class_name HeadlessRun
extends RefCounted
## Plays a whole run with the Autopilot and no rendering, as fast as the CPU
## allows. Used for balance tests and as the reference for the GPU capture.
## Upgrade choice: the first offered card (deterministic).


static func play(run_seed: int, registry: ModifierRegistry) -> Dictionary:
	var run := RunState.new(run_seed)
	var rounds_log: Array[Dictionary] = []
	while true:
		var sim := run.build_round()
		var target := run.target_for(run.round_index)
		var time_left := run.time_limit_for(run.round_index, sim.rules)
		var outcome := RunState.Outcome.CONTINUE
		while outcome == RunState.Outcome.CONTINUE:
			sim.queue_turn(Autopilot.choose_dir(sim))
			sim.step()
			time_left -= sim.tick_dt
			outcome = RunState.round_outcome(sim, time_left, target)
		var cleared := outcome == RunState.Outcome.CLEARED
		run.record_round(sim, cleared)
		rounds_log.append({"round": run.round_index, "score": sim.score, "target": target,
			"cleared": cleared, "death": sim.death_reason, "ticks": sim.tick_count})
		if not cleared:
			return _result(run, false, rounds_log)
		if run.is_final_round():
			return _result(run, true, rounds_log)
		var offer := run.roll_offer(registry)
		if not offer.is_empty():
			run.add_modifier(offer[0])
		run.advance()
	return {}


static func _result(run: RunState, won: bool, rounds_log: Array[Dictionary]) -> Dictionary:
	return {"won": won, "rounds_cleared": run.stats.rounds_cleared, "score": run.total_score,
		"modifiers": run.modifier_ids.duplicate(), "rounds": rounds_log}
