class_name Hud
extends Control
## In-game HUD, built in code and fed only by EventBus signals: score with
## base x chain, lives, sector, stage progress, segmented boss bar, the
## Gradius power bar (cursor + levels), banners, upgrade chips, a style
## toast for skin auditions, and an opt-in debug line hidden in film mode. Edge
## overlays (FeverOverlay for the chain, DangerOverlay for hits and the last
## life) sit behind the widgets.
## Placement and art keys come from the active level's HudLayoutDef; every
## widget whose art the level's art set lacks is drawn procedurally.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BOSS_TITLE_MIN_PX := 20
const BOSS_TITLE_PLATE_ALPHA := 0.6
const BOSS_TITLE_PADDING := Vector2(8.0, 4.0)
const BOSS_TITLE_MARGIN := 4.0
const BOSS_TITLE_BAR_GAP := 4.0
const BOSS_TITLE_SHADOW_OFFSET := Vector2(2.0, 2.0)
const BOSS_TITLE_OUTLINE_PX := 2
const BOSS_TITLE_DARK := Color(0.01, 0.01, 0.02, 0.95)
## WIRE-BOSSTRAIL: pale lagging damage trail drawn behind the boss fill.
const BOSS_TRAIL_LIGHTEN := 0.6
const BOSS_TRAIL_ALPHA := 0.6
## Blood meter sits under the kill feed. The chain readout occupies the old
## top-right spot (chain_rect starts at y 78), so the meter cannot live there.
const BLOOD_METER_RIGHT_MARGIN := 28.0
const BLOOD_METER_GAP := 10.0

var layout := HudLayoutDef.new()
var popups: ScorePopups
var fever: FeverOverlay
var danger: DangerOverlay
var ballet: BalletStrip
var accents: BalletAccents
var _score_pop := 0.0
var _combo_pop := 0.0
## WIRE-8: gore readout, fed from the run's GoreStats tally (owned here the
## same way the end screen owns one: a private listener on EventBus facts).
var blood_meter: BloodMeter
## WIRE-KILLFEED: cosmetic right-aligned kill feed, fed only by EventBus.
var kill_feed: KillFeed
## WIRE-CAPTION: optional subtitles for key sound cues, bottom-centre.
var captions: CaptionLabel
var _gore: GoreStats

var _score := 0
var _shown_score := 0.0
var _mult := 1.0
var _chain := 0
var _combo := 0
var _combo_mult := 1.0
var _dash_charges := 1
var _bomb_charges := 2
var _graze_meter := 0.0
var _lives := 3
## Empty on NORMAL so the sector line stays the text it has always been.
var _difficulty_label := ""
var _sector := 0
var _sectors := RunState.TOTAL_SECTORS
var _progress := 0.0
var _boss_name := ""
var _boss_frac := -1.0
var _boss_breaks: Array[float] = [0.6, 0.25]
## WIRE-BOSSTRAIL: pure damage-trail model plus the HUD's own accumulated
## delta clock. hp is fed as a 0..1 fraction, so max HP is 1.
var _boss_model := BossBarModel.new()
var _boss_clock := 0.0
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
var hint_text := ""
var hint_t := 0.0
var _film := false
var _typing := false
## A between-sector shop/boon prompt or the results screen covers the playfield;
## the combo and dash/bomb readouts would draw over its text, so hide them.
var _prompt_open := false
var _results_open := false
var debug_hud := false
var _seed := 0
var _time := 0.0
var _score_font: GlyphSheet
var _mult_font: GlyphSheet
var _art: Dictionary = {}


func _ready() -> void:
	EventBus.tunnel_camera_changed.connect(_on_tunnel_camera_changed)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_hud = OS.get_cmdline_user_args().has("--debug-hud")
	# Edge overlays draw behind the HUD's own widgets so text stays crisp.
	fever = FeverOverlay.new()
	fever.name = "FeverOverlay"
	fever.show_behind_parent = true
	add_child(fever)
	danger = DangerOverlay.new()
	danger.name = "DangerOverlay"
	danger.show_behind_parent = true
	add_child(danger)
	accents = BalletAccents.new()
	ballet = BalletStrip.new()
	accents.show_behind_parent = true
	add_child(accents)
	add_child(ballet)
	popups = ScorePopups.new()
	add_child(popups)
	var fusion := FusionHud.new()
	fusion.name = "FusionHud"
	add_child(fusion)
	var weave := WeaveHud.new()
	weave.name = "WeaveHud"
	add_child(weave)
	var racks := WeaponRackHud.new()
	racks.name = "WeaponRackHud"
	add_child(racks)
	EventBus.typing_segment_started.connect(func(_id: StringName) -> void:
		_typing = true
		weave.hide()
		fusion.hide()
		kill_feed.hide()
		racks.hide())
	EventBus.typing_segment_ended.connect(func(_id: StringName, _stats: Dictionary) -> void:
		_end_typing(weave, fusion, racks))
	_gore = GoreStats.new()
	_gore.name = "GoreStats"
	add_child(_gore)
	blood_meter = BloodMeter.new()
	blood_meter.name = "BloodMeter"
	add_child(blood_meter)
	blood_meter.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var meter_top := blood_meter_top()
	blood_meter.offset_left = -BloodMeter.WIDTH - BLOOD_METER_RIGHT_MARGIN
	blood_meter.offset_right = -BLOOD_METER_RIGHT_MARGIN
	blood_meter.offset_top = meter_top
	blood_meter.offset_bottom = meter_top + BloodMeter.HEIGHT
	kill_feed = KillFeed.new()
	kill_feed.name = "KillFeed"
	add_child(kill_feed)
	captions = CaptionLabel.new()
	captions.name = "CaptionLabel"
	add_child(captions)
	EventBus.enemy_destroyed.connect(func(_id: StringName, _p: Vector2, _pts: int) -> void: refresh_blood_meter())
	EventBus.boss_defeated.connect(func(_n: String, _p: Vector2) -> void: refresh_blood_meter())
	EventBus.combo_changed.connect(func(combo: int, mult: float, _best: int) -> void:
		if combo > _combo and combo > 1:
			_combo_pop = 0.22
		_combo = combo
		_combo_mult = mult)
	EventBus.ability_charges_changed.connect(func(dash_charges: int, bomb_charges: int) -> void:
		_dash_charges = dash_charges
		_bomb_charges = bomb_charges)
	EventBus.graze_meter_changed.connect(func(meter: float) -> void:
		if _graze_meter < 0.999 and meter >= 0.999:
			_show_banner("GRAZE", "near miss", Palette.GOLD, 1.2)
		_graze_meter = meter)
	EventBus.blood_milestone_unlocked.connect(func(milestone_name: String) -> void:
		if Settings.instance().gore_intensity <= 0:
			return
		_show_banner(milestone_name.to_upper(), "blood milestone", Palette.DANGER, 2.2))
	EventBus.score_changed.connect(func(s: int, _base: int, mult: float, chain: int) -> void:
		if s > _score:
			_score_pop = 0.18
		_score = s
		_mult = mult
		_chain = chain)
	EventBus.lives_changed.connect(func(l: int) -> void: _lives = l)
	EventBus.extend_granted.connect(func(gained: int) -> void:
		_show_banner("EXTEND", "%d UP" % gained, Palette.GOLD, 1.6))
	EventBus.sector_started.connect(func(i: int, n: int, stage_name: String) -> void:
		_sector = i
		_sectors = n
		_boss_frac = -1.0
		_reset_boss_trail()
		_show_banner("SECTOR %d" % (i + 1), stage_name, Palette.PLAYER))
	EventBus.stage_progress.connect(func(f: float) -> void: _progress = f)
	EventBus.boss_warning.connect(func(n: String) -> void:
		_show_banner("WARNING", n + " approaching", Palette.DANGER, 2.4))
	EventBus.boss_spawned.connect(func(n: String) -> void:
		_boss_name = n
		_boss_frac = 1.0
		_boss_breaks = BossBarMarkers.for_boss(n)
		_reset_boss_trail())
	EventBus.boss_health_changed.connect(func(f: float) -> void:
		_boss_frac = f
		_boss_model.set_hp(f, _boss_clock))
	EventBus.boss_phase_changed.connect(func(index: int) -> void:
		if index > 0 and _boss_frac >= 0.0:
			var bar := layout.boss_bar_rect
			accents.burst(Vector2(bar.position.x + bar.size.x * _boss_frac, bar.get_center().y), Palette.GOLD, 16))
	EventBus.boss_defeated.connect(func(_n: String, _p: Vector2) -> void:
		_boss_frac = -1.0
		_reset_boss_trail()
		_show_banner("SECTOR CLEAR", "", Palette.GOLD))
	EventBus.boss_escaped.connect(func(n: String) -> void:
		_boss_frac = -1.0
		_reset_boss_trail()
		_show_banner("ESCAPED", n + " warped out. No bonus.", Palette.TEXT_DIM))
	EventBus.power_bar_changed.connect(func(slots: Array, levels: Dictionary, cursor: int, labels: PackedStringArray) -> void:
		_labels = labels
		_slots = slots
		_levels = levels
		_cursor = cursor)
	EventBus.power_activated.connect(func(slot: StringName, level: int, _p: Vector2) -> void:
		_show_banner(String(slot).to_upper() + ("" if level <= 1 else " %d" % level), "", Palette.GOLD, 0.9))
	EventBus.upgrades_changed.connect(func(a: Array) -> void:
		if a.size() > _upgrades.size():
			accents.burst(layout.upgrades_origin + Vector2(17 + 40 * (a.size() - 1), 17), Palette.GOLD, 12)
		_upgrades = a.duplicate())
	EventBus.skin_changed.connect(func(_id: String, n: String) -> void:
		_toast = "STYLE: " + n.to_upper()
		_toast_t = 2.2
		refresh_art())
	EventBus.level_changed.connect(func(_id: StringName, _n: String) -> void: refresh_art())
	EventBus.film_mode_changed.connect(_on_film_mode_changed)
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.elite_defeated.connect(func(at: Vector2) -> void:
		accents.burst(at, Palette.GOLD, 20)
		ballet.announce("ELITE BREAK", 3))
	EventBus.run_started.connect(func(s: int) -> void:
		_end_typing(weave, fusion, racks)
		_seed = s
		_score = 0
		_shown_score = 0.0
		_score_pop = 0.0
		_combo_pop = 0.0
		var level_id := Settings.instance().difficulty
		_difficulty_label = "" if level_id == DifficultyLevel.Id.NORMAL else DifficultyLevel.label(level_id).to_upper()
		refresh_blood_meter())
	EventBus.state_changed.connect(func(s: String) -> void:
		visible = s != "title"
		_results_open = s == "ended")
	EventBus.prompt_open_changed.connect(func(open: bool) -> void: _prompt_open = open)
	refresh_art()


func _end_typing(weave: WeaveHud, fusion: FusionHud, racks: WeaponRackHud) -> void:
	if _typing:
		_typing = false
		weave.show()
		fusion.show()
		kill_feed.show()
		racks.show()


## Re-reads the level's HUD layout and art (level or style change).
func refresh_art() -> void:
	var level := LevelLibrary.current()
	layout = level.hud if level != null and level.hud != null else HudLayoutDef.new()
	_art.clear()
	_score_font = GlyphSheet.from_key(layout.score_font_key)
	_mult_font = GlyphSheet.from_key(layout.mult_font_key)
	if popups != null:
		popups.set_score_font(_score_font)
	queue_redraw()


## Art set entry for a HUD key ({} = draw it procedurally).
func art(key: String) -> Dictionary:
	if key == "":
		return {}
	if not _art.has(key):
		_art[key] = SkinLibrary.lookup(key)
	return _art[key]


func uses_art() -> bool:
	return not art(layout.frame_key).is_empty()


func _show_banner(text: String, sub: String, color: Color, duration: float = 1.6) -> void:
	_banner = text
	_banner_sub = sub
	_banner_color = color
	_banner_t = duration


## First-run hint from the meta shell. The shell owns when it fires.
func show_hint(text: String) -> void:
	hint_text = text
	hint_t = 6.5
	queue_redraw()


static func debug_footer_visible(film: bool, debug_hud: bool) -> bool:
	return not film and debug_hud


## The combo and dash/bomb readouts share the top-centre band with the shop and
## boon prompt titles, so they stay hidden while a prompt or the results screen
## is open. Pure so it can be checked without a frame.
static func feel_readouts_visible(prompt_open: bool, results_open: bool) -> bool:
	return not prompt_open and not results_open


## One line in the gap between the score/sector row and the boss bar, so the
## combo cannot sit on the boss fill. The rect is empty when that gap is gone.
static func feel_readout_rect(layout_def: HudLayoutDef) -> Rect2:
	var top := maxf(layout_def.score_rect.end.y, maxf(layout_def.sector_rect.end.y, layout_def.progress_rect.end.y))
	var bottom := layout_def.boss_bar_rect.position.y
	var left := layout_def.sector_rect.end.x + 12.0
	var right := layout_def.score_rect.position.x - 12.0
	right = minf(right, layout_def.chain_rect.position.x - 12.0)
	var gap := bottom - top
	var height := minf(18.0, maxf(0.0, gap - 6.0))
	var y := top + maxf(0.0, (gap - height) * 0.5)
	return Rect2(left, y, maxf(0.0, right - left), height)


## Top of the blood meter: just under the kill feed's last line.
static func blood_meter_top() -> float:
	return KillFeed.TOP + KillFeed.LINE_HEIGHT * float(KillFeed.MAX_ENTRIES) + BLOOD_METER_GAP


static func blood_meter_rect(view_width: float) -> Rect2:
	return Rect2(view_width - BloodMeter.WIDTH - BLOOD_METER_RIGHT_MARGIN, blood_meter_top(),
		BloodMeter.WIDTH, BloodMeter.HEIGHT)


## WIRE-BOSSTRAIL: fresh full trail whenever the boss bar hides or a new boss
## appears. configure() resets both the live fraction and the lagging trail.
func _reset_boss_trail() -> void:
	var no_marks: Array[float] = []
	_boss_model.configure(1.0, no_marks, 1)


func _on_film_mode_changed(on: bool) -> void:
	_film = on
	if popups != null:
		popups.set_film(on)


## A kill pays base points x chain; pop its value at the kill and call out
## chain milestones. score_changed arrives first, so `_chain` is current.
func _on_enemy_destroyed(enemy_id: StringName, at: Vector2, points: int) -> void:
	if popups == null:
		return
	var elite := String(enemy_id).ends_with("_elite")
	if elite or EnemySizeFx.death_scale > 1.0:
		accents.burst(at, Palette.GOLD, 20)
		ballet.announce("ELITE BREAK" if elite else "HEAVY BREAK", 3)
	var chain := maxi(_chain, 1)
	popups.spawn(at, points, chain)
	if ScorePopups.CHAIN_MILESTONES.has(chain):
		popups.show_callout(chain)


## Pushes the current run's gore tally into the meter. The tally resets with
## each run and only counts kills on levels where the gore gate is open, so
## the meter hides itself whenever nothing has been spilled.
func refresh_blood_meter() -> void:
	if blood_meter == null or _gore == null:
		return
	blood_meter.set_summary(_gore.summary())


func _on_tunnel_camera_changed(blend: float, reduced: bool) -> void:
	var depth := 0.0 if reduced else blend
	# The close plane moves past the lens before the flight instruments settle.
	pivot_offset = size * 0.5
	scale = Vector2.ONE * (1.0 + 0.32 * sin(PI * depth) - 0.07 * depth)
	modulate.a = 1.0 - 0.86 * sin(PI * depth)


func _process(delta: float) -> void:
	accents.visible = not _typing and feel_readouts_visible(_prompt_open, _results_open)
	ballet.visible = accents.visible and not _film
	_score_pop = maxf(0.0, _score_pop - delta)
	_combo_pop = maxf(0.0, _combo_pop - delta)
	refresh_blood_meter()
	_time += delta
	_boss_clock += delta
	_banner_t = maxf(0.0, _banner_t - delta)
	_toast_t = maxf(0.0, _toast_t - delta)
	hint_t = maxf(0.0, hint_t - delta)
	_shown_score = lerpf(_shown_score, float(_score), minf(1.0, delta * 12.0))
	queue_redraw()


func _draw() -> void:
	if _typing:
		return
	var font := DISPLAY_FONT
	var fallback := ThemeDB.fallback_font
	var w := size.x
	var frame := art(layout.frame_key)
	if not frame.is_empty():
		_draw_entry(frame, Rect2(Vector2.ZERO, size), 0, layout.frame_tint)
	var pop := 0.0 if Settings.reduced_motion() else _score_pop / 0.18
	var score_rect := layout.score_rect.grow_individual(0.0, pop * 2.0, 0.0, pop)
	_draw_text(_score_font, font, score_rect, "%08d" % int(round(_shown_score)), Palette.TEXT.lerp(Palette.GOLD, pop),
		layout.score_align_right)
	if _chain > 1:
		_draw_chain(font)
	_draw_feel(fallback)
	_draw_lives()
	var sector_text := "SECTOR %d/%d" % [_sector + 1, _sectors]
	if _difficulty_label != "":
		sector_text += "  " + _difficulty_label
	_draw_aligned(font, layout.sector_rect, sector_text, Palette.TEXT_DIM,
		layout.sector_align_right)
	var pr := layout.progress_rect
	draw_rect(pr, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(pr.position, Vector2(pr.size.x * _progress, pr.size.y)), Palette.PLAYER)
	if _boss_frac >= 0.0:
		_draw_boss_bar(font)
	_draw_power_bar(fallback)
	_draw_upgrades(fallback)
	if _banner_t > 0.0:
		var a := minf(1.0, _banner_t * 3.0)
		if _score_font:
			_score_font.draw_text(self, Rect2(0, 250, w, 56), _banner, Color(_banner_color, a), HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_string(font, Vector2(0, 300), _banner, HORIZONTAL_ALIGNMENT_CENTER, w, 56, Color(_banner_color, a))
		if _banner_sub != "":
			draw_string(fallback, Vector2(0, 340), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(Palette.TEXT_DIM, a))
	if _toast_t > 0.0:
		draw_string(font, Vector2(0, size.y - 110), _toast, HORIZONTAL_ALIGNMENT_CENTER, w, 20,
			Color(Palette.GOLD, minf(1.0, _toast_t * 2.0)))
	if hint_t > 0.0 and not _film and hint_text != "":
		draw_string(fallback, Vector2(80, size.y - 156), hint_text, HORIZONTAL_ALIGNMENT_CENTER, w - 160, 18,
			Color(Palette.GOLD, minf(1.0, hint_t * 2.0)))
	if debug_footer_visible(_film, debug_hud):
		draw_string(fallback, Vector2(28, size.y - 14), "seed %d   %d fps   F3 style  F6 crt  F2 film" % [
			_seed, Engine.get_frames_per_second()], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.TEXT_DIM, 0.7))


## Frame `frame` of an art entry stretched over `rect`.
func _draw_entry(entry: Dictionary, rect: Rect2, frame: int = 0, color: Color = Color.WHITE) -> void:
	var fs: Vector2 = entry.frame_size
	draw_texture_rect_region(entry.texture, rect, Rect2(Vector2(fs.x * frame, 0), fs), color)


## Art entry fitted (aspect kept) and centred inside `rect`.
func _draw_fitted(entry: Dictionary, rect: Rect2, color: Color = Color.WHITE) -> void:
	var fs: Vector2 = entry.frame_size
	var s := minf(rect.size.x / fs.x, rect.size.y / fs.y)
	var d := fs * s
	_draw_entry(entry, Rect2(rect.get_center() - d * 0.5, d), 0, color)


func _draw_text(sheet: GlyphSheet, font: Font, rect: Rect2, text: String, color: Color, right: bool) -> void:
	if sheet:
		sheet.draw_text(self, rect, text, color, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
	else:
		_draw_aligned(font, rect, text, color, right)


func _draw_feel(font: Font) -> void:
	if not feel_readouts_visible(_prompt_open, _results_open):
		return
	var area := feel_readout_rect(layout)
	if area.size.x < 8.0 or area.size.y < 8.0:
		return
	var parts := PackedStringArray()
	if _combo > 1:
		parts.append("COMBO %d x%.1f" % [_combo, _combo_mult])
	parts.append("C DASH %d" % _dash_charges)
	parts.append("V BOMB %d" % _bomb_charges)
	if _graze_meter > 0.01:
		parts.append("GRAZE")
	var text := "   ".join(parts)
	var fs := 15 if _combo_pop > 0.1 and not Settings.reduced_motion() else 13
	var reserve := 70.0 if _graze_meter > 0.01 else 0.0
	while fs > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > area.size.x - reserve:
		fs -= 1
	var baseline := area.position.y + area.size.y * 0.78
	var color := Palette.GOLD if _combo > 1 else Palette.TEXT_DIM
	draw_string(font, Vector2(area.position.x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	if _graze_meter > 0.01:
		var used := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bar_x := area.position.x + used + 8.0
		var bar_w := minf(64.0, area.end.x - bar_x)
		if bar_w > 4.0:
			draw_rect(Rect2(bar_x, area.position.y + area.size.y * 0.55, bar_w * _graze_meter, 3.0), Palette.GOLD)


func _draw_aligned(font: Font, rect: Rect2, text: String, color: Color, right: bool) -> void:
	var px := int(rect.size.y)
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.93), text,
		HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, px, color)


func _draw_chain(font: Font) -> void:
	var r := layout.chain_rect
	var mult := "x%.1f" % _mult
	if _score_font and _mult_font:
		var count := "+%d" % _chain
		var cw := _mult_font.text_width(count, r.size.y)
		var mw := _score_font.text_width(mult, r.size.y * 0.7)
		var x := r.end.x - cw - mw - 6.0 if layout.chain_align_right else r.position.x
		_mult_font.draw_text(self, Rect2(x, r.position.y, cw, r.size.y), count, Palette.glow(Palette.GOLD, 1.3))
		_score_font.draw_text(self, Rect2(x + cw + 6.0, r.position.y + r.size.y * 0.3, mw, r.size.y * 0.7), mult, Palette.GOLD)
	else:
		_draw_aligned(font, r, "CHAIN %d  %s" % [_chain, mult], Palette.GOLD, layout.chain_align_right)


func _draw_lives() -> void:
	var r := layout.lives_rect
	var icon := art(layout.life_icon_key)
	var step := r.size.y * 1.3
	for i in maxi(_lives, 0):
		var x := r.end.x - (i + 1) * step if layout.lives_align_right else r.position.x + i * step
		if x < r.position.x - 0.5 or x + r.size.y > r.end.x + 0.5:
			break
		var cell := Rect2(x, r.position.y, step, r.size.y)
		if icon.is_empty():
			PlaceholderArt.draw(self, "player_ship", Vector2(r.size.y * 1.25, r.size.y * 0.62), _time, false,
				Color.WHITE, cell.get_center())
			draw_set_transform(Vector2.ZERO)
		else:
			_draw_fitted(icon, cell)


static func boss_title_plate_rect(bar: Rect2, text_width: float) -> Rect2:
	var available_width := maxf(0.0, bar.size.x - BOSS_TITLE_MARGIN * 2.0)
	var plate_width := minf(available_width, maxf(0.0, text_width) + BOSS_TITLE_PADDING.x * 2.0)
	var plate_height := float(BOSS_TITLE_MIN_PX) + BOSS_TITLE_PADDING.y * 2.0
	return Rect2(bar.position + Vector2(BOSS_TITLE_MARGIN, bar.size.y + BOSS_TITLE_BAR_GAP),
		Vector2(plate_width, plate_height))


## WIRE-BOSSTRAIL: the lagging trail as a rect sharing the bar's left edge and
## height, its width scaled by `trail` (clamped to 0..1).
static func trail_rect(bar: Rect2, trail: float) -> Rect2:
	return Rect2(bar.position, Vector2(bar.size.x * clampf(trail, 0.0, 1.0), bar.size.y))


func _draw_boss_bar(font: Font) -> void:
	var r := layout.boss_bar_rect
	var frame := art(layout.boss_bar_frame_key)
	var fill := art(layout.boss_bar_fill_key)
	var title := _boss_name.to_upper()
	if title != "":
		var title_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, BOSS_TITLE_MIN_PX).x
		if _score_font:
			title_width = _score_font.text_width(title, BOSS_TITLE_MIN_PX)
		var plate := boss_title_plate_rect(r, title_width)
		var text_rect := Rect2(plate.position + BOSS_TITLE_PADDING,
			Vector2(maxf(0.0, plate.size.x - BOSS_TITLE_PADDING.x * 2.0), BOSS_TITLE_MIN_PX))
		if _score_font:
			draw_rect(plate, Color(0.0, 0.0, 0.0, BOSS_TITLE_PLATE_ALPHA))
			_score_font.draw_text(self, Rect2(text_rect.position + BOSS_TITLE_SHADOW_OFFSET, text_rect.size),
				title, BOSS_TITLE_DARK)
			_score_font.draw_text(self, text_rect, title, Palette.BOSS)
		else:
			plate.position.y = r.position.y - BOSS_TITLE_BAR_GAP - plate.size.y
			text_rect.position = plate.position + BOSS_TITLE_PADDING
			draw_rect(plate, Color(0.0, 0.0, 0.0, BOSS_TITLE_PLATE_ALPHA))
			var baseline := text_rect.position.y + font.get_ascent(BOSS_TITLE_MIN_PX)
			var origin := Vector2(text_rect.position.x, baseline)
			draw_string_outline(font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, text_rect.size.x,
				BOSS_TITLE_MIN_PX, BOSS_TITLE_OUTLINE_PX, BOSS_TITLE_DARK)
			draw_string(font, origin, title, HORIZONTAL_ALIGNMENT_LEFT, text_rect.size.x,
				BOSS_TITLE_MIN_PX, Palette.BOSS)
	var bar := r
	if frame.is_empty():
		draw_rect(r.grow(2), Color(0, 0, 0, 0.5))
	else:
		_draw_entry(frame, r)
		var f := layout.boss_fill_area
		bar = Rect2(r.position + r.size * f.position, r.size * f.size)
	var filled := Rect2(bar.position, Vector2(bar.size.x * _boss_frac, bar.size.y))
	var trail := _boss_model.trail_fraction(_boss_clock)
	if trail > _boss_frac:
		draw_rect(trail_rect(bar, trail), Color(Palette.BOSS.lightened(BOSS_TRAIL_LIGHTEN), BOSS_TRAIL_ALPHA))
	if fill.is_empty():
		draw_rect(filled, Palette.BOSS)
	else:
		_draw_tiled(fill, filled)
	for b in _boss_breaks:
		var x := bar.position.x + bar.size.x * b
		draw_line(Vector2(x, bar.position.y - 3), Vector2(x, bar.end.y + 3), Palette.TEXT, 2.0)


## Horizontally tiles a segment (kept at its aspect) across `rect`.
func _draw_tiled(entry: Dictionary, rect: Rect2) -> void:
	var fs: Vector2 = entry.frame_size
	var seg := fs.x * rect.size.y / fs.y
	var x := 0.0
	while x < rect.size.x - 0.01:
		var wpx := minf(seg, rect.size.x - x)
		draw_texture_rect_region(entry.texture, Rect2(rect.position + Vector2(x, 0), Vector2(wpx, rect.size.y)),
			Rect2(Vector2.ZERO, Vector2(fs.x * wpx / seg, fs.y)))
		x += seg


func _draw_power_bar(font: Font) -> void:
	if _slots.is_empty():
		return
	var n := _slots.size()
	var r0 := layout.power_bar_rect
	var bar_art := art(layout.power_bar_key)
	var use_art := not bar_art.is_empty() and n == layout.power_bar_art_slots
	if use_art:
		if layout.power_bar_plate.a > 0.0:
			draw_rect(r0, layout.power_bar_plate)
		_draw_entry(bar_art, r0)
	var outers := HudSlots.outer_rects(r0, n, use_art)
	var contents := HudSlots.content_rects(r0, n, use_art)
	var lit_art: Dictionary = art(layout.power_slot_lit_key) if use_art else {}
	for i in n:
		var slot: PowerSlotDef = _slots[i]
		var outer: Rect2 = outers[i]
		var content: Rect2 = contents[i]
		var lvl := int(_levels.get(slot.id, 0))
		var lit := i == _cursor
		if not use_art:
			var bg := Color(0.05, 0.07, 0.15, 0.85)
			if lit:
				var pulse := 0.75 + 0.25 * sin(_time * 10.0)
				bg = Color(Palette.CAPSULE.r * pulse, Palette.CAPSULE.g * pulse, Palette.CAPSULE.b * pulse, 0.95)
			draw_rect(outer, bg)
			draw_rect(outer, Color(slot.color, 0.9 if lvl > 0 else 0.45), false, 2.0)
		elif lit:
			var pulse := 0.8 + 0.2 * sin(_time * 10.0)
			if lit_art.is_empty():
				draw_rect(content, Color(Palette.CAPSULE, 0.9 * pulse))
			else:
				_draw_entry(lit_art, outer, 0, Color(pulse, pulse, pulse, 1.0))
		var label := _labels[i] if i < _labels.size() else slot.label
		var icon: Dictionary = art(layout.slot_icon_prefix + String(slot.id)) if use_art else {}
		var placed := HudSlots.item_layout(content, label, font, not icon.is_empty())
		var icon_rect := placed["icon"] as Rect2
		if icon_rect.size.x > 1.0 and not icon.is_empty():
			_draw_fitted(icon, icon_rect, Color(1, 1, 1, 1.0 if lvl > 0 or lit else 0.55))
		var shown := String(placed["shown"])
		if shown != "":
			var col := Palette.BG if lit and use_art and not lit_art.is_empty() else (
				Palette.TEXT if lit else (slot.color if lvl > 0 else Palette.TEXT_DIM))
			var text_rect := placed["text"] as Rect2
			draw_string(font, Vector2(text_rect.position.x, float(placed["baseline"])), shown,
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(placed["font_size"]), col)
		_draw_slot_pips(outer, content, lvl, slot.color)


func _draw_slot_pips(outer: Rect2, content: Rect2, lvl: int, color: Color) -> void:
	var count := mini(lvl, 6)
	var row := HudSlots.pip_row(outer, content, count)
	if row.size.x < 2.0 or count <= 0:
		return
	var gap := 2.0
	var pip_w := minf(5.0, (row.size.x - gap * float(count - 1)) / float(count))
	if pip_w < 1.5:
		return
	var total := float(count) * pip_w + gap * float(count - 1)
	var x := row.get_center().x - total * 0.5
	for _k in count:
		draw_rect(Rect2(x, row.position.y, pip_w, row.size.y), color)
		x += pip_w + gap


func _draw_upgrades(font: Font) -> void:
	var x := layout.upgrades_origin.x
	for u in _upgrades:
		var def: UpgradeDef = u
		var r := Rect2(x, layout.upgrades_origin.y, 34, 34)
		draw_rect(r, Color(0.05, 0.07, 0.15, 0.8))
		draw_rect(r, def.color, false, 2.0)
		var icon := art(layout.upgrade_icon_prefix + String(def.id))
		if icon.is_empty():
			draw_string(font, r.position + Vector2(0, 23), def.glyph, HORIZONTAL_ALIGNMENT_CENTER, 34, 15, def.color)
		else:
			_draw_fitted(icon, r.grow(-3))
		x += 40.0
