class_name StageDirector
extends RefCounted
## Plays a StageDef: spawns waves on schedule, then warns and spawns the
## boss. Each sector remixes the timeline from a seeded RNG: small timing
## jitter, vertical mirroring and extra members as rank rises.

signal spawn_requested(enemy: EnemyDef, at: Vector2, mirror: bool, formation_id: int, formation_drop: bool)
signal boss_requested(boss: BossDef)

enum Phase { WAVES, WARNING, BOSS }

var stage: StageDef
var time := 0.0
var phase := Phase.WAVES
var _schedule: Array[Dictionary] = []
var _cursor := 0
var _warning_left := 0.0
var _formation_seq := 0


func start(p_stage: StageDef, rng: SeededRng, rank: float) -> void:
	stage = p_stage
	time = 0.0
	phase = Phase.WAVES
	_cursor = 0
	_schedule = build_schedule(stage, rng, rank)


## Expands waves into individual timed spawns. Pure, so tests can check
## that the same seed always gives the same sector.
static func build_schedule(p_stage: StageDef, rng: SeededRng, rank: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var formation := 0
	for w in p_stage.waves:
		if w.enemy == null:
			continue
		formation += 1
		var jitter := (rng.randf() - 0.5) * 0.8
		var mirror := w.mirrorable and rng.chance(0.5)
		var extra := int(floor(rank * 0.75)) if w.count > 1 else 0
		var n := w.count + extra
		var base_y := 1.0 - w.y if mirror else w.y
		for k in n:
			var y := base_y * 600.0 + 60.0
			var x := 1340.0
			var t := w.time + jitter
			match w.formation:
				WaveDef.Formation.LINE:
					t += k * w.interval
				WaveDef.Formation.COLUMN:
					y += (k - (n - 1) * 0.5) * w.spacing
				WaveDef.Formation.V:
					y += (k - (n - 1) * 0.5) * w.spacing
					x += absf(k - (n - 1) * 0.5) * w.spacing * 0.8
				WaveDef.Formation.STAGGER:
					t += k * w.interval
					y += (w.spacing if k % 2 == 0 else -w.spacing) * (-1.0 if mirror else 1.0)
			out.append({"time": maxf(0.0, t), "enemy": w.enemy, "pos": Vector2(x, clampf(y, 40.0, 680.0)),
				"mirror": mirror, "formation": formation if w.formation_drop else -1,
				"formation_drop": w.formation_drop})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
	return out


func spawn_count() -> int:
	return _schedule.size()


func progress() -> float:
	if phase != Phase.WAVES:
		return 1.0
	return clampf(time / stage.duration, 0.0, 1.0)


func tick(dt: float, enemies_alive: int) -> void:
	time += dt
	match phase:
		Phase.WAVES:
			while _cursor < _schedule.size() and _schedule[_cursor].time <= time:
				var s: Dictionary = _schedule[_cursor]
				spawn_requested.emit(s.enemy, s.pos, s.mirror, s.formation, s.formation_drop)
				_cursor += 1
			var done := _cursor >= _schedule.size()
			if (time >= stage.duration and done and enemies_alive == 0) or time >= stage.duration + 6.0:
				phase = Phase.WARNING
				_warning_left = stage.boss_warning_time
				if stage.boss:
					EventBus.boss_warning.emit(stage.boss.display_name)
		Phase.WARNING:
			_warning_left -= dt
			if _warning_left <= 0.0:
				phase = Phase.BOSS
				if stage.boss:
					boss_requested.emit(stage.boss)
