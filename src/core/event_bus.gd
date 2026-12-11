extends Node
## Global signal bus. The only autoload in the project.
##
## Holds no state. Systems emit and listen here instead of reaching into each
## other through node paths. Cells are grid coordinates (Vector2i); convert
## with GridMetrics.cell_center().
##
## Direction of travel is part of each signal's contract:
##   core -> everyone : run_*, round_*, sim_*, food_eaten, ...
##   ui   -> core     : start_requested, upgrade_chosen, restart_requested, ...

# --- Run lifecycle (core -> all) -------------------------------------------
signal run_started(run_seed: int)
signal run_ended(won: bool, stats: Dictionary)
signal round_started(round_index: int, total_rounds: int, target: int, time_limit: float)
signal round_cleared(round_index: int, score: int)
signal round_failed(round_index: int, score: int, target: int, reason: String)
signal state_changed(state_name: String)

# --- Simulation (core -> view/effects/audio/hud) ----------------------------
## Emitted after a round simulation is created; listeners may keep the
## reference for reading. Never mutate it outside src/core.
signal sim_created(sim: RoundSim)
## Emitted after every simulation tick.
signal sim_stepped(sim: RoundSim)
signal timer_changed(time_left: float, time_limit: float)
signal score_changed(score: int, target: int)
signal food_eaten(cell: Vector2i, chips: int, mult: int, points: int, combo: int, golden: bool)
signal food_spawned(cell: Vector2i, golden: bool)
signal snake_died(cell: Vector2i, reason: String)
signal ghost_used(cell: Vector2i)
signal tail_cut(cell: Vector2i, segments: int, points: int)
signal enemy_killed(cell: Vector2i, points: int)
signal explosion(cell: Vector2i, radius: int)
signal wall_shattered(cell: Vector2i)

# --- Upgrades (core <-> ui) -------------------------------------------------
signal upgrades_offered(options: Array)
signal modifiers_changed(active: Array)

# --- Requests (ui -> core) --------------------------------------------------
## run_seed < 0 means "pick a random seed".
signal start_requested(run_seed: int)
signal upgrade_chosen(modifier_id: StringName)
signal restart_requested
signal pause_toggled(paused: bool)

# --- Presentation (core -> all) ---------------------------------------------
## Film mode hides debug text (seed, FPS) for clean OBS captures.
signal film_mode_changed(enabled: bool)
