# Testing

Shotty Pew Pew 2 uses [GUT](https://github.com/bitwes/Gut) (the repo's only
addon) for GDScript tests. The suite runs headless, at a fixed step, and must
not need a GPU, an audio device or the network. This page covers how to run it,
where tests live, the shared helpers and the conventions a new test should
follow.

## Running the suite

Both scripts do an import pass first (so class names and `.uid` files exist),
then run every file matching `test_*.gd` under `tests/`:

| Task | Linux / macOS | Windows |
|---|---|---|
| Whole suite | `tools/run_tests.sh` | `tools\run_tests.bat` or `powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1` |
| One file | `tools/run_tests.sh -gselect=test_run_sim.gd` | `tools\run_tests.bat -gselect=test_run_sim.gd` or `powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1 -gselect=test_run_sim.gd` |

`-gselect` matches a test filename; any other GUT argument can be passed the
same way. Exit code `0` means every non-pending test passed. GUT also writes
`test_results/junit.xml` and prints a run summary with script, test, assert and
pending counts. As of Dec 14, 2026 the suite has about 1,950 test functions in
about 480 files, and a full local run takes tens of minutes. Workers run only
the tests for what they touch (`-gselect=`); GitHub CI runs the full suite on
Ubuntu and Windows and is the gate for merging.

The scripts look for Godot in this order: `$GODOT`, a gitignored local cache,
then `godot` or `godot4` on `PATH`; failing that they download the build pinned
in `tools/godot_version.txt` into that cache. Run the import pass manually after
pulling new assets if class names are reported missing:
`godot --headless --path . --import`.

## Test folder layout

One folder per system or content area, each mirroring the source layout:

- `tests/assets/` - art asset acceptance checks: Python `unittest` files that
  render, read and compare PNGs against the asset contract outside GUT.
- `tests/audio/` - `AudioDirector`, music cues and intensity layers, SFX bank.
- `tests/boss/` - per-boss gameplay: parts, choreography and named bosses.
- `tests/bosses/` - boss-definition data lint, level 4/5 core sprites and tuning.
- `tests/bullets/` - `BulletField`, `PatternRunner` and player bullet tinting.
- `tests/combat/` - `CombatSpace` physics hit queries.
- `tests/components/` - health, movement, drop tables, emitters, ground walkers,
  world context.
- `tests/core/` - `EventBus`/`GameWorld`/`RunState`/`SeededRng`/CLI/profile, the
  main scene, and content-id lint.
- `tests/enemies/` - `EnemyFactory` and per-enemy behaviour, including the
  level 4/5 additions.
- `tests/gpu_fx/` - Neon Storm `GpuField` CPU fallback and the optional
  RenderingDevice compute path.
- `tests/helpers/` - shared test-only drivers (`run_sim.gd`).
- `tests/integration/` - cross-system hookup checks.
- `tests/levels/` - level defs, track art, boss backdrops and stage data lint.
- `tests/pickups/` - `PickupField`, medals and bomb pickups.
- `tests/player/` - player scene/components, autopilot, option trails,
  formations and seeking.
- `tests/run/` - sector modifiers, blood milestones, bomb drops and per-run gore
  stats.
- `tests/sim/` - whole-sector Autopilot guards for levels 1-5 and typing.
- `tests/skins/` - `SkinLibrary`, the asset contract, art coverage and texture
  filtering.
- `tests/stage/` - `StageDirector`, waves/formations/elites, mid-bosses,
  parallax and tracks.
- `tests/tools/` - checks for `tools/`: `balance_report.gd` in GUT and the
  release workflow in a Python test.
- `tests/typing/` - Type Pew mode: engine, director, bosses, cards, view, input
  and word banks.
- `tests/ui/` - HUD, overlays, pause/draft/end screens, title and score popups.
- `tests/upgrades/` - `UpgradeDef`, `RuleSet`, the registry and per-card content.
- `tests/vfx/` - VFX bus, defs/profiles, blocks, post stack, camera, hit-stop and
  gore.
- `tests/weapons/` - `WeaponSystem`, power bar/decks, weapon variants and fusion
  recipes.

Files are named `test_<topic>.gd` and live in the folder of the system they
exercise. GUT only collects that prefix/suffix (see `.gutconfig.json`), so the
Python files under `tests/assets/` and `tests/tools/` are not part of the GUT
count.

## Shared helpers

- `tests/helpers/run_sim.gd` plays whole sectors without scene-tree timing.
  Preload it (`const RunSim := preload("res://tests/helpers/run_sim.gd")`, as
  `tests/sim/test_run_sim.gd` does), build it with `RunSim.new(parent)`, call
  `start(seed)`, then `play_sector()` or `play(seed, sectors)`. It sets
  `GameWorld.set_physics_process(false)`, steps at `GameWorld.DT`, drafts with
  `RunController.autoplay_pick` and returns a summary dictionary (`cleared`,
  `outcome`, `score`, `lives`, `kills`, `deaths`, `ticks`, `picks`). Use it for
  run-level and balance checks; use a focused test for one component's
  behaviour. Call `dispose()` when done.
- `tests/vfx/vfx_test_util.gd` provides `tick_all(bus, seconds, dt)` and
  `block_kinds(def)` for VFX tests so effects can advance without waiting frames.
  `preload` it like `tests/integration/test_feature_hookup.gd` does.

The asset and release checkers under `tests/assets/` and `tests/tools/` are
Python `unittest` files, run separately from GUT and not run by CI. Run them
with `python3 -m unittest discover -s tests/assets -t . -p 'test_*.py'`. Most
use only the standard library and a few need Pillow or NumPy; the determinism checks re-render art and
need Blender 4.5, so set `LEVEL1_SKIP_RENDER=1` to check only the committed
files. On a machine without Blender the re-render checks fail or skip, which is
expected.

## Conventions

- **Start with `extends GutTest`.** Use static types everywhere; warnings are
  errors, so a value inferred from a `Variant` must be typed explicitly.
- **One behaviour per test.** Name the function after the behaviour, for example
  `test_rail_pierces_every_enemy_on_the_line`, and add a `##` header when the
  file guards a ticket contract.
- **Let the framework own nodes.** Use `add_child_autofree(Node.new())` for
  nodes created by the test. It cleans up even when an assert fails. Free
  long-lived worlds you create yourself (the Autopilot guards call `world.free()`).
- **Signals through `EventBus`.** `watch_signals(EventBus)` followed by
  `assert_signal_emitted_with_parameters(...)` is the usual shape; the guard
  tests connect handlers and disconnect them before freeing the world.
- **Seeded, fixed-step runs.** Never call `randi()`/`randf()` in game logic;
  build `SeededRng.new(seed)` or `RunState.new(seed)` and drive
  `GameWorld.step(GameWorld.DT)` explicitly. Autopilot guard files loop over
  `SEED_COUNT := 8` seeds and cache each result in a `_runs` dictionary so two
  test functions do not replay the same expensive run.
- **Budget the guards twice.** `MAX_TICKS := 60 * seconds` caps simulated time
  (`for i in MAX_TICKS` with a `break` on `sector_finished`), so a stuck run
  fails instead of hanging the suite. A wall-clock check such as
  `RUN_TIME_BUDGET_MS := 20000` catches a run that technically finishes but is
  too slow for CI. Keep both constants at the top of the file.
- **No environment assumptions.** Tests must pass headless and must not need a
  GPU, audio device or network. Use `res://` paths and data preloads; never an
  absolute path.
- **Content lint is preferred over play-testing.** Load shipped `.tres` files,
  then assert ids, references, ordering and time bounds. A bad resource then
  fails CI before it reaches the camera.

## Pending tests

`pending("reason")` tells GUT to mark a test as pending: it is neither a pass
nor a failure. It is only for a check that cannot run in this environment, not
for a broken assertion. The headless suite has no `RenderingDevice`, so the
GPU-only Neon Storm tests call
`pending("RenderingDevice is not available")` and return; that is why the run
summary reports three pending tests. The same pattern guards optional art that
may not be in a checkout (`pending("assets/level1 has not landed")`). When the
capability is present the tests run normally. Do not use `pending` to silence a
real failure.

## Data-lint test example

From `tests/levels/test_stage_data_lint.gd`: preload the shipped resource, walk
its authored arrays and assert the contract. This test needs no scene tree.

```gdscript
extends GutTest

const STAGE_5 := preload("res://data/stages/stage_5.tres")


func test_stage5_waves_are_time_ordered() -> void:
	_assert_time_ordered(STAGE_5)


func _assert_time_ordered(stage: StageDef) -> void:
	assert_gt(stage.waves.size(), 0, "%s has waves" % stage.id)
	for i in range(1, stage.waves.size()):
		var prev: WaveDef = stage.waves[i - 1]
		var cur: WaveDef = stage.waves[i]
		assert_not_null(prev, "%s wave %d is authored" % [stage.id, i - 1])
		assert_not_null(cur, "%s wave %d is authored" % [stage.id, i])
		if prev == null or cur == null:
			continue
		assert_gte(cur.time, prev.time,
			"%s wave %d (%.2fs) stays after wave %d (%.2fs)" %
			[stage.id, i, cur.time, i - 1, prev.time])
```

Include a clear failure message naming the stage, wave index and values, so a
red CI run points at the bad row without opening the `.tres`.

## Autopilot guard example

From `tests/sim/test_level3_autopilot.gd`: play the real world with the
`Autopilot`, record boss events from `EventBus`, and cap both simulated ticks
and wall-clock time.

```gdscript
extends GutTest

const LEVEL: LevelDef = preload("res://data/levels/level_3.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")

const SEED_COUNT := 8
const MID_BOSS := "Clot Colossus"
const BOSS := "Heart of the Vein"
const MAX_TICKS := 60 * 180
const RUN_TIME_BUDGET_MS := 20000

var _runs: Dictionary = {}


func _run(seed: int) -> Dictionary:
	if _runs.has(seed):
		return _runs[seed]
	var out := _play(seed)
	_runs[seed] = out
	return out


func _play(seed: int) -> Dictionary:
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(seed)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())

	var spawned: Array[String] = []
	var defeated: Array[String] = []
	var outcome: Array = [null]
	var on_spawn := func(name: String) -> void: spawned.append(name)
	var on_defeat := func(name: String, _at: Vector2) -> void: defeated.append(name)
	EventBus.boss_spawned.connect(on_spawn)
	EventBus.boss_defeated.connect(on_defeat)
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)

	world.begin_sector(LEVEL.stage, run.rules(), run.sector_rng(), run.sector, LEVEL.track)
	for i in MAX_TICKS:
		world.step(GameWorld.DT)
		if outcome[0] != null:
			break

	EventBus.boss_spawned.disconnect(on_spawn)
	EventBus.boss_defeated.disconnect(on_defeat)
	var result := {
		"seed": seed,
		"outcome": outcome[0],
		"survived": outcome[0] == true and world.lives > 0,
		"lives": world.lives,
		"deaths": int(world.stats.deaths),
		"kills": int(world.stats.kills),
		"ticks": world.tick_count,
		"spawned": spawned,
		"defeated": defeated,
	}
	world.free()
	return result


func _describe(result: Dictionary) -> String:
	return "outcome=%s lives=%d deaths=%d kills=%d ticks=%d spawned=%s defeated=%s" % [
		str(result.outcome), int(result.lives), int(result.deaths), int(result.kills),
		int(result.ticks), str(result.spawned), str(result.defeated)]


func test_level3_seeds_0_to_7_survive_the_blood_stage() -> void:
	var failures: Array[String] = []
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		if not bool(result.survived):
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_true(failures.is_empty(), "\n".join(failures))


func test_level3_mid_boss_and_boss_are_defeated() -> void:
	var failures: Array[String] = []
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		var defeated: Array = result.defeated
		if not defeated.has(MID_BOSS) or not defeated.has(BOSS):
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_true(failures.is_empty(), "\n".join(failures))
```

Collect every seed's failure into one message rather than failing on the first;
that makes a flaky or newly broken seed obvious in a single run. Keep the
`MAX_TICKS` comment explaining how the number was derived (boss arrival plus
the world's time limit), so the next contributor can re-budget it safely.

## Never edit tests to make content pass

Existing tests are read-only. A ticket may change a test only when its contract
names that test. If new content fails an existing data-lint or guard test, fix
the content (or the data) and re-run the suite; do not edit, skip, weaken or
`pending` the test. If a test genuinely blocks the work, stop and record why in
a progress note under `docs/progress/` and propose the ticket that owns the
change.

A ticket is done when its named tests exist, pass under `tools/run_tests.*`, and
CI is green - a done message is not proof.
