class_name Effects
extends Node2D
## Juice: screen shake, hit-stop, particle bursts, floating score text,
## shockwave rings and screen flashes. Listens to EventBus only.
## CPU particles so it looks the same on every renderer; the GPU-scale
## version lives in src/gpu_fx/.

const MAX_SHAKE := 18.0
const SHAKE_DECAY := 1.8

@onready var camera: Camera2D = $Camera2D
@onready var flash_rect: ColorRect = $FlashLayer/Flash

var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _noise_t := 0.0
var _dot_texture: Texture2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	camera.position = Vector2(640, 360)
	_noise.frequency = 2.0
	_dot_texture = _make_dot_texture()
	flash_rect.color = Color(1, 1, 1, 0)
	EventBus.food_eaten.connect(_on_food_eaten)
	EventBus.snake_died.connect(_on_snake_died)
	EventBus.explosion.connect(_on_explosion)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.wall_shattered.connect(_on_wall_shattered)
	EventBus.tail_cut.connect(_on_tail_cut)
	EventBus.ghost_used.connect(_on_ghost_used)
	EventBus.round_cleared.connect(_on_round_cleared)
	EventBus.round_failed.connect(_on_round_failed)
	EventBus.upgrade_chosen.connect(func(_id: StringName) -> void: flash(Color(0.24, 1.0, 0.69), 0.25))


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_trauma = maxf(0.0, _trauma - SHAKE_DECAY * real_delta)
	_noise_t += real_delta * 40.0
	var amount := _trauma * _trauma * MAX_SHAKE
	camera.offset = Vector2(_noise.get_noise_2d(_noise_t, 0.0), _noise.get_noise_2d(0.0, _noise_t)) * amount
	camera.rotation = _noise.get_noise_2d(_noise_t, 99.0) * _trauma * _trauma * 0.025


# --- Public API ------------------------------------------------------------

func shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func flash(color: Color, alpha: float = 0.5, duration: float = 0.35) -> void:
	flash_rect.color = Color(color, alpha)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(flash_rect, "color:a", 0.0, duration)


## Slows time briefly; restored with real-time tweens.
func hit_stop(time_scale_value: float, duration: float) -> void:
	Engine.time_scale = time_scale_value
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(duration)
	tw.tween_property(Engine, "time_scale", 1.0, 0.25)


func burst(pos: Vector2, color: Color, amount: int = 24, speed: float = 260.0, life: float = 0.6) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = _dot_texture
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.4
	p.gravity = Vector2(0, 220)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.9
	p.color = Palette.glow(color, 1.6)
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func popup_text(pos: Vector2, text: String, color: Color, size: int = 28) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(200, 40)
	label.position = pos - Vector2(100, 34)
	label.pivot_offset = Vector2(100, 20)
	label.scale = Vector2(0.4, 0.4)
	label.z_index = 10
	add_child(label)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "position:y", label.position.y - 46.0, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tw.chain().tween_callback(label.queue_free)


func ring(pos: Vector2, color: Color, max_radius: float, duration: float = 0.45) -> void:
	var r := ShockRing.new()
	r.position = pos
	r.color = color
	r.max_radius = max_radius
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "progress", 1.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(r.queue_free)


# --- Event handlers -------------------------------------------------------------

func _on_food_eaten(cell: Vector2i, chips: int, mult: int, points: int, combo: int, golden: bool) -> void:
	var pos := GridMetrics.cell_center(cell)
	var col := Palette.GOLD if golden else Palette.FOOD
	burst(pos, col, 18 + combo * 6, 220.0 + combo * 30.0)
	ring(pos, col, GridMetrics.CELL * (1.2 + combo * 0.25), 0.35)
	popup_text(pos, "+%d" % points, Palette.GOLD if golden or combo >= 2 else Palette.TEXT, 26 + mini(combo, 5) * 4)
	if combo >= 2:
		popup_text(pos + Vector2(0, 30), "COMBO x%d" % (combo + 1), Palette.SNAKE_HEAD, 18)
	shake(0.12 + combo * 0.05 + (0.25 if golden else 0.0))
	if golden:
		flash(Palette.GOLD, 0.18)


func _on_snake_died(cell: Vector2i, _reason: String) -> void:
	var pos := GridMetrics.cell_center(cell)
	burst(pos, Palette.DANGER, 60, 420.0, 0.9)
	burst(pos, Palette.SNAKE_HEAD, 30, 300.0, 0.8)
	ring(pos, Palette.DANGER, 180.0, 0.6)
	shake(0.9)
	flash(Palette.DANGER, 0.45, 0.5)
	hit_stop(0.2, 0.35)


func _on_explosion(cell: Vector2i, radius: int) -> void:
	var pos := GridMetrics.cell_center(cell)
	ring(pos, Palette.DANGER, GridMetrics.CELL * (radius + 1.2), 0.4)
	burst(pos, Color(1.0, 0.6, 0.2), 40, 380.0)
	shake(0.45)


func _on_enemy_killed(cell: Vector2i, points: int) -> void:
	var pos := GridMetrics.cell_center(cell)
	burst(pos, Palette.CHASER, 36, 320.0)
	popup_text(pos, "+%d" % points, Palette.CHASER, 24)
	shake(0.3)
	hit_stop(0.35, 0.08)


func _on_wall_shattered(cell: Vector2i) -> void:
	burst(GridMetrics.cell_center(cell), Palette.WALL_EDGE, 22, 260.0, 0.7)
	shake(0.2)


func _on_tail_cut(cell: Vector2i, segments: int, points: int) -> void:
	var pos := GridMetrics.cell_center(cell)
	burst(pos, Color(0.75, 0.45, 1.0), 20 + segments * 4, 300.0)
	popup_text(pos, "CUT %d  +%d" % [segments, points], Color(0.85, 0.6, 1.0), 22)
	shake(0.35)


func _on_ghost_used(cell: Vector2i) -> void:
	ring(GridMetrics.cell_center(cell), Palette.GHOST, 120.0, 0.5)
	flash(Palette.GHOST, 0.3)
	shake(0.4)


func _on_round_cleared(_round_index: int, _score: int) -> void:
	var rect := GridMetrics.board_rect()
	for i in 8:
		var pos := rect.position + Vector2(rect.size.x * (i + 0.5) / 8.0, rect.size.y * 0.5)
		burst(pos, [Palette.SNAKE_HEAD, Palette.FOOD, Palette.GOLD, Palette.PORTAL][i % 4], 30, 420.0, 1.0)
	flash(Palette.SNAKE_HEAD, 0.3)
	shake(0.5)


func _on_round_failed(_round_index: int, _score: int, _target: int, reason: String) -> void:
	if reason == "time":
		flash(Palette.DANGER, 0.35, 0.6)
		shake(0.5)


static func _make_dot_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 24
	tex.height = 24
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex
