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

const PLAYER_DROPLETS := 30
const PLAYER_SPEED := Vector2(60.0, 250.0)
const PLAYER_LIFE := Vector2(0.4, 1.0)
const PLAYER_SIZE := Vector2(4.0, 10.0)

static var _instance: GoreSystem

var particles: GoreParticles

var _rng := RandomNumberGenerator.new()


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
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.shield_hit.connect(_on_shield_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.level_changed.connect(_on_level_changed)


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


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
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(HIT_DROPLETS), _color(BLOOD_ROLE, BLOOD_BASE),
		HIT_SPEED, HIT_LIFE, HIT_SIZE, HIT_SPREAD)


func _on_enemy_destroyed(_enemy_id: StringName, position: Vector2, _points: int) -> void:
	if not active() or particles == null:
		return
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(DEATH_DROPLETS), _color(BLOOD_ROLE, BLOOD_BASE),
		DEATH_SPEED, DEATH_LIFE, DEATH_SIZE, TAU)
	var base_gibs := _rng.randi_range(DEATH_GIB_MIN, DEATH_GIB_MAX)
	particles.spawn_gibs(position, _scaled(base_gibs), _color(BLOOD_DARK_ROLE, BLOOD_DARK_BASE))


func _on_shield_hit(position: Vector2) -> void:
	_spawn_player_burst(position)


func _on_player_died(position: Vector2, _lives_left: int) -> void:
	_spawn_player_burst(position)


func _spawn_player_burst(position: Vector2) -> void:
	if not active() or particles == null:
		return
	particles.spawn_blood(position, Vector2.RIGHT, _scaled(PLAYER_DROPLETS), _color(BLOOD_ROLE, BLOOD_BASE),
		PLAYER_SPEED, PLAYER_LIFE, PLAYER_SIZE, TAU)


func _on_level_changed(_level_id: StringName, _display_name: String) -> void:
	if particles != null:
		particles.clear()


func _color(role: StringName, fallback: Color) -> Color:
	return VfxTintProfile.resolve_color_for(active_tint(), role, fallback)


func _scaled(base: int) -> int:
	if not active():
		return 0
	return maxi(1, int(round(float(base) * scale())))
