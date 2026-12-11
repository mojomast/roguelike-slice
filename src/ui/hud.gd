class_name Hud
extends Control
## In-game HUD, built in code and fed only by EventBus signals: score with
## base x chain, lives, sector, stage progress, segmented boss bar, the
## Gradius power bar (cursor + levels), banners, upgrade chips, a style
## toast for skin auditions, and a debug line hidden in film mode.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BAR_BOX := Vector2(118, 34)

var _score := 0
var _shown_score := 0.0
var _mult := 1.0
var _chain := 0
var _lives := 3
var _sector := 0
var _sectors := 3
var _progress := 0.0
var _boss_name := ""
var _boss_frac := -1.0
var _boss_breaks: Array[float] = [0.6, 0.25]
var _slots: Array = []
var _levels: Dictionary = {}
var _cursor := -1
var _labels := PackedStringArray()
var _upgrades: Array = []
var _banner := ""
var _banner_sub := ""
var _banner_t := 0.0
var _banner_color := Palette.TEXT
var _toast := ""
var _toast_t := 0.0
var _film := false
var _seed := 0
var _time := 0.0
var _cursor_pulse := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.score_changed.connect(func(s: int, _base: int, mult: float, chain: int) -> void:
		_score = s
		_mult = mult
		_chain = chain)
	EventBus.lives_changed.connect(func(l: int) -> void: _lives = l)
	EventBus.sector_started.connect(func(i: int, n: int, stage_name: String) -> void:
		_sector = i
		_sectors = n
		_boss_frac = -1.0
		_show_banner("SECTOR %d" % (i + 1), stage_name, Palette.PLAYER))
	EventBus.stage_progress.connect(func(f: float) -> void: _progress = f)
	EventBus.boss_warning.connect(func(n: String) -> void:
		_show_banner("WARNING", n + " approaching", Palette.DANGER, 2.4))
	EventBus.boss_spawned.connect(func(n: String) -> void:
		_boss_name = n
		_boss_frac = 1.0)
	EventBus.boss_health_changed.connect(func(f: float) -> void: _boss_frac = f)
	EventBus.boss_defeated.connect(func(_n: String, _p: Vector2) -> void:
		_boss_frac = -1.0
		_show_banner("SECTOR CLEAR", "", Palette.GOLD))
	EventBus.boss_escaped.connect(func(n: String) -> void:
		_boss_frac = -1.0
		_show_banner("ESCAPED", n + " warped out. No bonus.", Palette.TEXT_DIM))
	EventBus.power_bar_changed.connect(func(slots: Array, levels: Dictionary, cursor: int, labels: PackedStringArray) -> void:
		if cursor != _cursor:
			_cursor_pulse = 1.0
		_labels = labels
		_slots = slots
		_levels = levels
		_cursor = cursor)
	EventBus.power_activated.connect(func(slot: StringName, level: int, _p: Vector2) -> void:
		_show_banner(String(slot).to_upper() + ("" if level <= 1 else " %d" % level), "", Palette.GOLD, 0.9))
	EventBus.upgrades_changed.connect(func(a: Array) -> void: _upgrades = a)
	EventBus.skin_changed.connect(func(_id: String, n: String) -> void:
		_toast = "STYLE: " + n.to_upper()
		_toast_t = 2.2)
	EventBus.film_mode_changed.connect(func(on: bool) -> void: _film = on)
	EventBus.run_started.connect(func(s: int) -> void:
		_seed = s
		_score = 0
		_shown_score = 0.0)
	EventBus.state_changed.connect(func(s: String) -> void: visible = s != "title")


func _show_banner(text: String, sub: String, color: Color, duration: float = 1.6) -> void:
	_banner = text
	_banner_sub = sub
	_banner_color = color
	_banner_t = duration


func _process(delta: float) -> void:
	_time += delta
	_banner_t = maxf(0.0, _banner_t - delta)
	_toast_t = maxf(0.0, _toast_t - delta)
	_cursor_pulse = maxf(0.0, _cursor_pulse - delta * 3.0)
	_shown_score = lerpf(_shown_score, float(_score), minf(1.0, delta * 12.0))
	queue_redraw()


func _draw() -> void:
	var font := DISPLAY_FONT
	var fallback := ThemeDB.fallback_font
	var w := size.x
	draw_string(font, Vector2(28, 46), "%08d" % int(round(_shown_score)), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.TEXT)
	if _chain > 1:
		draw_string(font, Vector2(28, 74), "CHAIN %d  x%.1f" % [_chain, _mult], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.GOLD)
	for i in maxi(_lives, 0):
		PlaceholderArt.draw(self, "player_ship", Vector2(30, 15), _time, false, Color.WHITE, Vector2(w - 40 - i * 38, 34))
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(w - 260, 74), "SECTOR %d/%d" % [_sector + 1, _sectors], HORIZONTAL_ALIGNMENT_RIGHT, 230, 18, Palette.TEXT_DIM)
	var pr := Rect2(w * 0.5 - 160, 26, 320, 6)
	draw_rect(pr, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(pr.position, Vector2(pr.size.x * _progress, pr.size.y)), Palette.PLAYER)
	if _boss_frac >= 0.0:
		_draw_boss_bar(font, w)
	_draw_power_bar(fallback, w)
	_draw_upgrades(fallback)
	if _banner_t > 0.0:
		var a := minf(1.0, _banner_t * 3.0)
		draw_string(font, Vector2(0, 300), _banner, HORIZONTAL_ALIGNMENT_CENTER, w, 56, Color(_banner_color, a))
		if _banner_sub != "":
			draw_string(fallback, Vector2(0, 340), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(Palette.TEXT_DIM, a))
	if _toast_t > 0.0:
		draw_string(font, Vector2(0, size.y - 110), _toast, HORIZONTAL_ALIGNMENT_CENTER, w, 20,
			Color(Palette.GOLD, minf(1.0, _toast_t * 2.0)))
	if not _film:
		draw_string(fallback, Vector2(28, size.y - 14), "seed %d   %d fps   F3 style  F6 crt  F2 film" % [
			_seed, Engine.get_frames_per_second()], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.TEXT_DIM, 0.7))


func _draw_boss_bar(font: Font, w: float) -> void:
	var r := Rect2(w * 0.5 - 300, 52, 600, 12)
	draw_string(font, Vector2(r.position.x, r.position.y - 4), _boss_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.BOSS)
	draw_rect(r.grow(2), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(r.position, Vector2(r.size.x * _boss_frac, r.size.y)), Palette.BOSS)
	for b in _boss_breaks:
		var x := r.position.x + r.size.x * b
		draw_line(Vector2(x, r.position.y - 3), Vector2(x, r.end.y + 3), Palette.TEXT, 2.0)


func _draw_power_bar(font: Font, w: float) -> void:
	if _slots.is_empty():
		return
	var n := _slots.size()
	var total := n * BAR_BOX.x + (n - 1) * 6.0
	var origin := Vector2(w * 0.5 - total * 0.5, size.y - 58)
	for i in n:
		var slot: PowerSlotDef = _slots[i]
		var r := Rect2(origin + Vector2(i * (BAR_BOX.x + 6.0), 0), BAR_BOX)
		var lvl := int(_levels.get(slot.id, 0))
		var lit := i == _cursor
		var bg := Color(0.05, 0.07, 0.15, 0.85)
		if lit:
			var pulse := 0.75 + 0.25 * sin(_time * 10.0)
			bg = Color(Palette.CAPSULE.r * pulse, Palette.CAPSULE.g * pulse, Palette.CAPSULE.b * pulse, 0.95)
			r = r.grow(_cursor_pulse * 4.0)
		draw_rect(r, bg)
		draw_rect(r, Color(slot.color, 0.9 if lvl > 0 else 0.45), false, 2.0)
		var label := _labels[i] if i < _labels.size() else slot.label
		draw_string(font, r.position + Vector2(0, 23), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15,
			Palette.TEXT if lit else (slot.color if lvl > 0 else Palette.TEXT_DIM))
		for k in mini(lvl, 6):
			draw_rect(Rect2(r.position + Vector2(6 + k * 9, r.size.y - 6), Vector2(6, 3)), slot.color)


func _draw_upgrades(font: Font) -> void:
	var x := 28.0
	for u in _upgrades:
		var def: UpgradeDef = u
		var r := Rect2(x, 92, 34, 34)
		draw_rect(r, Color(0.05, 0.07, 0.15, 0.8))
		draw_rect(r, def.color, false, 2.0)
		draw_string(font, r.position + Vector2(0, 23), def.glyph, HORIZONTAL_ALIGNMENT_CENTER, 34, 15, def.color)
		x += 40.0
