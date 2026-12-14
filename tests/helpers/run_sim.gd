extends RefCounted
## Headless run driver for tests and balance probes: plays whole sectors at
## a fixed step with the Autopilot and the bot's draft taste, no scene tree
## timing involved. Usage: RunSim.new(parent_node).play(seed) -> summary.

const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const MAX_SECTOR_TICKS := 60 * 150

var parent: Node
var world: GameWorld
var run: RunState
var registry := UpgradeRegistry.load_dir()
## Same between-sector shop, boon and rest a real run takes. A five-sector
## replay of stage 1 uses these stops, so the bot is not flying a longer
## route with none of the scrap and relics a player would have.
var meta: RunMeta
## Level track to play the stage on (null = the plain timeline).
var track: LevelTrackDef
## Opt-in: play sectors 0..4 on the real levels 1..5 through
## LevelLibrary.for_sector, the same mapping RunController uses. Default false
## replays stage_1 for every sector so existing sim results stay unchanged.
var levels_mode := false
## Stage id the driver began for each sector it attempted, in order. Recorded
## in both modes so callers can assert which level a sector played.
var stage_ids: Array[StringName] = []
var _result: Variant = null


func _init(p_parent: Node) -> void:
	parent = p_parent


func start(run_seed: int) -> void:
	stage_ids.clear()
	world = GameWorld.new()
	parent.add_child(world)
	world.set_physics_process(false)
	world.sector_finished.connect(func(won: bool) -> void: _result = won)
	run = RunState.new(run_seed)
	meta = RunMeta.new()
	meta.begin(run, null, registry)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())


## Plays one sector to its end (or the tick cap). Returns true/false/null.
func play_sector() -> Variant:
	_result = null
	var rules := run.rules()
	if meta != null:
		rules = meta.apply_relics(rules)
	var stage := STAGE
	var sector_track := track
	var index := run.sector
	if levels_mode:
		var level := LevelLibrary.for_sector(run.sector)
		if level != null:
			stage = level.stage
			sector_track = level.track
		index = run.sector_rank()
	stage_ids.append(stage.id)
	world.begin_sector(stage, rules, run.sector_rng(), index, sector_track)
	for i in MAX_SECTOR_TICKS * (3 if sector_track else 1):
		world.step(GameWorld.DT)
		if _result != null:
			break
	if _result != null:
		run.record_sector(world.stats, world.score.score, world.score.max_chain, _result)
	return _result


func draft() -> UpgradeDef:
	var offer := run.roll_draft(registry)
	var pick := RunController.autoplay_pick(offer)
	if pick:
		var before := run.rules().i("extra_lives")
		run.add_upgrade(pick)
		world.lives += run.rules().i("extra_lives") - before
	run.advance()
	return pick


func play(run_seed: int, sectors: int = RunState.TOTAL_SECTORS) -> Dictionary:
	var settings := Settings.instance()
	var was_typing_enabled := settings.typing_segments_enabled
	settings.typing_segments_enabled = false
	start(run_seed)
	var cleared := 0
	var picks: Array[String] = []
	var outcome: Variant = null
	for s in sectors:
		outcome = play_sector()
		if outcome != true:
			break
		cleared += 1
		if s < sectors - 1:
			if meta != null:
				meta.on_sector_cleared(run.sector)
			var pick := draft()
			if pick:
				picks.append(String(pick.id))
			if meta != null:
				var kind := meta.commit(0)
				if meta.needs_prompt(kind):
					meta.resolve(kind, world)
	settings.typing_segments_enabled = was_typing_enabled
	return {"seed": run_seed, "cleared": cleared, "outcome": outcome, "score": world.score.score,
		"lives": world.lives, "kills": world.stats.kills, "deaths": world.stats.deaths,
		"ticks": world.tick_count, "picks": picks}


func dispose() -> void:
	if world:
		world.free()
		world = null
