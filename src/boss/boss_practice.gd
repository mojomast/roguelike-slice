class_name BossPractice
extends RefCounted
## The encounter log belongs to the profile, but is not a campaign unlock.
## Resolve ids against authored levels; never load a path supplied by a save.

const SPEEDS := [0.5, 0.75, 1.0, 1.25, 1.5]

var target: BossDef
var arena: LevelDef
var phase := 0
var speed := 1.0
var unlimited := true
var _score: ScoreKeeper
var _stats: Dictionary
var _ticks: int
var _difficulty: DifficultyBridge


static func remember(profile: Profile, boss: BossDef) -> void:
	if profile == null or profile.read_only or boss == null or boss.id == &"":
		return
	var logbook := ConfigFile.new()
	var path := profile.path + ".bosses"
	if FileAccess.file_exists(path) and logbook.load(path) != OK:
		return
	if not logbook.has_section_key("seen", boss.id):
		logbook.set_value("seen", boss.id, true)
		logbook.save(path)


static func roster(profile: Profile) -> Array[BossPractice]:
	var result: Array[BossPractice] = []
	var logbook := ConfigFile.new()
	if profile == null or logbook.load(profile.path + ".bosses") != OK:
		return result
	for level in LevelLibrary.all():
		if level.stage == null:
			continue
		var bosses: Array[BossDef] = [level.stage.boss, level.stage.mid_boss]
		bosses.append_array(level.stage.extra_mid_bosses)
		for boss in bosses:
			if boss == null or boss.phases.is_empty() or not logbook.has_section_key("seen", boss.id):
				continue
			var drill := BossPractice.new()
			drill.target = boss
			drill.arena = level
			result.append(drill)
			logbook.erase_section_key("seen", boss.id)
	return result


func isolate(world: GameWorld) -> void:
	_score = world.score
	_stats = world.stats
	_ticks = world.tick_count
	_difficulty = world.difficulty


func reset(world: GameWorld) -> void:
	world.score = ScoreKeeper.new()
	world.stats = _stats.duplicate()
	for key in world.stats:
		world.stats[key] = 0
	world.tick_count = 0
	world.difficulty = DifficultyBridge.new()
	world.hold_victory = false
	world.step_hook = _step.bind(world)


func restore(world: GameWorld) -> void:
	world.running = false
	world.step_hook = Callable()
	world.clear_field()
	world.score = _score
	world.stats = _stats
	world.tick_count = _ticks
	world.difficulty = _difficulty
	world.weapon_rack = null


func spawn(world: GameWorld) -> void:
	world.spawn_extra_boss(target)
	if phase > 0:
		var health := world.boss.health()
		health.hp = health.max_hp * (target.phases[phase].starts_below - 0.0001)
		EventBus.boss_health_changed.emit(health.fraction())


## Called after difficulty resolves its per-tick speed, instead of wave spawning.
func _step(_dt: float, _alive: int, world: GameWorld) -> void:
	world.ctx.bullet_speed_scale *= speed
	if unlimited and world.lives < 3:
		world.lives = 3
		EventBus.lives_changed.emit(world.lives)
