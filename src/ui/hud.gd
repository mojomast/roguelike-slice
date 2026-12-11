class_name Hud
extends Control
## In-round HUD: round, score vs target, Balatro-style "chips x mult" readout,
## timer, active modifier chips, round banners, pause overlay, debug line.

@onready var round_label: Label = %RoundLabel
@onready var score_label: Label = %ScoreLabel
@onready var score_bar: ProgressBar = %ScoreBar
@onready var score_panel: Control = %ScorePanel
@onready var chips_label: Label = %ChipsLabel
@onready var mult_label: Label = %MultLabel
@onready var formula: Control = %Formula
@onready var combo_label: Label = %ComboLabel
@onready var timer_label: Label = %TimerLabel
@onready var mod_strip: HBoxContainer = %ModStrip
@onready var banner: Control = %Banner
@onready var banner_title: Label = %BannerTitle
@onready var banner_sub: Label = %BannerSub
@onready var pause_overlay: Control = %PauseOverlay
@onready var debug_label: Label = %DebugLabel

var _target := 1
var _shown_score := 0.0:
	set(v):
		_shown_score = v
		score_label.text = "%d / %d" % [int(v), _target]
var _seed := 0
var _film := false
var _banner_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	banner.modulate.a = 0.0
	pause_overlay.visible = false
	combo_label.modulate.a = 0.0
	for c in [score_panel, formula, timer_label, banner_title]:
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	EventBus.state_changed.connect(_on_state_changed)
	EventBus.run_started.connect(func(s: int) -> void: _seed = s)
	EventBus.round_started.connect(_on_round_started)
	EventBus.score_changed.connect(_on_score_changed)
	EventBus.food_eaten.connect(_on_food_eaten)
	EventBus.timer_changed.connect(_on_timer_changed)
	EventBus.modifiers_changed.connect(_on_modifiers_changed)
	EventBus.round_cleared.connect(func(_i: int, _s: int) -> void: show_banner("CLEAR!", "", Palette.SNAKE_HEAD, 1.0))
	EventBus.round_failed.connect(_on_round_failed)
	EventBus.pause_toggled.connect(func(p: bool) -> void: pause_overlay.visible = p)
	EventBus.film_mode_changed.connect(func(on: bool) -> void: _film = on)


func _process(_delta: float) -> void:
	debug_label.visible = not _film
	if debug_label.visible:
		debug_label.text = "seed %d  |  %d fps  |  F2 film mode  F11 fullscreen" % [_seed, Engine.get_frames_per_second()]


func show_banner(title: String, sub: String, color: Color, hold: float = 0.8) -> void:
	banner_title.text = title
	banner_title.add_theme_color_override("font_color", color)
	banner_sub.text = sub
	banner_sub.visible = sub != ""
	if _banner_tween:
		_banner_tween.kill()
	banner_title.scale = Vector2(1.6, 1.6)
	banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.12)
	_banner_tween.tween_property(banner_title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(hold)
	_banner_tween.chain().tween_property(banner, "modulate:a", 0.0, 0.25)


func _on_state_changed(s: String) -> void:
	visible = s in ["intro", "playing", "cleared", "dying", "shop"]


func _on_round_started(i: int, total: int, target: int, time_limit: float) -> void:
	_target = target
	round_label.text = "%d / %d" % [i + 1, total]
	_shown_score = 0.0
	score_bar.max_value = target
	score_bar.value = 0
	chips_label.text = "0"
	mult_label.text = "0"
	var title := "FINAL ROUND" if i == total - 1 else "ROUND %d" % (i + 1)
	show_banner(title, "Score %d in %ds" % [target, int(time_limit)], Palette.TEXT, 0.7)


func _on_score_changed(score: int, target: int) -> void:
	_target = target
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_shown_score", float(score), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(score_bar, "value", float(mini(score, target)), 0.35).set_ease(Tween.EASE_OUT)
	if score > 0:
		_punch(score_panel, 1.08)
	var fill := score_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill = fill.duplicate()
		fill.bg_color = Palette.GOLD if score >= target else Palette.SNAKE_HEAD
		score_bar.add_theme_stylebox_override("fill", fill)


func _on_food_eaten(_cell: Vector2i, chips: int, mult: int, _points: int, combo: int, golden: bool) -> void:
	chips_label.text = str(chips)
	mult_label.text = str(mult)
	_punch(formula, 1.25 if golden else 1.15)
	if combo >= 1:
		combo_label.text = "COMBO x%d" % (combo + 1)
		combo_label.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_interval(0.8)
		tw.tween_property(combo_label, "modulate:a", 0.0, 0.4)


func _on_timer_changed(left: float, _limit: float) -> void:
	timer_label.text = "%.1f" % left
	var danger := left < 5.0 and left > 0.0
	var col := Palette.DANGER if danger else Palette.TEXT
	timer_label.add_theme_color_override("font_color", col)
	timer_label.scale = Vector2.ONE * (1.0 + (0.12 * absf(sin(left * PI)) if danger else 0.0))


func _on_round_failed(_i: int, _score: int, _target: int, reason: String) -> void:
	var text := {"time": "TIME!", "wall": "CRASH!", "edge": "CRASH!", "self": "OUCH!", "enemy": "CAUGHT!"}
	show_banner(text.get(reason, "FAILED"), "", Palette.DANGER, 1.0)


func _on_modifiers_changed(active: Array) -> void:
	var old_count := mod_strip.get_child_count()
	for c in mod_strip.get_children():
		c.queue_free()
	var counts := {}
	var order: Array[ModifierDef] = []
	for def: ModifierDef in active:
		if not counts.has(def.id):
			order.append(def)
		counts[def.id] = counts.get(def.id, 0) + 1
	for k in order.size():
		var def := order[k]
		var chip := _make_chip(def, counts[def.id])
		mod_strip.add_child(chip)
		if k >= old_count:
			chip.modulate.a = 0.0
			var tw := chip.create_tween()
			tw.tween_property(chip, "modulate:a", 1.0, 0.3).set_delay(0.2)


func _make_chip(def: ModifierDef, count: int) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(def.color, 0.14)
	style.border_color = def.color
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	panel.tooltip_text = "%s: %s" % [def.display_name, def.description]
	var label := Label.new()
	label.text = "%s  %s%s" % [def.glyph, def.display_name, (" x%d" % count) if count > 1 else ""]
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", def.color.lightened(0.3))
	panel.add_child(label)
	return panel


func _punch(c: Control, amount: float) -> void:
	c.scale = Vector2.ONE * amount
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
