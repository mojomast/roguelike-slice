class_name AudioDirector
extends Node
## Plays named sound hooks. Most hooks are requested by VfxDef "sound"
## blocks through EventBus.sound_requested, so an effect and its sound live
## in one data file; run/UI events are mapped here. Each hook is synthesized
## at startup; drop res://assets/audio/<hook>.ogg (or .wav) to replace it.

const POOL_SIZE := 16
const OVERRIDE_DIR := "res://assets/audio"
## Minimum seconds between two plays of the same hook (rapid fire).
const MIN_GAP := 0.045

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played: Dictionary = {}
var plays := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)
	_build_streams()
	_connect_events()


static func hook_names() -> Array[String]:
	return ["shot", "laser", "rail", "zap", "missile", "hit", "armor", "explode_small", "explode_big",
		"capsule", "power_up", "shield_hit", "player_die", "graze", "cancel", "offer", "pick", "win",
		"lose", "start", "boss_warning", "boss_phase",
		# SPP-2: fusion payloads, meta progression and UI.
		"fusion_absorb", "fusion_ignite", "fusion_overload", "ricochet", "shard", "lance", "crit", "blast",
		"wave_ring", "essence", "discovery", "elite", "new_best", "ui_move", "ui_confirm"]


func has_hook(hook: String) -> bool:
	return _streams.has(hook)


## Plays a hook. Unknown hooks are ignored with a warning, never an error.
func play(hook: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if hook == "":
		return
	var stream: AudioStream = _streams.get(hook)
	if stream == null:
		push_warning("Unknown sound hook: %s" % hook)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(hook, -1.0)) < MIN_GAP:
		return
	_last_played[hook] = now
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = -8.0 + volume_db
	p.play()
	plays += 1


func _build_streams() -> void:
	var c5 := 523.25
	_streams = {
		"shot": SfxSynth.make([[0.0, 1400.0, 700.0, 0.05]], "square", 0.12),
		"laser": SfxSynth.make([[0.0, 900.0, 1100.0, 0.08]], "saw", 0.08, 0.1),
		"rail": SfxSynth.make([[0.0, 2400.0, 120.0, 0.35]], "saw", 0.35, 0.4),
		"zap": SfxSynth.make([[0.0, 1800.0, 400.0, 0.12]], "square", 0.2, 0.6),
		"missile": SfxSynth.make([[0.0, 300.0, 600.0, 0.18]], "saw", 0.15, 0.5),
		"hit": SfxSynth.make([[0.0, 900.0, 500.0, 0.04]], "square", 0.12),
		"armor": SfxSynth.make([[0.0, 2200.0, 1800.0, 0.05]], "tri", 0.12),
		"explode_small": SfxSynth.make([[0.0, 220.0, 50.0, 0.25]], "square", 0.3, 0.7),
		"explode_big": SfxSynth.make([[0.0, 140.0, 25.0, 0.7]], "saw", 0.5, 0.9),
		"capsule": SfxSynth.make([[0.0, c5, c5 * 1.5, 0.1]], "tri", 0.3),
		"power_up": SfxSynth.make([[0.0, c5, c5, 0.08], [0.07, c5 * 1.26, c5 * 1.26, 0.08], [0.14, c5 * 1.5, c5 * 1.5, 0.08], [0.21, c5 * 2.0, c5 * 2.0, 0.2]], "square", 0.22),
		"shield_hit": SfxSynth.make([[0.0, 600.0, 1200.0, 0.15]], "sine", 0.35),
		"player_die": SfxSynth.make([[0.0, 500.0, 40.0, 0.9]], "saw", 0.45, 0.6),
		"graze": SfxSynth.make([[0.0, 3000.0, 3200.0, 0.02]], "sine", 0.08),
		"cancel": SfxSynth.make([[0.0, 1200.0, 2400.0, 0.2]], "sine", 0.2),
		"offer": SfxSynth.make([[0.0, 200.0, 900.0, 0.3]], "sine", 0.25, 0.6),
		"pick": SfxSynth.make([[0.0, 660.0, 990.0, 0.12]], "sine", 0.4),
		"win": SfxSynth.make([[0.0, c5, c5, 0.15], [0.15, c5 * 1.26, c5 * 1.26, 0.15], [0.3, c5 * 1.5, c5 * 1.5, 0.15], [0.45, c5 * 2.0, c5 * 2.0, 0.5]], "tri", 0.4),
		"lose": SfxSynth.make([[0.0, 220.0, 110.0, 0.8]], "tri", 0.4),
		"start": SfxSynth.make([[0.0, 300.0, 900.0, 0.25]], "sine", 0.35),
		"boss_warning": SfxSynth.make([[0.0, 440.0, 440.0, 0.25], [0.35, 440.0, 440.0, 0.25], [0.7, 440.0, 440.0, 0.25]], "square", 0.25),
		"boss_phase": SfxSynth.make([[0.0, 160.0, 640.0, 0.5]], "saw", 0.35, 0.3),
		# Fallbacks only: tools/sfx renders the real versions into assets/audio.
		"fusion_absorb": SfxSynth.make([[0.0, 1200.0, 300.0, 0.25]], "sine", 0.3),
		"fusion_ignite": SfxSynth.make([[0.0, 200.0, 800.0, 0.4]], "saw", 0.3, 0.2),
		"fusion_overload": SfxSynth.make([[0.0, 90.0, 900.0, 0.7]], "saw", 0.4, 0.4),
		"ricochet": SfxSynth.make([[0.0, 2600.0, 1800.0, 0.06]], "tri", 0.12),
		"shard": SfxSynth.make([[0.0, 3200.0, 2200.0, 0.04]], "square", 0.08),
		"lance": SfxSynth.make([[0.0, 1400.0, 2200.0, 0.1]], "saw", 0.1, 0.1),
		"crit": SfxSynth.make([[0.0, 1800.0, 200.0, 0.2]], "square", 0.25, 0.3),
		"blast": SfxSynth.make([[0.0, 260.0, 60.0, 0.2]], "square", 0.25, 0.7),
		"wave_ring": SfxSynth.make([[0.0, 500.0, 900.0, 0.2]], "sine", 0.18),
		"essence": SfxSynth.make([[0.0, c5 * 2.0, c5 * 3.0, 0.15]], "tri", 0.3),
		"discovery": SfxSynth.make([[0.0, c5, c5, 0.1], [0.1, c5 * 1.5, c5 * 1.5, 0.1], [0.2, c5 * 2.0, c5 * 2.0, 0.3]], "tri", 0.35),
		"elite": SfxSynth.make([[0.0, 300.0, 600.0, 0.3]], "saw", 0.2, 0.2),
		"new_best": SfxSynth.make([[0.0, c5 * 1.5, c5 * 1.5, 0.1], [0.12, c5 * 2.0, c5 * 2.0, 0.4]], "square", 0.25),
		"ui_move": SfxSynth.make([[0.0, 900.0, 1000.0, 0.03]], "square", 0.08),
		"ui_confirm": SfxSynth.make([[0.0, 700.0, 1400.0, 0.08]], "square", 0.15),
	}
	for hook in hook_names():
		for ext in ["ogg", "wav"]:
			var path := "%s/%s.%s" % [OVERRIDE_DIR, hook, ext]
			if ResourceLoader.exists(path):
				_streams[hook] = load(path)
				break


func _connect_events() -> void:
	EventBus.sound_requested.connect(func(hook: String, pitch: float) -> void: play(hook, pitch))
	EventBus.upgrades_offered.connect(func(_o: Array) -> void: play("offer"))
	EventBus.upgrade_chosen.connect(func(_id: StringName) -> void: play("pick"))
	EventBus.run_started.connect(func(_s: int) -> void: play("start"))
	EventBus.run_ended.connect(func(won: bool, _st: Dictionary) -> void: play("win" if won else "lose"))
	EventBus.boss_warning.connect(func(_n: String) -> void: play("boss_warning"))
	EventBus.grazed.connect(func(_p: Vector2, total: int) -> void: play("graze", 1.0 + (total % 8) * 0.05, -6.0))
