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
const MAX_BOSS_ARRIVAL_GAP := 4.0
const LIVE_FILLER_MAX_HP := 2.0
const LIVE_TEMPLATE_WINDOW := 16.0
const LIVE_TEMPLATE_VARIANTS := 3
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
## Deterministic fallback pool for composed post-mid-boss regions. Runtime
## dispatch is wall-clock gap-driven, independent of the authored spawn clock.
var _live_pool: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _cursor := 0
var _live_cursor := 0
var _last_spawn_wall := 0.0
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
	_live_cursor = 0
	_last_spawn_wall = 0.0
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
	_live_pool = build_live_pool(stage, rng.child("live-cadence"), rank)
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


static func is_live_enemy_candidate(enemy: EnemyDef) -> bool:
	return enemy != null \
		and enemy.hp <= LIVE_FILLER_MAX_HP \
		and enemy.death_pattern == null \
		and enemy.death_spawn == null \
		and enemy.death_spawn_count == 0 \
		and enemy.spawn_id == &"" \
		and enemy.scene == null


static func is_live_wave_candidate(wave: WaveDef) -> bool:
	return wave != null \
		and is_live_enemy_candidate(wave.enemy) \
		and wave.formation != WaveDef.Formation.SNAKE \
		and wave.formation != WaveDef.Formation.PINCER


static func _append_unique_live_templates(
		out: Array[WaveDef], seen: Dictionary, candidates: Array[WaveDef]) -> void:
	for wave in candidates:
		if out.size() >= LIVE_TEMPLATE_VARIANTS:
			return
		var id := String(wave.enemy.id)
		if seen.has(id):
			continue
		seen[id] = true
		out.append(wave)


## Track composition can make a stage much longer without adding waves. Build
## a deterministic pool from early post-mid-boss squads; tick() dispatches one
## only when the combined authored/fallback stream develops a real wall-clock
## gap. DDA and player difficulty may still move authored waves independently.
static func build_live_pool(p_stage: StageDef, rng: SeededRng, rank: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gap := p_stage.max_live_wave_gap
	if gap <= 0.0:
		return out
	var markers: Array[float] = []
	if p_stage.mid_boss != null:
		markers.append(p_stage.mid_boss_time)
	var extra_count := mini(p_stage.extra_mid_bosses.size(), p_stage.extra_mid_boss_times.size())
	for i in extra_count:
		if p_stage.extra_mid_bosses[i] != null:
			markers.append(p_stage.extra_mid_boss_times[i])
	if markers.is_empty():
		return out
	markers.sort()
	var start := markers[0]
	if p_stage.duration <= start:
		return out
	var post_mid: Array[WaveDef] = []
	var pre_mid: Array[WaveDef] = []
	for wave in p_stage.waves:
		if not is_live_wave_candidate(wave):
			continue
		if wave.time > start and wave.time <= minf(p_stage.duration, start + LIVE_TEMPLATE_WINDOW):
			post_mid.append(wave)
		elif wave.time <= start:
			pre_mid.append(wave)
	post_mid.sort_custom(func(a: WaveDef, b: WaveDef) -> bool: return a.time < b.time)
	pre_mid.sort_custom(func(a: WaveDef, b: WaveDef) -> bool: return a.time > b.time)
	var templates: Array[WaveDef] = []
	var seen: Dictionary = {}
	_append_unique_live_templates(templates, seen, post_mid)
	_append_unique_live_templates(templates, seen, pre_mid)
	if templates.is_empty():
		## Synthetic/unshipped stages may intentionally contain only compound
		## enemies. Leave their authored schedule untouched rather than crashing
		## or turning a dangerous enemy into a fallback.
		return out
	var filler_waves: Array[WaveDef] = []
	var count := ceili((p_stage.duration - start) / gap) + 2
	for index in count:
		filler_waves.append(_live_fill_wave(templates, index, float(index) * 0.001))
	var filler_stage := StageDef.new()
	filler_stage.waves = filler_waves
	out = build_schedule(filler_stage, rng, rank)
	for entry in out:
		entry["time"] = 0.0
		entry["formation"] = -1
		entry["formation_drop"] = false
		entry["squad"] = -1
	return out


static func _live_fill_wave(templates: Array[WaveDef], index: int, at: float) -> WaveDef:
	var pool_size := mini(templates.size(), LIVE_TEMPLATE_VARIANTS)
	var wave := templates[index % pool_size].duplicate() as WaveDef
	wave.time = at
	wave.count = 1
	wave.formation = WaveDef.Formation.LINE
	wave.formation_drop = false
	return wave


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


## A mid-boss may die at any point between two ordinary encounters. Pull only
## the next authored and wall-clock squads close enough to make the return
## immediate; the authored-clock lead is repaid after that squad.
func resume_after_mid_boss(max_delay: float = 3.0) -> void:
	if phase != Phase.WAVES:
		return
	var delay := maxf(max_delay, 0.0)
	if _cursor >= _schedule.size():
		return
	var advance := next_spawn_time() - _spawn_time - delay
	if advance <= 0.0:
		return
	_spawn_time += advance
	_borrowed += advance


func _repay_pacing_lead() -> void:
	if _borrowed <= 0.0:
		return
	_spawn_time = maxf(0.0, _spawn_time - _borrowed)
	_borrowed = 0.0


func _dispatch_spawn(entry: Dictionary) -> void:
	var elite := bool(entry.get("elite", false))
	var consumed := false
	if spawn_interceptor.is_valid():
		consumed = bool(spawn_interceptor.call(entry.enemy, entry.pos, entry.mirror,
			entry.formation, entry.formation_drop, elite))
	if not consumed:
		if elite:
			elite_spawn_requested.emit(entry.enemy, entry.pos, entry.mirror,
				entry.formation, entry.formation_drop)
		else:
			spawn_requested.emit(entry.enemy, entry.pos, entry.mirror,
				entry.formation, entry.formation_drop)
	_last_spawn_wall = time


func _live_fallback_due() -> bool:
	if stage.max_live_wave_gap <= 0.0 or _live_cursor >= _live_pool.size():
		return false
	if not _mid_boss_fired and _extra_mid_boss_cursor == 0:
		return false
	if time - _last_spawn_wall >= stage.max_live_wave_gap:
		return true
	## At the boundary, account for the warning before boss_requested. This
	## final check happens after authored dispatch, so a dense tail wins and
	## no fallback double-populates it.
	return time >= stage.duration \
		and stage.duration + stage.boss_warning_time - _last_spawn_wall > MAX_BOSS_ARRIVAL_GAP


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
			## Repaying a pulled wave can create a larger visible hole after it.
			## Once a mid-boss has introduced the live cadence, keep its authored
			## spacing instead of borrowing from the next encounter.
			var post_mid_boss := _mid_boss_fired or _extra_mid_boss_cursor > 0
			if compress_gaps and not post_mid_boss:
				var extra := pacing.catch_up(time, _spawn_time, next_spawn_time(), enemies_alive)
				_spawn_time += extra
				_borrowed += extra
			if not _mid_boss_fired and stage.mid_boss != null and time >= stage.mid_boss_time:
				_mid_boss_fired = true
				_repay_pacing_lead()
				_last_spawn_wall = time
				mid_boss_requested.emit(stage.mid_boss)
			while _extra_mid_boss_cursor < _extra_mid_boss_schedule.size():
				var extra: Dictionary = _extra_mid_boss_schedule[_extra_mid_boss_cursor]
				if time < float(extra.time):
					break
				if not _mid_boss_fired and _extra_mid_boss_cursor == 0:
					_repay_pacing_lead()
				_extra_mid_boss_cursor += 1
				mid_boss_requested.emit(extra.boss as BossDef)
			while _telegraph_cursor < _telegraphs.size() and _telegraphs[_telegraph_cursor].time <= time:
				var telegraph: Dictionary = _telegraphs[_telegraph_cursor]
				EventBus.vfx_requested.emit(PINCER_TELEGRAPH_VFX, telegraph.pos, telegraph.rotation)
				_telegraph_cursor += 1
			var spawned_squad := -2
			while _cursor < _schedule.size() and _schedule[_cursor].time <= _spawn_time:
				var s: Dictionary = _schedule[_cursor]
				_dispatch_spawn(s)
				spawned_squad = int(s.get("squad", -1))
				_cursor += 1
			if compress_gaps and _borrowed > 0.0 and spawned_squad != -2:
				var next_squad := -3
				if _cursor < _schedule.size():
					next_squad = int(_schedule[_cursor].get("squad", -1))
				if next_squad != spawned_squad:
					_spawn_time = maxf(0.0, _spawn_time - _borrowed)
					_borrowed = 0.0
			if _live_fallback_due():
				_dispatch_spawn(_live_pool[_live_cursor])
				_live_cursor += 1
			var live_tail := stage.max_live_wave_gap > 0.0
			var done := true if live_tail else _cursor >= _schedule.size()
			## A live tail intentionally reaches the warning boundary, so it must
			## not invoke the legacy six-second field drain. The warning can
			## overlap its last light enemy; stages without a live cadence retain
			## the original clear-or-timeout behavior.
			if (time >= stage.duration and done and (enemies_alive == 0 or live_tail)) \
					or time >= stage.duration + 6.0:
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
