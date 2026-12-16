class_name GoreSystem
extends Node2D
## Core blood VFX for the blood level. Listens to the existing EventBus damage
## and death events and feeds a GoreParticles store. Purely visual: no gameplay,
## collision, timing or gameplay-RNG changes.
##
## GORE GATE (shared by every gore ticket):
##   active() == Settings.instance().gore_intensity > 0
##               AND the active level's VfxTintProfile.color_roles has &"blood".
##   scale()  == 0.0 off, 0.25 low, 0.6 medium, 1.0 high (default).
## Only level_3's tint carries the blood role, so levels 1 and 2 never bleed.

const BLOOD_ROLE := &"blood"
const BLOOD_DARK_ROLE := &"blood_dark"

## Intensity index -> count multiplier. Keep in sync with Settings.GORE_MAX.
const SCALES: Array[float] = [0.0, 0.25, 0.6, 1.0]

const BLOOD_BASE := Color(0.58, 0.045, 0.055, 1.0)
const BLOOD_DARK_BASE := Color(0.3, 0.02, 0.025, 1.0)

const HIT_DROPLETS := 24
const HIT_SPEED := Vector2(90.0, 320.0)
const HIT_LIFE := Vector2(0.35, 0.8)
const HIT_SIZE := Vector2(4.0, 9.0)
const HIT_SPREAD := 1.7

const DEATH_DROPLETS := 70
const DEATH_SPEED := Vector2(120.0, 460.0)
const DEATH_LIFE := Vector2(0.6, 1.5)
const DEATH_SIZE := Vector2(5.0, 14.0)
const DEATH_GIB_MIN := 6
const DEATH_GIB_MAX := 12
## Cap on the size multiplier a sized enemy's death can apply to gore.
const MAX_DEATH_SCALE := 3.2

const PLAYER_DROPLETS := 30
const PLAYER_SPEED := Vector2(60.0, 250.0)
const PLAYER_LIFE := Vector2(0.4, 1.0)
const PLAYER_SIZE := Vector2(4.0, 10.0)

## GORE-5 boss eruption. A defeat fires BOSS_BURST_WAVES bursts one
## BOSS_BURST_STEP apart (~1 s total at full intensity).
const BOSS_BURST_WAVES := 5
const BOSS_BURST_STEP := 0.2
const BOSS_DROPLETS := 260
const BOSS_GIB_PER_WAVE := 12
const BOSS_SPEED := Vector2(180.0, 720.0)
const BOSS_LIFE := Vector2(0.8, 2.2)
const BOSS_SIZE := Vector2(6.0, 20.0)
const BOSS_DECALS := 6
const BOSS_DECAL_SPREAD := Vector2(60.0, 20.0)
const BOSS_PHASE_DROPLETS := 180
const BOSS_PHASE_GIB := 6
## Screen-centre-right fallback when no boss position has been seen yet.
const BOSS_FALLBACK_X := 0.72
const FALLBACK_VIEW := Vector2(1280.0, 720.0)

static var _instance: GoreSystem

var particles: GoreParticles

var _rng := RandomNumberGenerator.new()

var _boss_wave_origin := Vector2.ZERO
var _boss_wave_count := 0
var _boss_next_wave := 0
var _boss_wave_timer := 0.0
var _last_boss_position := Vector2.ZERO
var _boss_position_known := false


func _ready() -> void:
	z_index = 24
	_rng.seed = 0x60B100D
	particles = GoreParticles.new()
	particles.name = "GoreParticles"
	add_child(particles)
	_instance = self
	# GORE-2/GORE-3 layers: each gates itself on GoreSystem.active()/scale().
	var decals := GoreDecals.new()
	decals.name = "GoreDecals"
	add_child(decals)
	var drips := GoreDrips.new()
	drips.name = "GoreDrips"
	add_child(drips)
	var vignette := GoreVignette.new()
	vignette.name = "GoreVignette"
	add_child(vignette)
	var fluid := GoreFluid.new()
	fluid.name = "GoreFluid"
	add_child(fluid)
	var pulse := HeartbeatPulse.new()
	pulse.name = "HeartbeatPulse"
	add_child(pulse)
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.shield_hit.connect(_on_shield_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_changed.connect(_on_level_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)


func _process(delta: float) -> void:
	advance(minf(delta, 0.1))


func _exit_tree() -> void:
	_disconnect_if_connected(EventBus.enemy_damaged, _on_enemy_damaged)
	_disconnect_if_connected(EventBus.enemy_destroyed, _on_enemy_destroyed)
	_disconnect_if_connected(EventBus.shield_hit, _on_shield_hit)
	_disconnect_if_connected(EventBus.player_died, _on_player_died)
	_disconnect_if_connected(EventBus.level_changed, _on_level_changed)
	_disconnect_if_connected(EventBus.boss_defeated, _on_boss_defeated)
	_disconnect_if_connected(EventBus.boss_phase_changed, _on_boss_phase_changed)
	if _instance == self:
		_instance = null


func _disconnect_if_connected(signal_obj: Signal, callable: Callable) -> void:
	if signal_obj.is_connected(callable):
		signal_obj.disconnect(callable)


## Advances the staggered boss eruption. Called from _process; exposed so
## contract tests can step the burst without waiting on wall time.
func advance(dt: float) -> void:
	if _boss_next_wave >= _boss_wave_count or dt <= 0.0:
		return
	_boss_wave_timer -= dt
	while _boss_next_wave < _boss_wave_count and _boss_wave_timer <= 0.0:
		_spawn_boss_wave(_boss_next_wave)
		_boss_next_wave += 1
		_boss_wave_timer += BOSS_BURST_STEP


## The live GoreSystem node, or null when none has been added to the tree.
static func instance() -> GoreSystem:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	return null


## Shared gore gate. True only when the setting is on and the active level's
## tint (or the synced VfxBus tint) carries the &"blood" role.
static func active() -> bool:
	if Settings.instance().gore_intensity <= 0:
		return false
	return active_tint() != null


## Count multiplier for every gore ticket. Zero while the gate is closed.
static func scale() -> float:
	if not active():
		return 0.0
	var level := clampi(Settings.instance().gore_intensity, 0, SCALES.size() - 1)
	return SCALES[level]


static func steady_presentation() -> bool:
	return Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()


static func active_tint() -> VfxTintProfile:
	var level := LevelLibrary.current()
	if level != null and _has_blood(level.vfx_tint):
		return level.vfx_tint
	if _has_blood(VfxBus.tint):
		return VfxBus.tint
	return null


static func stats() -> Dictionary:
	var gore := instance()
	if gore == null or gore.particles == null:
		return {
			"available": false,
			"particles": 0,
			"gibs": 0,
			"particle_budget": 0,
			"gib_budget": 0,
		}
	return {
		"available": true,
		"particles": gore.particles.live_particles(),
		"gibs": gore.particles.live_gibs(),
		"particle_budget": gore.particles.particle_budget(),
		"gib_budget": gore.particles.gib_budget(),
	}


static func _has_blood(tint: VfxTintProfile) -> bool:
	if tint == null:
		return false
	return tint.color_roles.has(BLOOD_ROLE) or tint.color_roles.has(String(BLOOD_ROLE))


func _on_enemy_damaged(_enemy_id: StringName, position: Vector2) -> void:
	if not active() or particles == null:
		return
	# Remember the latest hit position as a stand-in for the boss location so a
	# phase change can spurt at the boss even without a defeat event.
	_last_boss_position = position
	_boss_position_known = true
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(HIT_DROPLETS), _color(BLOOD_ROLE, BLOOD_BASE),
		HIT_SPEED, HIT_LIFE, HIT_SIZE, HIT_SPREAD)


func _on_enemy_destroyed(_enemy_id: StringName, position: Vector2, _points: int) -> void:
	if not active() or particles == null:
		return
	# Brutes and giants publish a scale (EnemySizeFx): droplets and chunks grow
	# and fly wider with it, and the chunk count rises on top. 1.0 is the old burst.
	var big := clampf(EnemySizeFx.death_scale, 1.0, MAX_DEATH_SCALE)
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(int(round(DEATH_DROPLETS * big))),
		_color(BLOOD_ROLE, BLOOD_BASE), DEATH_SPEED * sqrt(big), DEATH_LIFE, DEATH_SIZE * big, TAU)
	var base_gibs := _rng.randi_range(DEATH_GIB_MIN, DEATH_GIB_MAX)
	particles.spawn_gibs(position, _scaled(int(round(base_gibs * big))),
		_color(BLOOD_DARK_ROLE, BLOOD_DARK_BASE), GoreParticles.GIB_SPEED * sqrt(big),
		GoreParticles.GIB_LIFE, GoreParticles.GIB_SIZE * big)


func _on_shield_hit(position: Vector2) -> void:
	_spawn_player_burst(position)


func _on_player_died(position: Vector2, _lives_left: int) -> void:
	_spawn_player_burst(position)


func _spawn_player_burst(position: Vector2) -> void:
	if not active() or particles == null:
		return
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(PLAYER_DROPLETS), _color(BLOOD_ROLE, BLOOD_BASE),
		PLAYER_SPEED, PLAYER_LIFE, PLAYER_SIZE, TAU)


func _on_boss_defeated(_boss_name: String, position: Vector2) -> void:
	if not active() or particles == null:
		return
	_last_boss_position = position
	_boss_position_known = true
	_boss_wave_origin = position
	_boss_wave_count = BOSS_BURST_WAVES
	_boss_next_wave = 0
	_boss_wave_timer = 0.0
	_spawn_boss_wave(_boss_next_wave)
	_boss_next_wave += 1
	_boss_wave_timer = BOSS_BURST_STEP


func _on_boss_phase_changed(_phase_index: int) -> void:
	if not active() or particles == null:
		return
	var at := _boss_position()
	particles.spawn_blood(at, Vector2.UP, _scaled(BOSS_PHASE_DROPLETS),
		_color(BLOOD_ROLE, BLOOD_BASE), BOSS_SPEED, BOSS_LIFE, BOSS_SIZE, TAU)
	particles.spawn_gibs(at, _scaled(BOSS_PHASE_GIB),
		_color(BLOOD_DARK_ROLE, BLOOD_DARK_BASE))


func _spawn_boss_wave(wave_index: int) -> void:
	if not active() or particles == null:
		return
	particles.spawn_blood(_boss_wave_origin, Vector2.UP, _scaled(BOSS_DROPLETS),
		_color(BLOOD_ROLE, BLOOD_BASE), BOSS_SPEED, BOSS_LIFE, BOSS_SIZE, TAU)
	particles.spawn_gibs(_boss_wave_origin, _scaled(BOSS_GIB_PER_WAVE),
		_color(BLOOD_DARK_ROLE, BLOOD_DARK_BASE))
	if wave_index != 0:
		return
	var decals := get_node_or_null("GoreDecals") as GoreDecals
	if decals == null:
		return
	var count := _scaled(BOSS_DECALS)
	for i in count:
		var offset := Vector2(
			_rng.randf_range(-BOSS_DECAL_SPREAD.x, BOSS_DECAL_SPREAD.x),
			_rng.randf_range(-BOSS_DECAL_SPREAD.y, BOSS_DECAL_SPREAD.y))
		decals.spawn_decal(_boss_wave_origin + offset)


func _boss_position() -> Vector2:
	if _boss_position_known:
		return _last_boss_position
	var view := FALLBACK_VIEW
	if is_inside_tree() and get_viewport() != null:
		view = get_viewport().get_visible_rect().size
	return Vector2(view.x * BOSS_FALLBACK_X, view.y * 0.5)


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	_boss_wave_count = 0
	_boss_next_wave = 0
	_boss_wave_timer = 0.0
	_boss_position_known = false
	if particles != null:
		particles.clear()


func _color(role: StringName, fallback: Color) -> Color:
	return VfxTintProfile.resolve_color_for(active_tint(), role, fallback)


func _scaled(base: int) -> int:
	if not active():
		return 0
	return maxi(1, int(round(float(base) * scale())))
