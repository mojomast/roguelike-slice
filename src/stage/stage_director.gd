class_name StageDirector
extends RefCounted
## Plays a StageDef: spawns waves on schedule, then warns and spawns the
## boss. Each sector remixes the timeline from a seeded RNG: small timing
## jitter, vertical mirroring and extra members as rank rises.

signal spawn_requested(enemy: EnemyDef, at: Vector2, mirror: bool, formation_id: int, formation_drop: bool)
## Same as spawn_requested, for entries that rolled elite (see build_schedule).
## A separate signal keeps spawn_requested's shape stable for its listeners.
signal elite_spawn_requested(enemy: EnemyDef, at: Vector2, mirror: bool, formation_id: int, formation_drop: bool)
signal boss_requested(boss: BossDef)
## Fires once, mid-WAVES, when the stage's optional mid-boss is due. The
## stage keeps running afterwards, unlike the end-of-stage boss request.
signal mid_boss_requested(boss: BossDef)

enum Phase { WAVES, WARNING, BOSS }

const RIGHT_SPAWN_X := 1340.0
const LEFT_SPAWN_X := -80.0
const Y_SPAN := 600.0
const Y_OFFSET := 60.0
const MIN_Y := 40.0
const MAX_Y := 680.0
const PINCER_TELEGRAPH_LEAD := 0.8
const PINCER_TELEGRAPH_X := 48.0
const PINCER_TELEGRAPH_VFX := &"pincer_telegraph"
const PINCER_MIN_RIGHT_SPEED := 160.0
const MIN_SNAKE_PERIOD := 0.05
const V_DEPTH_RATIO := 0.8
## Elite chance is ELITE_BASE_CHANCE * rank, capped so high-rank sectors
## never turn into an all-elite slog. Rank 0 spawns none.
const ELITE_BASE_CHANCE := 0.04
const ELITE_CHANCE_CAP := 0.12

var stage: StageDef
## Optional spawn hook owned by GameWorld. It receives
## (enemy, at, mirror, formation_id, formation_drop, elite) and returns true
## when it consumed the spawn (Type Pew turns it into a word carrier).
var spawn_interceptor := Callable()
var time := 0.0
## Wave cursor clock. 1 keeps spawn times identical to `time`.
var spawn_rate := 1.0
var phase := Phase.WAVES
var _spawn_time := 0.0
var _schedule: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _cursor := 0
var _telegraph_cursor := 0
var _warning_left := 0.0
var _formation_seq := 0
var _mid_boss_fired := false
## One extra enemy a variety run mixes into the wave phase. Null in classic play.
var bonus_enemy: EnemyDef
var bonus_at := 8.0
var _bonus_fired := false
var _extra_mid_boss_schedule: Array[Dictionary] = []
var _extra_mid_boss_cursor := 0
## IntensityCurve lead. GameWorld turns this off for a typing run.
var compress_gaps := true
var pacing := SectorPacing.new()
## Seconds catch_up has pushed _spawn_time ahead of the wall. Repaid once
## the pulled squad has spawned, so the lead does not shift every later wave.
var _borrowed := 0.0


func start(p_stage: StageDef, rng: SeededRng, rank: float) -> void:
	stage = p_stage
	time = 0.0
	_spawn_time = 0.0
	_borrowed = 0.0
	spawn_rate = 1.0
	phase = Phase.WAVES
	_bonus_fired = false
	_cursor = 0
	_telegraph_cursor = 0
	_mid_boss_fired = false
	_extra_mid_boss_cursor = 0
	_extra_mid_boss_schedule.clear()
	var extra_count := mini(stage.extra_mid_bosses.size(), stage.extra_mid_boss_times.size())
	for i in extra_count:
		var extra_boss := stage.extra_mid_bosses[i]
		if extra_boss == null:
			continue
		_extra_mid_boss_schedule.append({
			"boss": extra_boss,
			"time": stage.extra_mid_boss_times[i],
			"index": i,
		})
	_extra_mid_boss_schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if is_equal_approx(float(a.time), float(b.time)):
			return int(a.index) < int(b.index)
		return float(a.time) < float(b.time))
	_telegraphs.clear()
	var pace_rng := RandomNumberGenerator.new()
	pace_rng.seed = rng.child("pacing").seed_value
	pacing.begin(stage.duration, clampf(rank, 0.0, 1.0), pace_rng)
	_schedule = build_schedule(stage, rng, rank)
	for s in _schedule:
		if bool(s.get("telegraph", false)):
			_telegraphs.append({
				"time": float(s.get("telegraph_time", s.time)),
				"pos": s.get("telegraph_pos", s.pos),
				"rotation": float(s.get("telegraph_rotation", 0.0)),
			})
	_telegraphs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)


## Per-spawn elite probability for a rank. Never negative, never above the cap.
static func elite_chance_for_rank(rank: float) -> float:
	return clampf(ELITE_BASE_CHANCE * rank, 0.0, ELITE_CHANCE_CAP)


## Expands waves into individual timed spawns. Pure, so tests can check
## that the same seed always gives the same sector.
static func build_schedule(p_stage: StageDef, rng: SeededRng, rank: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var formation := 0
	## A child RNG keeps elite rolls from shifting the parent's jitter and
	## mirror draws, so schedules without elites stay byte-identical.
	var elite_rng := rng.child("elite")
	var elite_chance := elite_chance_for_rank(rank)
	for w in p_stage.waves:
		if w.enemy == null:
			continue
		formation += 1
		var jitter := (rng.randf() - 0.5) * 0.8
		var mirror := w.mirrorable and rng.chance(0.5)
		var extra := int(floor(rank * 0.75)) if w.count > 1 else 0
		var n := w.count + extra
		var base_y := 1.0 - w.y if mirror else w.y
		var snake_enemy := w.enemy
		var rear_enemy := w.enemy
		if w.formation == WaveDef.Formation.SNAKE:
			snake_enemy = _snake_enemy(w.enemy, w)
		elif w.formation == WaveDef.Formation.PINCER:
			rear_enemy = _rear_enemy(w.enemy)
		var rear_count := int(floor(float(n) * 0.5))
		for k in n:
			var y := base_y * Y_SPAN + Y_OFFSET
			var x := RIGHT_SPAWN_X
			var t := w.time + jitter
			var enemy := w.enemy
			var rear_spawn := false
			var telegraph := false
			match w.formation:
				WaveDef.Formation.LINE:
					t += k * w.interval
					var line := FormationLayout.line_delta(k, n, 0.0)
					x += line.x
					y += line.y
				WaveDef.Formation.COLUMN:
					y += FormationLayout.column_offset(k, n, w.spacing)
				WaveDef.Formation.V:
					var wing := FormationLayout.vee_offset(k, n, w.spacing, V_DEPTH_RATIO)
					y += wing.y
					x += wing.x
				WaveDef.Formation.STAGGER:
					t += k * w.interval
					y += (w.spacing if k % 2 == 0 else -w.spacing) * (-1.0 if mirror else 1.0)
				WaveDef.Formation.SNAKE:
					t += k * w.interval
					enemy = snake_enemy
					var snake := FormationLayout.line_delta(k, n, 0.0)
					x += snake.x
					y += snake.y
				WaveDef.Formation.PINCER:
					rear_spawn = k < rear_count
					var lane := k if rear_spawn else k - rear_count
					t += lane * w.interval
					if rear_spawn:
						x = LEFT_SPAWN_X
						enemy = rear_enemy
						telegraph = k == 0
			var spawn_time := maxf(0.0, t)
			var pos := Vector2(x, clampf(y, MIN_Y, MAX_Y))
			var entry := {"time": spawn_time, "enemy": enemy, "pos": pos,
				"mirror": mirror, "formation": formation if w.formation_drop else -1,
				"formation_drop": w.formation_drop, "squad": formation}
			if w.formation == WaveDef.Formation.PINCER:
				entry["rear"] = rear_spawn
				entry["telegraph"] = telegraph
			if telegraph:
				entry["telegraph_time"] = maxf(0.0, spawn_time - PINCER_TELEGRAPH_LEAD)
				entry["telegraph_pos"] = Vector2(PINCER_TELEGRAPH_X, pos.y)
				entry["telegraph_rotation"] = 0.0
			if elite_rng.chance(elite_chance):
				entry["elite"] = true
			out.append(entry)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
	return out


## Snake squads share one sinusoidal path. The delayed spawn times phase the
## members along it, so each follower occupies the leader's earlier position.
static func _snake_enemy(enemy: EnemyDef, w: WaveDef) -> EnemyDef:
	var copy := enemy.duplicate() as EnemyDef
	var move := MoveDef.new()
	if enemy.move:
		move = enemy.move.duplicate() as MoveDef
	move.kind = MoveDef.Kind.SINE
	move.amplitude = w.snake_amplitude
	move.frequency = 1.0 / maxf(w.snake_period, MIN_SNAKE_PERIOD)
	copy.move = move
	return copy


## Rear pincer members enter from the left, so their formation movement runs
## rightwards regardless of the enemy's usual right-to-left entrance.
static func _rear_enemy(enemy: EnemyDef) -> EnemyDef:
	var copy := enemy.duplicate() as EnemyDef
	var move := MoveDef.new()
	if enemy.move:
		move = enemy.move.duplicate() as MoveDef
	move.kind = MoveDef.Kind.LINEAR
	move.velocity = Vector2(maxf(absf(move.velocity.x), PINCER_MIN_RIGHT_SPEED), move.velocity.y)
	copy.move = move
	copy.flip = false
	return copy


func spawn_count() -> int:
	return _schedule.size()


func spawn_clock() -> float:
	return _spawn_time


func next_spawn_time() -> float:
	if _cursor >= _schedule.size():
		return stage.duration if stage != null else time
	return float(_schedule[_cursor].time)


func progress() -> float:
	if phase != Phase.WAVES:
		return 1.0
	return clampf(time / stage.duration, 0.0, 1.0)


func tick(dt: float, enemies_alive: int) -> void:
	time += dt
	_spawn_time += dt * maxf(spawn_rate, 0.0)
	match phase:
		Phase.WAVES:
			if bonus_enemy != null and not _bonus_fired and time >= bonus_at:
				_bonus_fired = true
				spawn_requested.emit(bonus_enemy, Vector2(RIGHT_SPAWN_X, 360.0), false, -1, false)
			if compress_gaps:
				var extra := pacing.catch_up(time, _spawn_time, next_spawn_time(), enemies_alive)
				_spawn_time += extra
				_borrowed += extra
			if not _mid_boss_fired and stage.mid_boss != null and time >= stage.mid_boss_time:
				_mid_boss_fired = true
				mid_boss_requested.emit(stage.mid_boss)
			while _extra_mid_boss_cursor < _extra_mid_boss_schedule.size():
				var extra: Dictionary = _extra_mid_boss_schedule[_extra_mid_boss_cursor]
				if time < float(extra.time):
					break
				_extra_mid_boss_cursor += 1
				mid_boss_requested.emit(extra.boss as BossDef)
			while _telegraph_cursor < _telegraphs.size() and _telegraphs[_telegraph_cursor].time <= time:
				var telegraph: Dictionary = _telegraphs[_telegraph_cursor]
				EventBus.vfx_requested.emit(PINCER_TELEGRAPH_VFX, telegraph.pos, telegraph.rotation)
				_telegraph_cursor += 1
			var spawned_squad := -2
			while _cursor < _schedule.size() and _schedule[_cursor].time <= _spawn_time:
				var s: Dictionary = _schedule[_cursor]
				var elite := bool(s.get("elite", false))
				var consumed := false
				if spawn_interceptor.is_valid():
					consumed = bool(spawn_interceptor.call(s.enemy, s.pos, s.mirror, s.formation, s.formation_drop, elite))
				if not consumed:
					if elite:
						elite_spawn_requested.emit(s.enemy, s.pos, s.mirror, s.formation, s.formation_drop)
					else:
						spawn_requested.emit(s.enemy, s.pos, s.mirror, s.formation, s.formation_drop)
				spawned_squad = int(s.get("squad", -1))
				_cursor += 1
			if compress_gaps and _borrowed > 0.0 and spawned_squad != -2:
				var next_squad := -3
				if _cursor < _schedule.size():
					next_squad = int(_schedule[_cursor].get("squad", -1))
				if next_squad != spawned_squad:
					_spawn_time = maxf(0.0, _spawn_time - _borrowed)
					_borrowed = 0.0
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
