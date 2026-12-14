class_name Emitter
extends Node2D
## Fires bullet patterns on a timer while on screen. Cycles through
## `patterns` in order; each trigger fires the pattern's bursts. Spin
## accumulates per volley for spirals. An optional telegraph flashes the
## owner's sprite (and plays a VFX) shortly before each trigger.

signal telegraphed
signal fired(pattern: PatternDef)

@export var patterns: Array[PatternDef] = []
@export var interval: float = 1.5
@export var initial_delay: float = 0.8
@export var telegraph: float = 0.0
@export var telegraph_vfx: StringName = &""
@export var muzzle_vfx: StringName = &""
@export var enabled: bool = true
@export var team: int = BulletField.Team.ENEMY
## A volley that comes due while the player is inside this radius of the muzzle
## is skipped (its schedule still advances). 0 = off. Checked at fire time, so
## it holds on the first close tick whatever order the owner ticks in.
@export var muzzle_guard_radius: float = 0.0

var spin := 0.0
var shots_fired := 0
## Volleys skipped by muzzle_guard_radius.
var volleys_held := 0
## When true, the interval is owned by a behaviour or the boss attack clock.
## In-flight bursts still finish.
var scripted := false
var _timer := 0.0
var _pattern_index := 0
var _bursts_left := 0
var _burst_timer := 0.0
var _telegraph_sent := false


func _ready() -> void:
	_timer = initial_delay


func configure(p_patterns: Array[PatternDef], p_interval: float, p_delay: float = 0.5) -> void:
	patterns = p_patterns
	interval = p_interval
	_timer = p_delay
	_pattern_index = 0
	_bursts_left = 0
	_telegraph_sent = false


func tick(dt: float, world: WorldContext) -> void:
	if not enabled or patterns.is_empty() or world.bullets == null:
		return
	if not world.on_screen(global_position, -8.0):
		return
	if _bursts_left > 0:
		_burst_timer -= dt
		if _burst_timer <= 0.0:
			_fire_volley(world)
		return
	if scripted:
		return
	var pace := 1.0 + world.rank * 0.15
	if world.enemy_fire_scale != 1.0:
		pace *= world.enemy_fire_scale
	var effective := interval / pace
	_timer -= dt
	if telegraph > 0.0 and not _telegraph_sent and _timer <= telegraph:
		_telegraph_sent = true
		telegraphed.emit()
		if telegraph_vfx != &"":
			EventBus.vfx_requested.emit(telegraph_vfx, global_position, 0.0)
	if _timer <= 0.0:
		_timer += effective
		_telegraph_sent = false
		var pattern := patterns[_pattern_index]
		_bursts_left = maxi(1, pattern.bursts)
		_fire_volley(world)


func _fire_volley(world: WorldContext) -> void:
	var pattern := patterns[_pattern_index]
	if _player_on_muzzle(world):
		volleys_held += 1
	else:
		var target := world.player_pos
		PatternRunner.fire(pattern, world.bullets, team, global_position, target, spin, world.rank,
			world.rules.f("bullet_speed_mult") * world.bullet_speed_scale, world.rng)
		spin += pattern.spin_deg
		shots_fired += 1
		if muzzle_vfx != &"":
			EventBus.vfx_requested.emit(muzzle_vfx, global_position, PI)
		fired.emit(pattern)
	_bursts_left -= 1
	_burst_timer = pattern.burst_gap
	if _bursts_left <= 0:
		_pattern_index = (_pattern_index + 1) % patterns.size()


func _player_on_muzzle(world: WorldContext) -> bool:
	return muzzle_guard_radius > 0.0 and world.player_alive \
		and global_position.distance_squared_to(world.player_pos) < muzzle_guard_radius * muzzle_guard_radius


## Points the next scripted volley at one of `patterns`.
func select_pattern(index: int) -> void:
	if patterns.is_empty():
		return
	_pattern_index = posmod(index, patterns.size())


## Fires the current pattern immediately. Later bursts finish in tick().
func trigger_volley(world: WorldContext) -> void:
	if not enabled or patterns.is_empty() or world == null or world.bullets == null:
		return
	_bursts_left = maxi(1, patterns[_pattern_index].bursts)
	_telegraph_sent = false
	_fire_volley(world)
