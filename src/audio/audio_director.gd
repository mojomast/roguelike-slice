class_name AudioDirector
extends Node
## Maps game events to named sound hooks. Each hook is synthesized at startup;
## drop res://assets/audio/<hook>.ogg (or .wav) to replace one with a real
## sound, no code change needed.

const POOL_SIZE := 12
const OVERRIDE_DIR := "res://assets/audio"

var _streams: Dictionary = {} # hook name -> AudioStream
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_tick_second := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_pool.append(p)
	_build_streams()
	_connect_events()


static func hook_names() -> Array[String]:
	return ["eat", "eat_golden", "die", "clear", "offer", "pick", "kill", "explode",
		"cut", "ghost", "tick", "win", "lose", "start", "shatter"]


func has_hook(hook: String) -> bool:
	return _streams.has(hook)


## Plays a hook. Unknown hooks are ignored with a warning, never an error.
func play(hook: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _streams.get(hook)
	if stream == null:
		push_warning("Unknown sound hook: %s" % hook)
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = -6.0 + volume_db
	p.play()


func _build_streams() -> void:
	var c5 := 523.25
	_streams = {
		"eat": SfxSynth.make([[0.0, 520.0, 820.0, 0.09]], "square", 0.25),
		"eat_golden": SfxSynth.make([[0.0, c5, c5, 0.12], [0.06, c5 * 1.26, c5 * 1.26, 0.12], [0.12, c5 * 1.5, c5 * 1.5, 0.2]], "tri", 0.35),
		"die": SfxSynth.make([[0.0, 320.0, 50.0, 0.65]], "saw", 0.4, 0.35),
		"clear": SfxSynth.make([[0.0, c5, c5, 0.12], [0.08, c5 * 1.26, c5 * 1.26, 0.12], [0.16, c5 * 1.5, c5 * 1.5, 0.12], [0.24, c5 * 2.0, c5 * 2.0, 0.3]], "square", 0.22),
		"offer": SfxSynth.make([[0.0, 200.0, 900.0, 0.3]], "sine", 0.25, 0.6),
		"pick": SfxSynth.make([[0.0, 660.0, 990.0, 0.12]], "sine", 0.4),
		"kill": SfxSynth.make([[0.0, 240.0, 70.0, 0.18]], "square", 0.35, 0.5),
		"explode": SfxSynth.make([[0.0, 120.0, 30.0, 0.45]], "saw", 0.5, 0.8),
		"cut": SfxSynth.make([[0.0, 900.0, 260.0, 0.15]], "saw", 0.3),
		"ghost": SfxSynth.make([[0.0, 800.0, 1200.0, 0.35], [0.05, 1200.0, 800.0, 0.3]], "sine", 0.25),
		"tick": SfxSynth.make([[0.0, 1400.0, 1400.0, 0.035]], "square", 0.2),
		"win": SfxSynth.make([[0.0, c5, c5, 0.15], [0.15, c5 * 1.26, c5 * 1.26, 0.15], [0.3, c5 * 1.5, c5 * 1.5, 0.15], [0.45, c5 * 2.0, c5 * 2.0, 0.5]], "tri", 0.4),
		"lose": SfxSynth.make([[0.0, 220.0, 110.0, 0.8]], "tri", 0.4),
		"start": SfxSynth.make([[0.0, 300.0, 900.0, 0.25]], "sine", 0.35),
		"shatter": SfxSynth.make([[0.0, 600.0, 200.0, 0.12]], "square", 0.2, 0.7),
	}
	for hook in hook_names():
		for ext in ["ogg", "wav"]:
			var path := "%s/%s.%s" % [OVERRIDE_DIR, hook, ext]
			if ResourceLoader.exists(path):
				_streams[hook] = load(path)
				break


func _connect_events() -> void:
	EventBus.food_eaten.connect(func(_c: Vector2i, _ch: int, _m: int, _p: int, combo: int, golden: bool) -> void:
		play("eat_golden" if golden else "eat", 1.0 + minf(combo, 8) * 0.07))
	EventBus.snake_died.connect(func(_c: Vector2i, _r: String) -> void: play("die"))
	EventBus.round_cleared.connect(func(_i: int, _s: int) -> void: play("clear"))
	EventBus.round_failed.connect(func(_i: int, _s: int, _t: int, reason: String) -> void:
		if reason == "time":
			play("lose"))
	EventBus.upgrades_offered.connect(func(_o: Array) -> void: play("offer"))
	EventBus.upgrade_chosen.connect(func(_id: StringName) -> void: play("pick"))
	EventBus.enemy_killed.connect(func(_c: Vector2i, _p: int) -> void: play("kill"))
	EventBus.explosion.connect(func(_c: Vector2i, _r: int) -> void: play("explode"))
	EventBus.tail_cut.connect(func(_c: Vector2i, _s: int, _p: int) -> void: play("cut"))
	EventBus.ghost_used.connect(func(_c: Vector2i) -> void: play("ghost"))
	EventBus.wall_shattered.connect(func(_c: Vector2i) -> void: play("shatter", randf_range(0.9, 1.2), -4.0))
	EventBus.run_started.connect(func(_s: int) -> void: play("start"))
	EventBus.run_ended.connect(func(won: bool, _st: Dictionary) -> void: play("win" if won else "lose"))
	EventBus.round_started.connect(func(_i: int, _n: int, _t: int, _l: float) -> void: _last_tick_second = -1)
	EventBus.timer_changed.connect(_on_timer)


func _on_timer(left: float, _limit: float) -> void:
	if left <= 0.0 or left > 3.0:
		return
	var sec := int(ceil(left))
	if sec != _last_tick_second:
		_last_tick_second = sec
		play("tick", 1.0 + (3 - sec) * 0.15)
