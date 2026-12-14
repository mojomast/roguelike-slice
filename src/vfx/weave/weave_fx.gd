class_name WeaveFx
extends Node2D
## Event-driven presentation only. One profile per firing gun, including
## simultaneous missiles; never let an auxiliary launch replace the main ink.

var batch := WeaveBatch.new()
var bursts := WeaveBursts.new()
var playback := WeavePlayback.new()
var preference := WeaveIntensity.new()
var main: WeaveLook
var _missile: WeaveLook
var _gun: StringName
var _layers := PackedStringArray()
var _fusion: StringName
var _looks := {}
var _clock := 0.0
var _accent_gap := 0.0
var _mode := 0
var _gore := -1
var _frame := 0.0


func _ready() -> void:
	# Above ships, below BulletField (40). Do not inherit the old muzzle
	# z-offset (30 + 30), which would wash out enemy centres.
	z_as_relative = false
	z_index = 34
	add_child(batch)
	add_child(preference)
	EventBus.weave_changed.connect(_weave)
	EventBus.fusion_changed.connect(_fuse)
	EventBus.player_fired.connect(_fire)
	EventBus.enemy_damaged.connect(_damage)
	EventBus.enemy_destroyed.connect(_kill)
	EventBus.run_started.connect(func(_seed: int) -> void: reset())
	EventBus.run_ended.connect(func(_won: bool, _stats: Dictionary) -> void: reset())
	EventBus.state_changed.connect(func(state: String) -> void:
		if state == "title":
			reset())
	# Keep-power deaths intentionally do not re-announce the same weave.
	EventBus.player_died.connect(func(_p: Vector2, _left: int) -> void: _clear_screen())
	EventBus.level_changed.connect(func(_level: StringName, _name: String) -> void:
		_gore = -1
		_invalidate())
	set_process(false)


func reset() -> void:
	_gun = &""
	_layers = PackedStringArray()
	_fusion = &""
	_accent_gap = 0.0
	_invalidate()
	playback.reset()
	_clear_screen()


func _clear_screen() -> void:
	bursts.reset()
	batch.begin(0, false, true)
	batch.submit()
	set_process(false)


func _weave(_summary: String, layers: PackedStringArray, _combo: StringName) -> void:
	_layers = layers
	_invalidate()


func _fuse(_essences: PackedStringArray, _absorbed: PackedStringArray, recipe: StringName) -> void:
	_fusion = recipe
	_invalidate()


func _invalidate() -> void:
	_looks.clear()
	_missile = null
	main = _look(_gun) if _gun != &"" else null
	_accent_gap = 0.0


func _look(id: StringName) -> WeaveLook:
	if not _looks.has(id):
		var look := WeaveLook.resolve(id, _layers, _fusion)
		_looks[id] = look
		var w := WeaponLibrary.get_weapon(id)
		if w and w.pattern and w.pattern.bullet:
			_looks[w.pattern.bullet] = look
	return _looks[id]


func _preferences() -> void:
	var access := AccessibilityOptions.live
	var mode := access.colorblind_mode if access else 0
	var gore := Settings.instance().gore_intensity
	var contrast := access != null and access.high_contrast_bullets
	if _mode != mode or _gore != gore or bursts.contrast != contrast:
		_mode = mode
		_gore = gore
		playback.refresh_palette()
		_invalidate()
	bursts.intensity = preference.level
	bursts.quiet = Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()
	bursts.contrast = contrast


func _fire(id: StringName, at: Vector2) -> void:
	if _layers.is_empty():
		return
	_preferences()
	var look := _look(id)
	var weapon := WeaponLibrary.get_weapon(id)
	if not weapon:
		return
	playback.fired(look, weapon.pattern != null)
	if weapon.kind == WeaponDef.Kind.MISSILE:
		_missile = look
	if main == null or weapon.kind != WeaponDef.Kind.MISSILE:
		main = look
		_gun = id
	set_process(true)
	var origin := at + Vector2(18, 0)
	bursts.emit(&"muzzle", look, origin)
	if look == main and _accent_gap <= 0.0:
		if look.combo != &"":
			bursts.emit(&"combo", look, origin + Vector2(24, 0), look.combo)
		if look.recipe != &"":
			bursts.emit(&"recipe", look, at, look.recipe, Vector2.ZERO, 46)
		_accent_gap = 0.48


func _damage(_id: StringName, at: Vector2) -> void:
	if main:
		bursts.emit(&"spark", main, at)


func _kill(id: StringName, at: Vector2, _score: int) -> void:
	_damage(id, at)
	if main:
		for trigger in main.impacts:
			if LayerLibrary.layer(trigger).on_kill:
				bursts.emit(&"trigger", main, at, trigger, playback.player)


## Replace only the shared muzzle/bolt visual. The original pooled instance
## still starts its audio and owns its lifetime/handle.
func style(inst: VfxInstance, id: StringName, at: Vector2, opts: Dictionary) -> void:
	var beam := id == &"laser_beam" or id == &"rail_shot" or id == &"ripple_ring"
	if beam:
		inst.modulate = Color.WHITE
	if _layers.is_empty() or preference.level == 0:
		return
	# WeaponSystem starts these effects before announcing player_fired.
	if beam or id == &"chain_arc":
		var primary := playback.primary()
		if primary != &"":
			var look := _look(primary)
			if beam:
				inst.modulate = look.head.lerp(Color.WHITE, 0.33)
				inst.z_index = 3
			elif opts.has("points"):
				var points: PackedVector2Array = opts.points
				for i in range(1, points.size()):
					bursts.emit(&"link", look, points[i - 1], &"", points[i])
				inst.visible = false
		return
	match id:
		&"muzzle_shot":
			inst.visible = false
		&"explode_missile", &"missile_photon_impact":
			if _missile:
				bursts.emit(&"spark", _missile, at)


func _process(dt: float) -> void:
	_preferences()
	_frame = lerpf(_frame, dt, 0.08)
	bursts.slow = _frame > 0.020
	_clock = fmod(_clock + dt, 600.0)
	_accent_gap -= dt
	batch.begin(_clock, bursts.quiet, not bursts.low_detail())
	if main:
		batch.self_modulate.a = 1.0 if bursts.contrast else (0.58 if preference.level == 1 else 0.92)
		playback.draw(batch, bursts, main, _looks)
		if preference.level > 0:
			bursts.draw(batch)
		elif bursts.live:
			bursts.reset()
	batch.submit()
	bursts.advance(dt)
