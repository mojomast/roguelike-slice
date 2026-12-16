class_name GameWorld
extends Node2D
## The fixed-step playfield orchestrator for one sector. Owns the combat
## space, bullet field, pickups, enemies and player, and advances them in a
## fixed order every 1/60 s physics tick (step() is callable from tests):
##   track scroll -> stage director -> player -> enemies -> bullets -> hits
##   -> pickups -> cleanup
## On a level track, the TrackRuntime sets the scroll speed, fires set
## pieces, and its terrain kills the player and stops player shots.
## Elites (rolled by the StageDirector) wear a gold aura and drop an Essence
## Orb that infuses its essence into the Fusion Core when collected.
## Systems never call each other directly; outcomes go out on the EventBus.

signal sector_finished(won: bool)

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://src/player/player.tscn")
## Enemies face left, toward the player; a front shield is centred on this.
const ENEMY_FACING := Vector2.LEFT
const GAME_OVER_DELAY := 1.8
const BOSS_CLEAR_DELAY := 2.6
## Like Big Core, the boss warps out if it survives this long (no bonus).
const BOSS_TIME_LIMIT := 75.0
## The boss sheds a salvage capsule every time it loses this much health.
const BOSS_SALVAGE_STEP := 0.12
## Capsules dropped ahead of the respawn point after a death.
const DEATH_SALVAGE := [Vector2(560, 300), Vector2(620, 420)]
## A bomb pickup cancels every enemy bullet and chips every on-screen enemy.
const BOMB_DAMAGE := 6.0
## A capsule is guaranteed this often, on top of enemy drops, in every region.
const SUPPLY_INTERVAL := 3.5
const SUPPLY_FIRST := 1.25
const VFX_OVERLAY_PATH := "../VfxOverlay"
## Elite telegraphs sit just inside the screen edge their elite enters from.
const ELITE_TELEGRAPH_MIN_X := 40.0
const ELITE_TELEGRAPH_MAX_X := 1240.0

var ctx := DifficultyProfileProbe.ProfileContext.new()
var combat: CombatSpace
var bullets: BulletField
var pickups: PickupField
var backdrop: ParallaxBackdrop
var enemies_root: Node2D
var spawn_root: Node2D
var player: Entity
var controller: PlayerController
var director := StageDirector.new()
## Dynamic difficulty for this run. Identity until accessibility enables it.
var difficulty := DifficultyBridge.new()
var _steady_difficulty := AccessibilityOptions.DEFAULT_STEADY_DIFFICULTY
var _daily_run := false
## TIME typing segments owned by this world; null until setup_run().
var typing: TypingDirector
## The level track being played this sector, or null.
var track: TrackRuntime
var hitstop := HitStop.new()
## Rolls brutes, elites and giants for every spawn (docs/progress/LIVE-ENEMIES.md).
var size_roller := EnemySizeRoller.new()
## Practice spawns its own targets and capsules. Neither the lesson nor
## player waiting time should change the next drone's toughness or bar slot.
var _practice := false
## scrap_handler(amount: int, reason: String) -> void. RunController banks
## the scrap a sized kill pays into the run's wallet.
var scrap_handler: Callable = Callable()
## Player-feel glue: combo, abilities, status, juice. Created with the world.
var feel: CombatFeel
var score := ScoreKeeper.new()
var stage: StageDef
var power_layout: PowerBarDef
var lives := 3
## Partial life for difficulties where one hit removes less than a full life.
## Stays at 0 on NORMAL, so a hit still goes straight to the death path.
var _life_chip := 0.0
var sector_index := 0
var sector_number := 0
## True for a Type Pew run: wave spawns become typing word carriers.
var typing_run := false
var boss: Entity
## The optional mid-boss. Defeating it does not end the sector.
var mid_boss: Entity
var running := false
var finished := false
## When valid, step() asks this instead of the stage director.
## Signature: (dt: float, enemies_alive: int) -> void. Endless mode uses it.
var step_hook: Callable = Callable()
## A boss kill must not end the sector while endless waves are running.
var hold_victory := false
## Set when the boss warps out. The run loop reads it on sector_finished:
## an earlier sector still clears, but the finale is a loss with no kill rewards.
var boss_fled := false
var tick_count := 0
var stats := {"kills": 0, "grazes": 0, "deaths": 0, "capsules": 0, "cancels": 0, "shots": 0}
var overdrive := PewOverdrive.new()
var tunnel := CampaignTunnel.new()

var _serial := 0
var _formations: Dictionary = {}
var _finish_timer := -1.0
var _finish_won := false
var _hit_vfx_tick: Dictionary = {}
var _boss_time := 0.0
var _boss_next_salvage := 1.0
var _typing_damage_serial := -1
## Picks each elite's Essence Orb; its own salt keeps every other draw intact.
var _essence_rng := SeededRng.new()
## Type Pew death-drop rolls use their own child stream, so non-typing seeds
## are byte-identical whether or not the mode exists.
var _typing_drop_rng := SeededRng.new()
## Guaranteed capsule spawns. Its own salt keeps every other draw intact.
var _supply_rng: SeededRng
var _supply_timer := 0.0
## SpawnSafety draws. Reseeded per sector so a run stays deterministic.
var _safety_rng := RandomNumberGenerator.new()
var _player_vel := Vector2.ZERO
var _prev_player := Vector2.ZERO
var _player_vel_ready := false
## Last light enemy, repeated as a filler wing when a hot gap would be empty.
var _light_enemy: EnemyDef
## One seeded pickup substituted into the next spawn this sector. 0 leaves drops alone.
var featured_pickup: StringName = &""
var featured_left := 0
## Ticked at the start of each step so a weapon swap can cool down.
var weapon_rack: WeaponRack
var _filler_groups := 0
const FILLER_MAX_GROUPS := 2
const FILLER_HP_MAX := 2.0


func _init() -> void:
	combat = CombatSpace.new()
	backdrop = ParallaxBackdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	enemies_root = Node2D.new()
	enemies_root.name = "Enemies"
	enemies_root.z_index = 10
	add_child(enemies_root)
	pickups = PickupField.new()
	pickups.name = "Pickups"
	pickups.z_index = 15
	add_child(pickups)
	spawn_root = Node2D.new()
	spawn_root.name = "Projectiles"
	add_child(spawn_root)
	bullets = BulletField.new()
	bullets.name = "Bullets"
	bullets.setup(combat)
	add_child(bullets)
	ctx.bullets = bullets
	ctx.combat = combat
	ctx.spawn_root = spawn_root
	ctx.drive_behaviors = true
	difficulty.configure(AccessibilityOptions.DEFAULT_DYNAMIC_DIFFICULTY,
		AccessibilityOptions.DEFAULT_STEADY_DIFFICULTY)
	_daily_run = bool(CliArgs.from_os().daily)
	EventBus.run_options_changed.connect(_on_run_options_changed)
	ctx.damage_handler = _on_damage
	ctx.devour_handler = _devour
	ctx.pickup_handler = _accept_pickup
	director.spawn_requested.connect(_spawn_enemy)
	director.elite_spawn_requested.connect(_spawn_elite)
	director.boss_requested.connect(_spawn_boss)
	director.mid_boss_requested.connect(_spawn_mid_boss)
	pickups.collected.connect(_on_pickup)
	EventBus.hitstop_requested.connect(hitstop.request)
	feel = CombatFeel.new()
	feel.name = "CombatFeel"
	add_child(feel)
	feel.bind(self)
	ctx.status_handler = Callable(feel, "note_weapon_hit")


func _ready() -> void:
	var overlay: VfxOverlay = get_node_or_null(VFX_OVERLAY_PATH) as VfxOverlay
	if overlay != null:
		overlay.bullet_field = bullets


## The main scene keeps CameraRig beside the world. Tests that build a bare
## world have no camera, so typing effects simply skip the render-only hook.
func camera_rig() -> CameraRig:
	var parent := get_parent()
	if parent == null:
		return null
	for child in parent.get_children():
		if child is CameraRig:
			return child as CameraRig
	return null


## Creates the player once per run; power and lives persist across sectors.
func setup_run(layout: PowerBarDef, rules: RuleSet, start_lives: int, intent_source: Variant,
		p_typing_run: bool = false, practice: bool = false) -> void:
	_practice = practice
	tunnel.abort()
	overdrive.reset()
	# Capsule and draft layers are run-scoped. Sim tests build a world without
	# going through RunController, so clear here as well as on run_started.
	WeaveMods.clear_all()
	power_layout = layout
	lives = start_lives
	_life_chip = 0.0
	typing_run = p_typing_run
	if player:
		player.queue_free()
	player = PLAYER_SCENE.instantiate()
	player.position = PlayerController.SPAWN_POINT
	add_child(player)
	move_child(player, enemies_root.get_index() + 1)
	controller = player.get_component(PlayerController)
	controller.receiver.setup(layout, rules)
	if not controller.receiver.overflow_scored.is_connected(_on_overflow_scored):
		controller.receiver.overflow_scored.connect(_on_overflow_scored)
	controller.weapons.setup(spawn_root, self)
	controller.weapons.heat_check = Callable(feel.kit, "primary_allowed")
	controller.feel = feel
	(player.get_component(Hitbox) as Hitbox).attach(combat)
	set_intent_source(intent_source)
	if typing == null:
		typing = TypingDirector.new()
		typing.name = "TypingDirector"
		add_child(typing)
	typing.setup(self)
	typing.set_typing_run(typing_run)
	_apply_accessibility()
	EventBus.lives_changed.emit(lives)


func _apply_accessibility() -> void:
	var opts := AccessibilityOptions.live
	if opts == null:
		opts = AccessibilityOptions.new()
		opts.load()
	difficulty.configure(opts.dynamic_difficulty, opts.steady_difficulty)
	_steady_difficulty = opts.steady_difficulty


func _on_run_options_changed(_pressure: int, daily: bool) -> void:
	_daily_run = daily


## Overflow capsules bank points through the same multiplier as grazes.
func _on_overflow_scored(points: int) -> void:
	if ctx.rules == null:
		return
	score.add_overflow(points, ctx.rules)


func apply_swapped_rules(rules: RuleSet) -> void:
	ctx.rules = rules
	if controller != null:
		controller.apply_rules(rules)


func _accept_pickup(id: StringName, at: Vector2) -> Node2D:
	if featured_left > 0 and featured_pickup != &"":
		id = featured_pickup
		featured_left -= 1
	return pickups.spawn(id, at)


func set_intent_source(source: Variant) -> void:
	if source is Autopilot:
		source.bar = controller.receiver.bar
		source.speed_fn = controller.speed
	controller.intent_source = source


## Starts a sector. With a track, the director plays the stage composed with
## the track's segment waves (LevelTrackDef.compose_stage).
func begin_sector(p_stage: StageDef, rules: RuleSet, rng: SeededRng, index: int, p_track: LevelTrackDef = null, p_sector := -1, campaign := false) -> void:
	tunnel.abort()
	if controller != null and controller.weapons != null:
		controller.weapons.cancel_charge(&"sector")
	remove_meta(&"typing_branch")
	track = null
	difficulty.begin_sector()
	if p_track != null and not p_track.segments.is_empty():
		track = TrackRuntime.new(p_track, p_stage.scroll_speed)
		track.segment_entered.connect(_on_segment_entered)
		track.set_piece_triggered.connect(_on_set_piece)
		p_stage = p_track.compose_stage(p_stage)
	ctx.track = track
	# Only campaign runs own these inserts. Keep the source stage immutable for
	# practice, standalone schedules, Type Pew templates and fixed daily runs.
	if campaign and not typing_run and p_stage.has_meta(&"typing_combat_segment"):
		var combat := p_stage.get_meta(&"typing_combat_segment") as TypingSegmentDef
		if TypingCombatBridge.enabled(combat):
			p_stage = p_stage.duplicate() as StageDef
			p_stage.typing_segments = p_stage.typing_segments.duplicate()
			p_stage.typing_segments.append(combat)
	stage = p_stage
	sector_number = index
	sector_index = p_sector if p_sector >= 0 else index
	ctx.rules = rules
	ctx.rng = rng
	_essence_rng = rng.child("essence")
	_typing_drop_rng = rng.child("typing_drops")
	_supply_rng = rng.child("supply_capsules")
	_supply_timer = SUPPLY_FIRST
	size_roller.begin(rng)
	_safety_rng.seed = rng.child("spawn-safety").seed_value
	_filler_groups = 0
	_light_enemy = null
	_player_vel = Vector2.ZERO
	_player_vel_ready = false
	if player != null:
		_prev_player = player.position
	ctx.scroll_speed = stage.scroll_speed
	ctx.time = 0.0
	featured_left = 0
	featured_pickup = &""
	ctx.hazards.clear()
	clear_field()
	bullets.set_serial_base(SeededRng.derive(rng.seed_value, "projectile-serials"))
	finished = false
	_finish_timer = -1.0
	boss_fled = false
	boss = null
	mid_boss = null
	controller.apply_rules(rules)
	_update_rank()
	director.spawn_interceptor = Callable(typing, "accept_wave_spawn") if typing_run and typing != null else Callable()
	director.compress_gaps = not typing_run
	director.start(stage, rng.child("director"), ctx.rank)
	_formations.clear()
	for s in StageDirector.build_schedule(stage, rng.child("director"), ctx.rank):
		if s.formation >= 0:
			var f: Dictionary = _formations.get(s.formation, {"total": 0, "killed": 0, "broken": false})
			f.total += 1
			_formations[s.formation] = f
	backdrop.setup(stage, track)
	feel.note_sector()
	if overdrive.active_ticks > 0:
		overdrive.reset()
	running = true


func clear_field() -> void:
	for e in ctx.enemies.duplicate():
		e.despawn()
	ctx.enemies.clear()
	bullets.clear()
	pickups.clear()
	if controller and controller.weapons.missiles:
		controller.weapons.missiles.clear()


func _physics_process(_delta: float) -> void:
	if running:
		step(DT)


func step(dt: float) -> void:
	if tunnel.step(self):
		tick_count += 1
		return
	if weapon_rack != null:
		weapon_rack.tick(dt)
	if hitstop.consume():
		return
	tick_count += 1
	ctx.tick = tick_count
	ctx.time += dt
	ctx.dt = dt
	feel.note_time(ctx.time)
	ctx.player_alive = controller.alive
	ctx.set_meta(&"bot_pilot", controller.intent_source is Autopilot)
	difficulty.tick(dt)
	var build_power := _refresh_heat()
	var legacy_values: Dictionary = {
		"spawn_rate": difficulty.spawn_rate() * ctx.spawn_heat,
		"enemy_hp": ctx.enemy_hp_scale,
		"bullet_speed": difficulty.bullet_speed(),
		"fire_rate": difficulty.fire_rate(),
		"damage_taken": difficulty.damage_taken(),
		"invulnerability": difficulty.invuln_scale(),
		"telegraph_scale": difficulty.telegraph_scale(),
		"telegraph_bias": difficulty.telegraph_bias(),
		"drops": difficulty.drop_bonus(),
	}
	var resolved := ResolvedDifficulty.resolve(DifficultyProfileProbe.build_inputs(
		difficulty.level, difficulty.director.enabled, _steady_difficulty,
		difficulty.director.intensity(), build_power, _daily_run))
	DifficultyProfileProbe.preserve_legacy_caps(resolved, legacy_values)
	ctx.resolved_difficulty = resolved
	ctx.bullet_speed_scale = float(resolved["bullet_speed"])
	ctx.drop_bonus_scale = float(resolved["drops"])
	ctx.enemy_hp_scale = float(resolved["enemy_hp"])
	director.spawn_rate = float(resolved["spawn_rate"])
	ctx.difficulty_id = difficulty.level
	ctx.enemy_fire_scale = float(resolved["fire_rate"])
	ctx.damage_taken_scale = float(resolved["damage_taken"])
	ctx.invuln_scale = float(resolved["invulnerability"])
	ctx.telegraph_bias = float(resolved["telegraph_bias"])
	ctx.telegraph_scale = float(resolved["telegraph_scale"])
	_update_rank()
	var was_typing := typing != null and typing.is_active()
	var typing_active := typing != null and typing.tick(dt)
	if typing_active and not was_typing:
		feel.kit.cancel_charge(&"typing")
	if track != null:
		if typing_active:
			# A typing segment holds the level track still, like a boss lock,
			# so terrain cannot scroll into the docked ship.
			ctx.scroll_speed = 0.0
		else:
			track.step(dt)
			ctx.scroll_speed = track.speed()
	if not finished and step_hook.is_valid():
		var hooked_alive := ctx.enemies.size()
		if typing != null:
			hooked_alive += typing.type_run_enemies_alive()
		step_hook.call(dt, hooked_alive)
	elif not finished and not typing_active:
		var enemies_alive := ctx.enemies.size()
		if typing != null:
			enemies_alive += typing.type_run_enemies_alive()
		director.tick(dt, enemies_alive)
		if director.compress_gaps:
			_maybe_fill_gap()
	player.tick(dt, ctx)
	if not finished and not typing_active and controller.alive and controller.last_intent.overdrive:
		overdrive.activate(FusionCore.essence_of(controller.weapons.fusion.primary))
	for e in ctx.enemies.duplicate():
		if not e.dead:
			var before: Vector2 = e.position
			e.tick(dt, ctx)
			feel.constrain_motion(e, before)
	bullets.step(dt)
	if track != null:
		_stop_shots_on_terrain()
	_resolve_player_shots()
	_resolve_player_hits()
	if overdrive.active_ticks > 0 and controller.alive and not typing_active and not finished:
		overdrive.advance(bullets, player.global_position)
	pickups.tick(dt, ctx)
	_tick_supply(dt)
	if boss and not boss.dead and not finished:
		_boss_time += dt
		if _boss_time >= BOSS_TIME_LIMIT:
			_boss_escape()
	_cull()
	score.tick(dt)
	feel.tick(dt)
	if player != null:
		if _player_vel_ready:
			_player_vel = (player.position - _prev_player) / maxf(dt, 0.0001)
		_prev_player = player.position
		_player_vel_ready = true
	if tick_count % 15 == 0:
		EventBus.stage_progress.emit(director.progress())
	if _finish_timer >= 0.0:
		_finish_timer -= dt
		if _finish_timer < 0.0:
			running = false
			sector_finished.emit(_finish_won)


## Drops a capsule from the right edge on a fixed beat so every region
## stays stocked even when the wave roster drops nothing.
func _tick_supply(dt: float) -> void:
	if _practice or finished or _supply_rng == null or player == null:
		return
	_supply_timer -= dt
	if _supply_timer > 0.0:
		return
	_supply_timer = SUPPLY_INTERVAL
	# On the ship's row and a short way ahead. A capsule parked on the right
	# edge is a lure: the soak bot flies into the boss to reach it.
	var ship := player.position
	var at := Vector2(clampf(ship.x + 420.0, 180.0, 1100.0), clampf(ship.y, 80.0, 640.0))
	var drop := pickups.spawn(&"capsule", at)
	drop.set_meta("supply", true)


func _update_rank() -> void:
	var power := controller.receiver.bar.total_levels() if controller else 0
	ctx.rank = (sector_number * 1.0 + power * 0.08) * ctx.rules.f("rank_rate")


func _refresh_heat() -> float:
	var damage := 1.0
	var rate := 1.0
	if ctx.rules != null:
		damage = ctx.rules.f("damage_mult")
		rate = ctx.rules.f("fire_rate_mult")
	var layers := 0
	var extra := 0
	var weapons: WeaponSystem = controller.weapons if controller != null else null
	if weapons != null and weapons.weave != null:
		layers = weapons.weave.order.size()
		for id in weapons.weave.order:
			extra += maxi(0, weapons.weave.stacks_of(id) - 1)
	var hot := OverkillHeat.offense(damage, rate, layers, extra)
	ctx.enemy_hp_scale = OverkillHeat.hp_scale(hot)
	ctx.spawn_heat = OverkillHeat.spawn_scale(ctx.enemy_hp_scale)
	return hot


func _scale_threat_hp(node: Node) -> void:
	var scale := ctx.enemy_hp_scale
	if node == null or scale <= 1.001:
		return
	if node is Entity:
		var health := (node as Entity).health()
		if health != null and health.max_hp > 0.0:
			health.max_hp *= scale
			health.hp = health.max_hp
	for child in node.get_children():
		if child is BossPart:
			_scale_threat_hp(child)


# --- Spawning ------------------------------------------------------------

func _spawn_elite(def: EnemyDef, at: Vector2, mirror: bool, formation_id: int, drop: bool) -> void:
	_spawn_enemy(def, at, mirror, formation_id, drop, true)


## Extra spawn for endless waves. Uses the same factory path as a stage wave.
func spawn_extra(def: EnemyDef, at: Vector2) -> void:
	if def == null or finished:
		return
	_spawn_enemy(def, at, false, -1, false, false)


func spawn_extra_boss(def: BossDef) -> void:
	if def == null or finished:
		return
	if boss != null and not boss.dead:
		return
	_spawn_boss(def)


func _spawn_enemy(def: EnemyDef, at: Vector2, mirror: bool, formation_id: int, _drop: bool,
		elite: bool = false) -> void:
	at = _fair_spawn(at)
	if _is_light_filler(def):
		_light_enemy = def
	var size: EnemySizePick = null if _practice else size_roller.pick(def, at, elite, ctx)
	if size != null:
		at.y = size.y
	var e := EnemyFactory.build(def, at, mirror, elite, size)
	_scale_threat_hp(e)
	e.formation_id = formation_id
	_add_entity(e)
	if elite:
		VFX.attach(&"elite_aura", e)
		VFX.play(&"elite_telegraph", Vector2(clampf(at.x, ELITE_TELEGRAPH_MIN_X, ELITE_TELEGRAPH_MAX_X), at.y))
		EventBus.elite_spawned.emit(at)


func _fair_spawn(at: Vector2) -> Vector2:
	if player == null:
		return at
	return SpawnGuard.place(at, ctx.bounds, player.position, _player_vel, _safety_rng)


func _is_light_filler(def: EnemyDef) -> bool:
	if def == null or def.hp > FILLER_HP_MAX:
		return false
	if def.death_spawn != null or def.death_spawn_count > 0 or def.death_pattern != null:
		return false
	return true


## One V of a light enemy when a build or peak would otherwise sit empty.
## The wing is capped per sector so a long breather-less stretch cannot flood.
func _maybe_fill_gap() -> void:
	if finished or _filler_groups >= FILLER_MAX_GROUPS or _light_enemy == null or player == null:
		return
	if director.phase != StageDirector.Phase.WAVES:
		return
	var alive := ctx.enemies.size()
	if typing != null:
		alive += typing.type_run_enemies_alive()
	if not director.pacing.wants_filler(director.time, director.spawn_clock(), director.next_spawn_time(), alive):
		return
	var spots := SpawnSafety.pick(_safety_rng, ctx.bounds, player.position, _player_vel, 2)
	if spots.is_empty():
		return
	var placed := FormationLayout.wing(spots[0], mini(spots.size(), 2), 56.0, ctx.time)
	for i in placed.size():
		var at: Vector2 = placed[i]
		if not SpawnSafety.is_safe(at, ctx.bounds, player.position, _player_vel, SpawnSafety.MIN_DIST):
			at = spots[mini(i, spots.size() - 1)]
		_spawn_enemy(_light_enemy, at, false, -1, false, false)
	_filler_groups += 1


func _spawn_boss(def: BossDef) -> void:
	boss = _build_boss(def)
	_boss_time = 0.0
	_boss_next_salvage = 1.0 - BOSS_SALVAGE_STEP
	if track != null:
		track.lock_for_boss()
		EventBus.scroll_locked.emit(true)
	EventBus.boss_spawned.emit(def.display_name)
	EventBus.boss_health_changed.emit(1.0)


## The mid-boss shares the factory, health bar and events with the real boss,
## but its death leaves the wave phase running.
func _spawn_mid_boss(def: BossDef) -> void:
	mid_boss = _build_boss(def)
	EventBus.boss_spawned.emit(def.display_name)
	EventBus.boss_health_changed.emit(1.0)


func _build_boss(def: BossDef) -> Entity:
	var e := BossFactory.build(def)
	_scale_threat_hp(e)
	_add_entity(e)
	var brain := e.get_component(BossBrain) as BossBrain
	brain.beam_hit_player.connect(_player_hit)
	return e


func _on_segment_entered(index: int) -> void:
	var seg := track.track.segments[index]
	EventBus.track_segment_entered.emit(index, seg.id, seg.display_name)
	if seg.enter_event != &"":
		EventBus.track_event.emit(seg.enter_event, index)


func _on_set_piece(index: int, piece: SetPieceDef, at: Vector2) -> void:
	if piece.enemy != null and not finished:
		var typed := typing_run and typing != null and typing.accept_wave_spawn(piece.enemy, at, false, -1, false, false)
		if not typed:
			_spawn_enemy(piece.enemy, at, false, -1, false, false)
	if piece.vfx != &"":
		VFX.play(piece.vfx, at)
	if piece.event != &"":
		EventBus.track_event.emit(piece.event, index)


func _add_entity(e: Entity) -> void:
	_serial += 1
	e.serial = _serial
	enemies_root.add_child(e)
	for hb in e.get_components(Hitbox):
		(hb as Hitbox).attach(combat)
	ctx.enemies.append(e)


# --- Damage and death ----------------------------------------------------

## Typing-mode boss words use the same damage entry point as projectiles, but
## carry a one-call pass through the boss's typing hold.
func damage_boss_typing(e: Entity, amount: float) -> void:
	if e == null or e.dead or amount <= 0.0:
		return
	var hb := e.get_node_or_null(^"CoreHitbox") as Hitbox
	if hb == null:
		hb = _first_hitbox(e)
	if hb == null:
		return
	_typing_damage_serial = e.serial
	_on_damage(hb, amount, e.global_position)
	_typing_damage_serial = -1


func damage_archetype(hb: Hitbox, event: EffectEvent, launch_plan: Dictionary = {}) -> Dictionary:
	if hb == null or event == null or not hb.is_damageable():
		return {"accepted": false, "killed": false, "contact": false,
			"damage": 0.0, "overkill": 0.0, "target_id": event.target_id if event != null else 0}
	var e := hb.entity()
	var health := e.health() if e != null else null
	if health == null or health.is_invulnerable():
		return {"accepted": false, "killed": false, "contact": false,
			"damage": 0.0, "overkill": 0.0, "target_id": event.target_id}
	var amount := event.damage * ctx.rules.f("damage_mult") * hb.damage_mult
	if overdrive.active_ticks > 0:
		amount *= 1.5
	var before := health.hp
	var at := event.payload.get("contact", hb.global_position) as Vector2
	event.payload["position"] = hb.global_position
	_on_damage(hb, amount, at)
	var killed := e.dead
	var remaining := 0.0 if killed else health.hp
	var accepted := killed or remaining < before
	if killed and before > 0.0 and event.generation == 0 and not launch_plan.is_empty() \
			and controller != null:
		controller.weapons.weave_sim.note_accepted_kill(ctx, at, launch_plan,
			maxf(0.0, amount - before))
	return {
		"accepted": accepted,
		"native_position": at,
		"killed": killed,
		"contact": accepted,
		"damage": maxf(0.0, before - remaining) if accepted else 0.0,
		"overkill": maxf(0.0, amount - before) if killed else 0.0,
		"target_id": event.target_id,
	}


func _on_damage(hb: Hitbox, amount: float, at: Vector2) -> void:
	var e := hb.entity()
	if e == null or e.dead:
		return
	var health := e.health()
	if health == null:
		return
	var brain := e.get_component(BossBrain) as BossBrain
	if brain == null and e is BossPart and e.get_parent() != null:
		brain = e.get_parent().get_component(BossBrain) as BossBrain
	if brain != null and brain.typing_hold and e.serial != _typing_damage_serial:
		return
	var killed := health.damage(amount)
	if e == boss or e == mid_boss:
		EventBus.boss_health_changed.emit(health.fraction())
		while health.fraction() <= _boss_next_salvage and _boss_next_salvage > 0.0:
			_boss_next_salvage -= BOSS_SALVAGE_STEP
			pickups.spawn(&"capsule", e.global_position + Vector2(-120, 0))
	if killed:
		_kill(e, at)
		return
	if int(_hit_vfx_tick.get(e.serial, -99)) + 3 <= tick_count:
		_hit_vfx_tick[e.serial] = tick_count
		var sprite := e.get_component(SkinnedSprite) as SkinnedSprite
		var flash_strength := float(e.def.get("hit_flash")) if e.def else 1.0
		var flash_time := 0.08
		var size_tier := EnemyFactory.size_tier(e)
		if size_tier != null:
			flash_strength = maxf(flash_strength * size_tier.flash_strength, size_tier.flash_floor)
			flash_time = size_tier.flash_time
		if sprite:
			feel.flash_sprite(sprite, flash_time, flash_strength)
		feel.juice_for_damage(amount, false)
		var hit_vfx: StringName = e.def.get("hit_vfx") if e.def else &"hit_spark"
		VFX.play(hit_vfx, at, {"rotation": PI})
		EventBus.enemy_damaged.emit(e.entity_id, at)


## Scores the death of a typing-mode word carrier through the normal kill
## facts. Carriers are presentation-only, so entity behaviours that need a
## live body (death bursts and death spawns) are the only parts of the death
## path this cannot reproduce; score, events, cancel-on-kill, formations,
## drops and elite orbs all match _kill().
func score_typing_kill(def: EnemyDef, at: Vector2, formation_id: int = -1, elite: bool = false) -> int:
	if def == null or ctx.rules == null:
		return 0
	stats.kills += 1
	difficulty.note_kill()
	var base_points := def.points
	if elite:
		base_points = int(round(float(base_points) * EnemyFactory.ELITE_POINTS_MULT))
	var pts := score.add_kill(base_points, ctx.rules)
	VFX.play(def.death_vfx, at)
	EventBus.enemy_destroyed.emit(def.id, at, pts)
	feel.note_kill(pts)
	EventBus.field_impulse.emit(at, 1.0, 160.0)
	var cancel_r := ctx.rules.f("cancel_on_kill_radius")
	if cancel_r > 0.0:
		var cancelled := bullets.cancel_in_radius(BulletField.Team.ENEMY, at, cancel_r)
		if not cancelled.is_empty():
			stats.cancels += cancelled.size()
			score.add_cancel(cancelled.size(), ctx.rules)
			EventBus.bullets_cancelled.emit(at, cancelled.size())
	if formation_id >= 0 and _formations.has(formation_id):
		var f: Dictionary = _formations[formation_id]
		f.killed += 1
		if f.killed >= f.total and not f.broken:
			pickups.spawn(&"capsule", at)
			EventBus.formation_cleared.emit(at)
	if def.drop != null:
		var drop_id := def.drop.roll(_typing_drop_rng, ctx.rules.f("capsule_drop_bonus") + ctx.drop_bonus_scale)
		if drop_id != &"":
			pickups.spawn(drop_id, at)
	if elite:
		EventBus.elite_defeated.emit(at)
		_drop_essence_orb(at)
	return pts


func _kill(e: Entity, at: Vector2) -> void:
	e.dead = true
	if controller != null and controller.alive and not finished:
		overdrive.credit(10 if EnemyFactory.is_elite(e) else 1)
	stats.kills += 1
	difficulty.note_kill()
	var pts := score.add_kill(e.points, ctx.rules)
	var death_vfx: StringName = e.def.get("death_vfx") if e.def else &"explode_small"
	var size_comp := e.get_component(EnemySize) as EnemySize
	if size_comp != null:
		_sized_death(e, size_comp, death_vfx, pts)
	else:
		VFX.play(death_vfx, e.global_position)
		EventBus.enemy_destroyed.emit(e.entity_id, e.global_position, pts)
	feel.note_kill(pts)
	EventBus.field_impulse.emit(e.global_position, 1.0 if e != boss else 4.0, 160.0 if e != boss else 520.0)
	var cancel_r := ctx.rules.f("cancel_on_kill_radius")
	if cancel_r > 0.0:
		var cancelled := bullets.cancel_in_radius(BulletField.Team.ENEMY, e.global_position, cancel_r)
		if not cancelled.is_empty():
			_award_cancel(e.global_position, cancelled)
	if e.formation_id >= 0 and _formations.has(e.formation_id):
		var f: Dictionary = _formations[e.formation_id]
		f.killed += 1
		if f.killed >= f.total and not f.broken:
			pickups.spawn(&"capsule", e.global_position)
			EventBus.formation_cleared.emit(e.global_position)
	if EnemyFactory.is_elite(e):
		EventBus.elite_defeated.emit(e.global_position)
		_drop_essence_orb(e.global_position)
	if e == boss or e == mid_boss:
		var cancelled_all := bullets.cancel_all(BulletField.Team.ENEMY)
		if not cancelled_all.is_empty():
			EventBus.ballet_cancelled.emit(cancelled_all.slice(0, 48), 0)
		EventBus.bullets_cancelled.emit(e.global_position, cancelled_all.size())
		EventBus.boss_defeated.emit(e.def.display_name if e.def else "", e.global_position)
		if e == boss:
			_finish(true, BOSS_CLEAR_DELAY)
		else:
			mid_boss = null
			director.resume_after_mid_boss()
	ctx.enemies.erase(e)
	e.despawn()


## Death of a brute, elite or giant: tier effects, scaled gore, and scrap.
func _sized_death(e: Entity, comp: EnemySize, def_vfx: StringName, pts: int) -> void:
	var t := comp.tier
	var vfx := t.death_vfx if t.death_vfx != &"" else def_vfx
	VFX.play(vfx, e.global_position)
	for i in t.death_vfx_extra:
		VFX.play(vfx, e.global_position + Vector2(0.0, float(i * 2 - 1) * 18.0 * comp.body_scale))
	if t.death_shake > 0.0:
		VFX.shake(t.death_shake)
	if t.death_hitstop > 0:
		VFX.hitstop(t.death_hitstop)
	EnemySizeFx.death_scale = comp.body_scale * t.gib_mult
	EventBus.enemy_destroyed.emit(e.entity_id, e.global_position, pts)
	EnemySizeFx.death_scale = 1.0
	var scrap := int(e.get_meta(EnemyFactory.SCRAP_META, 0))
	if scrap > 0 and scrap_handler.is_valid():
		scrap_handler.call(scrap, "size")


## An eater swallowing a smaller ally: no kill, score, drop or gore. The
## prey's formation can no longer be cleared for its capsule.
func _devour(eater: Entity, prey: Entity) -> void:
	if prey.dead:
		return
	if prey.formation_id >= 0 and _formations.has(prey.formation_id):
		_formations[prey.formation_id].broken = true
	prey.dead = true
	ctx.enemies.erase(prey)
	VFX.play(&"enemy_dissolve", prey.global_position)
	prey.despawn()


## Every elite drops an Essence Orb carrying an essence the core lacks.
func _drop_essence_orb(at: Vector2) -> void:
	var present: Array[StringName] = []
	if controller:
		present = controller.weapons.fusion.essences()
	var essence := FusionCore.choose_essence(_essence_rng, present)
	if essence == &"":
		return
	pickups.spawn(PickupField.essence_pickup_id(essence), at)
	var e := FusionLibrary.essence(essence)
	VFX.play(&"essence_drop", at, {"color": e.color if e != null else Color.WHITE})


func _boss_escape() -> void:
	var at := boss.global_position
	var cancelled := bullets.cancel_all(BulletField.Team.ENEMY)
	EventBus.bullets_cancelled.emit(at, cancelled.size())
	VFX.play(&"boss_phase", at)
	EventBus.boss_escaped.emit(boss.def.display_name if boss.def else "")
	boss.dead = true
	ctx.enemies.erase(boss)
	boss.despawn()
	# Escape is not a kill: no drops, no boss_defeated, no loot. The sector
	# still finishes as a clear. RunController turns a final-sector escape
	# into a loss so it cannot win or enter endless. Endless (hold_victory)
	# swallows the clear and keeps going, so the flag must not stick.
	boss_fled = true
	_finish(true, BOSS_CLEAR_DELAY)
	if not finished:
		boss_fled = false


func _finish(won: bool, delay: float) -> void:
	if hold_victory and won:
		return
	if finished:
		return
	finished = true
	_finish_won = won
	_finish_timer = delay


# --- Collision resolution -----------------------------------------------

func _stop_shots_on_terrain() -> void:
	var stopped := bullets.remove_where(BulletField.Team.PLAYER, track.inside_terrain)
	for i in mini(stopped.size(), 2):
		VFX.play(&"armor_spark", stopped[i], {"rotation": PI})


func _resolve_player_shots() -> void:
	var dmg_mult := ctx.rules.f("damage_mult")
	if overdrive.active_ticks > 0:
		dmg_mult *= 1.5
	for e in ctx.enemies.duplicate():
		if e.dead:
			continue
		for node in e.get_components(Hitbox):
			var hb := node as Hitbox
			if e.dead:
				break
			_absorb_front_shield(e, hb)
			var hits := bullets.take_hits(BulletField.Team.PLAYER, hb.global_position, hb.radius, hb.get_instance_id())
			for hit in hits:
				if hb.armored:
					if int(_hit_vfx_tick.get(-e.serial, -99)) + 4 <= tick_count:
						_hit_vfx_tick[-e.serial] = tick_count
						VFX.play(&"armor_spark", hit.position, {"rotation": PI})
					continue
				var cause: Dictionary = hit.get("cause", {})
				if bool(cause.get("ordinary", false)) and controller != null:
					controller.weapons.apply_weapon_damage(ctx, hb,
						hit.damage * dmg_mult * hb.damage_mult, hit.position, cause)
					controller.weapons.on_projectile_hit(hb, hit.position, hit.damage)
				elif not cause.is_empty() and controller != null:
					controller.weapons.on_archetype_projectile_hit(cause, hb, hit.position,
						ctx, overdrive.active_ticks > 0)
				else:
					_on_damage(hb, hit.damage * dmg_mult * hb.damage_mult, hit.position)
					if controller:
						controller.weapons.on_projectile_hit(hb, hit.position, hit.damage)
				if e.dead:
					break


## Removes player shots that strike an enemy's front shield. A shot is
## absorbed when its travel direction comes from inside the def's front arc;
## shots from behind, above or below are left for the normal hit path.
func _absorb_front_shield(e: Entity, hb: Hitbox) -> void:
	if not (e.def is EnemyDef):
		return
	var def := e.def as EnemyDef
	if def.front_shield_arc <= 0.0:
		return
	var pool := bullets.pools[BulletField.Team.PLAYER]
	var min_dot := cos(deg_to_rad(def.front_shield_arc * 0.5))
	var absorbed := PackedInt32Array()
	for slot in bullets.overlapping(BulletField.Team.PLAYER, hb.global_position, hb.radius):
		var vel := pool.vel[slot]
		if vel.length_squared() < 0.0001:
			continue
		var from_dir := -vel.normalized()
		if ENEMY_FACING.dot(from_dir) >= min_dot:
			absorbed.append(slot)
	if absorbed.is_empty():
		return
	absorbed.sort()
	for i in range(absorbed.size() - 1, -1, -1):
		var slot := absorbed[i]
		var at := pool.pos[slot]
		pool.remove(slot)
		VFX.play(def.front_shield_spark, at)


func _resolve_player_hits() -> void:
	if not controller.alive:
		return
	var p := player.global_position
	var hb := player.get_component(Hitbox) as Hitbox
	var pool := bullets.pools[BulletField.Team.ENEMY]
	var outer := hb.radius + GrazeTracker.GRAZE_MARGIN
	# The wider scoring ring is usually crossed several ticks before a close
	# pass. Track that second crossing separately in the same pooled byte.
	var pending := bullets.overlapping(BulletField.Team.ENEMY, p, outer)
	var grazes := bullets.graze(BulletField.Team.ENEMY, p, PlayerController.GRAZE_RADIUS)
	var fresh := PackedVector2Array()
	var near_energy := 0
	for s in pending:
		if pool.grazed[s] == 1:
			fresh.append(pool.pos[s])
			pool.grazed[s] = 2
			var gap := p.distance_to(pool.pos[s]) - hb.radius - bullets.get_def(pool.def_index[s]).radius
			if gap > 0.0:
				near_energy += 4 if gap <= 4.0 else 2
				var adapter := controller.weapons.horizontal_archetype
				if adapter != null:
					adapter.operations.record_graze({"id": pool.serial[s], "pos": pool.pos[s],
						"vel": pool.vel[s], "gap": gap, "tick": ctx.tick, "hostile": true,
						"radius": bullets.get_def(pool.def_index[s]).radius, "player_radius": hb.radius})
	if controller.is_vulnerable():
		overdrive.credit(near_energy)
	feel.note_near_misses(p, hb.radius, fresh)
	if grazes > 0:
		stats.grazes += grazes
		difficulty.note_grazes(grazes)
		score.add_graze(grazes * (2 if overdrive.active_ticks > 0 else 1), ctx.rules)
		EventBus.grazed.emit(p, stats.grazes)
		var every := ctx.rules.i("graze_cursor_every")
		if every > 0 and stats.grazes % every < grazes:
			controller.receiver.collect(1)
	if not controller.is_vulnerable():
		return
	# A successful parry removes that bullet; anything else still resolves.
	if feel.kit.resolve_parry(p) and feel.kit.last_parry.get("reflected", false):
		overdrive.credit(15 if feel.kit.last_parry.get("perfect", false) else 8)
	if overdrive.active_ticks > 0:
		var converted := overdrive.intercept(bullets, p)
		if not converted.is_empty():
			_award_cancel(p, converted)
	if track != null and track.touches_terrain(p, hb.radius):
		_player_hit(p, &"terrain")
		return
	var hits := bullets.take_hits(BulletField.Team.ENEMY, p, hb.radius, player.get_instance_id())
	if not hits.is_empty():
		var bullet_def: BulletDef = hits[0].def
		feel.note_player_bullet(bullet_def)
		_player_hit(hits[0].position, bullet_def.id, hits[0].get("velocity", Vector2.ZERO))
		return
	for hit in combat.overlap_circle(p, hb.radius + 6.0, CombatSpace.Layer.ENEMY_HURT, 8):
		var other := instance_from_id(hit.collider_id) as Hitbox
		if other and other.contact_damage and not other.entity().dead:
			_player_hit(p, other.entity().entity_id)
			return


func _player_hit(at: Vector2, cause: StringName = &"contact", velocity: Vector2 = Vector2.ZERO) -> void:
	if not controller.is_vulnerable():
		return
	if controller.hit(at):
		difficulty.note_damage()
		EventBus.shield_hit.emit(at)
		feel.note_shield_hit()
		return
	if feel.kit.try_auto_bomb(ctx.time):
		var remain := feel.kit.bombs.iframes_until() - ctx.time
		controller.health.invulnerable_time = maxf(controller.health.invulnerable_time, remain)
		_detonate_bomb(player.global_position)
		return
	# A life is one point. Below 1.0 a hit only chips it, and the ship stays
	# up until the chips reach a full life. NORMAL and HARD skip this, so the
	# death path below is the one a hit has always taken.
	var taken := ctx.damage_taken_scale
	if taken < 1.0:
		_life_chip += taken
		if _life_chip < 1.0:
			var grace := PlayerController.RESPAWN_INVULN * ctx.invuln_scale * 0.35
			controller.health.invulnerable_time = maxf(controller.health.invulnerable_time, grace)
			difficulty.note_damage()
			return
		_life_chip = 0.0
	var p := player.global_position
	stats.deaths += 1
	overdrive.reset()
	EventBus.death_spotlight.emit(at, velocity, cause)
	difficulty.note_death()
	lives -= 1
	controller.die()
	var cancelled := bullets.cancel_all(BulletField.Team.ENEMY)
	EventBus.bullets_cancelled.emit(p, cancelled.size())
	EventBus.player_died.emit(p, lives)
	feel.note_player_died()
	EventBus.lives_changed.emit(lives)
	if lives <= 0:
		controller.can_respawn = false
		_finish(false, GAME_OVER_DELAY)
		return
	for spot: Vector2 in DEATH_SALVAGE:
		pickups.spawn(&"capsule", spot)


func return_from_tunnel(result: Dictionary) -> void:
	score.score = int(result.score)
	EventBus.score_changed.emit(score.score, 0, score.multiplier(), score.chain)
	var remaining := int(result.health.current)
	while controller.shield_hp > 0 and lives + controller.shield_hp > remaining:
		controller.hit(player.global_position)
		EventBus.shield_hit.emit(player.global_position)
	if remaining < lives:
		stats.deaths += lives - remaining
		lives = remaining
		overdrive.reset()
		EventBus.lives_changed.emit(lives)
		EventBus.player_died.emit(player.global_position, lives)
	if lives == 0:
		controller.can_respawn = false
		controller.die()
		_finish(false, GAME_OVER_DELAY)
	else:
		controller.health.invulnerable_time = maxf(controller.health.invulnerable_time, RearTransition.INVULNERABILITY_GRACE_S)


func _on_pickup(id: StringName, at: Vector2) -> void:
	var essence := PickupField.essence_of(id)
	if essence != &"":
		# An orb is not a capsule: it skips the power bar and feeds the core.
		controller.weapons.infuse(essence)
		EventBus.essence_infused.emit(essence, at)
		return
	stats.capsules += 1
	controller.receiver.collect(ctx.rules.i("cursor_step"))
	if id == PickupField.BOMB_ID:
		_detonate_bomb(at)


## A collected bomb wipes the enemy bullet field (scoring the cancels like any
## other cancel) and deals BOMB_DAMAGE to every enemy on screen. Damage goes
## through the normal hit path so bosses chip down and salvage as usual.
func _award_cancel(at: Vector2, cancelled: PackedVector2Array) -> void:
	var before := score.score
	stats.cancels += cancelled.size()
	score.add_cancel(cancelled.size(), ctx.rules)
	EventBus.bullets_cancelled.emit(at, cancelled.size())
	EventBus.ballet_cancelled.emit(cancelled.slice(0, 48), score.score - before)


func _detonate_bomb(at: Vector2, damage: float = BOMB_DAMAGE) -> void:
	feel.kit.present_cancel(feel.kit.enemy_bullets(), "bomb", score.chain)
	var cancelled := bullets.cancel_all(BulletField.Team.ENEMY)
	if not cancelled.is_empty():
		_award_cancel(at, cancelled)
	for e in ctx.enemies.duplicate():
		if e.dead or not ctx.on_screen(e.global_position):
			continue
		var hb := _first_hitbox(e)
		if hb != null:
			_on_damage(hb, damage, e.global_position)


func _first_hitbox(e: Entity) -> Hitbox:
	var fallback: Hitbox = null
	for node in e.get_components(Hitbox):
		var hb := node as Hitbox
		if hb.is_damageable():
			return hb
		if fallback == null:
			fallback = hb
	return fallback


func _cull() -> void:
	for e: Entity in ctx.enemies.duplicate():
		var pos: Vector2 = e.global_position
		var pad := float(e.get_meta(EnemyFactory.CULL_PAD_META, 0.0))
		if pos.x < -140.0 - pad or pos.y < -200.0 - pad or pos.y > 920.0 + pad or pos.x > 1700.0 + pad:
			if e.formation_id >= 0 and _formations.has(e.formation_id):
				_formations[e.formation_id].broken = true
			ctx.enemies.erase(e)
			e.despawn()


func _exit_tree() -> void:
	running = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and combat:
		bullets.dispose()
		combat.dispose()
