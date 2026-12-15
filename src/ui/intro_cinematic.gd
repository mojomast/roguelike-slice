class_name IntroCinematic
extends Control
## The boot cinematic combines drawn effects with the rear-view art kit:
##   0.0  hyperspace streaks: "YEAR 20XX. THE BULLET-HELL WARS NEVER ENDED."
##   3.2  the armada slides in under WARNING tape: "THEY TOOK OUR POWER BAR."
##   6.4  the hero ship arrives; seven essence orbs spiral in and fuse
##   9.6  the fused mega-beam carves through the armada: PEW. PEW.
##  11.6  cut through the blast to the rear camera, then hand off to the title
## Any key, click or button skips it. Cosmetic only: its RNG never touches
## gameplay. Plays once per boot; TitleScreen decides whether to show it.

signal finished

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const DURATION := 15.6
const SCENE_ARMADA := 3.2
const SCENE_HERO := 6.4
const SCENE_BEAM := 9.6
const SCENE_FLASH := 11.6
const ESSENCE_COLORS: Array[Color] = [Color(1, 0.82, 0.3), Color(0.3, 0.95, 1), Color(1, 0.35, 0.75),
	Color(0.8, 0.5, 1), Color(0.5, 0.8, 1), Color(1, 0.5, 0.15), Color(0.3, 1, 0.55)]
const ESSENCE_GLYPHS: Array[String] = ["KN", "SP", "BM", "PR", "AR", "BL", "WV"]
## (time, hook, pitch): sounds fired once as the clock passes them.
const CUES := [[0.2, "start", 0.7], [3.3, "boss_warning", 1.0], [8.2, "offer", 1.0], [9.2, "power_up", 0.8],
	[9.6, "rail", 0.7], [10.0, "explode_big", 1.0], [10.4, "explode_big", 0.85], [10.8, "explode_big", 1.15],
	[11.6, "fusion_ignite", 0.8], [12.6, "missile", 0.62], [13.9, "missile", 0.84],
	[15.1, "rail", 1.25]]

static var played := false

var t := 0.0
var _rng := RandomNumberGenerator.new()
var _stars: Array[Vector3] = []
var _armada: Array[Vector2] = []
var _debris: Array[Vector4] = []
var _cue := 0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 20262
	for i in 220:
		_stars.append(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(0.05, 1.0)))
	for row in 4:
		for k in 3 + row:
			_armada.append(Vector2(row * 70.0 + _rng.randf_range(-8, 8), (k - (2 + row) * 0.5) * 78.0))
	for i in 90:
		_debris.append(Vector4(_rng.randf_range(0, TAU), _rng.randf_range(120, 520), float(i % _armada.size()),
			_rng.randf_range(2, 6)))
	played = true


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	while _cue < CUES.size() and t >= float(CUES[_cue][0]):
		EventBus.sound_requested.emit(String(CUES[_cue][1]), float(CUES[_cue][2]))
		_cue += 1
	if t >= DURATION:
		skip()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree():
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.is_echo()) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		skip()


func skip() -> void:
	if _done:
		return
	_done = true
	visible = false
	finished.emit()
	queue_free()


func _draw() -> void:
	var sz := size
	if t >= SCENE_FLASH or Settings.reduced_motion():
		ReefFlyby.draw(self, t - SCENE_FLASH, false)
		if not Settings.reduced_motion():
			var flash := 1.0 - smoothstep(0.0, 0.36, t - SCENE_FLASH)
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.6, 1, 1, flash * 0.66))
		else:
			_draw_story(sz)
		_draw_bars(sz)
		return
	var shake := Vector2.ZERO
	if t > SCENE_BEAM and t < SCENE_FLASH:
		var k := 1.0 - (t - SCENE_BEAM) / (SCENE_FLASH - SCENE_BEAM)
		shake = Vector2(sin(t * 91.0), cos(t * 77.0)) * 14.0 * k
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.01, 0.03))
	draw_set_transform(shake)
	_draw_stars(sz)
	if t >= SCENE_ARMADA and t < SCENE_FLASH + 0.4:
		_draw_armada(sz)
	if t >= SCENE_HERO and t < SCENE_FLASH + 0.4:
		_draw_hero(sz)
	if t >= SCENE_BEAM and t < SCENE_FLASH:
		_draw_beam(sz)
	draw_set_transform(Vector2.ZERO)
	_draw_story(sz)
	_draw_bars(sz)


func _draw_bars(sz: Vector2) -> void:
	_draw_letterbox(sz)
	draw_string(ThemeDB.fallback_font, Vector2(0, sz.y - 14), "PRESS ANY KEY TO SKIP   ", HORIZONTAL_ALIGNMENT_RIGHT,
		sz.x, 13, Color(1, 1, 1, 0.35))


func _draw_letterbox(sz: Vector2) -> void:
	var bar := 54.0
	draw_rect(Rect2(0, 0, sz.x, bar), Color.BLACK)
	draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color.BLACK)
	if t >= SCENE_ARMADA and t < SCENE_HERO and not Settings.reduced_motion():
		var scroll := fmod(t * 160.0, 240.0)
		for i in int(sz.x / 240.0) + 2:
			var x := i * 240.0 - scroll
			draw_string(DISPLAY_FONT, Vector2(x, 36), "WARNING", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.2, 0.3, 0.9))
			draw_string(DISPLAY_FONT, Vector2(sz.x - x - 140, sz.y - 18), "WARNING", HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
				Color(1, 0.2, 0.3, 0.9))


## Star streaks: warp speed for the opening, slowing to a drift later.
func _draw_stars(sz: Vector2) -> void:
	var c := sz * 0.5
	var warp := clampf(t / 2.4, 0.0, 1.0) * (1.0 - clampf((t - SCENE_ARMADA) / 1.0, 0.0, 0.85))
	for s in _stars:
		var depth := fmod(s.z - t * (0.08 + warp * 0.9), 1.0)
		depth = depth + 1.0 if depth <= 0.0 else depth
		var p := c + Vector2(s.x * sz.x, s.y * sz.y) * (0.08 / depth)
		var tail := c + Vector2(s.x * sz.x, s.y * sz.y) * (0.08 / minf(1.0, depth + 0.02 + warp * 0.18))
		var a := clampf(1.2 - depth, 0.1, 1.0)
		draw_line(tail, p, Color(0.7, 0.85, 1.0, a), 1.0 + (1.0 - depth) * 2.0, true)


func _draw_armada(sz: Vector2) -> void:
	var enter := clampf((t - SCENE_ARMADA) / 1.6, 0.0, 1.0)
	var base := Vector2(lerpf(sz.x + 240.0, sz.x * 0.68, ease(enter, 0.3)), sz.y * 0.47)
	for i in _armada.size():
		var p := base + _armada[i] + Vector2(0, sin(t * 2.0 + i) * 6.0)
		var blow := SCENE_BEAM + 0.35 + i * 0.09
		if t >= blow:
			_draw_explosion(p, t - blow, i)
			continue
		var pts := PackedVector2Array([p + Vector2(-26, 0), p + Vector2(18, -18), p + Vector2(8, 0), p + Vector2(18, 18)])
		draw_colored_polygon(pts, Color(0.25, 0.03, 0.08))
		pts.append(pts[0])
		draw_polyline(pts, Color(1.0, 0.25, 0.35), 2.0, true)
		var eye := 0.6 + 0.4 * sin(t * 9.0 + i * 1.7)
		draw_circle(p + Vector2(-6, 0), 4.0, Color(1.0, 0.3 * eye, 0.2, 1.0))


func _draw_explosion(p: Vector2, age: float, index: int) -> void:
	if age > 1.2:
		return
	var k := age / 1.2
	draw_circle(p, 10.0 + 70.0 * k, Color(1.0, 0.55, 0.2, 0.5 * (1.0 - k)))
	draw_circle(p, 6.0 + 30.0 * k, Color(1.0, 0.95, 0.8, 0.9 * (1.0 - k)))
	draw_arc(p, 14.0 + 110.0 * k, 0.0, TAU, 32, Color(1.0, 0.7, 0.4, 1.0 - k), 3.0, true)
	for d in _debris:
		if int(d.z) != index:
			continue
		var q := p + Vector2.from_angle(d.x) * d.y * k
		draw_rect(Rect2(q, Vector2(d.w, d.w)), Color(1.0, 0.6, 0.3, 1.0 - k))


func _hero_pos(sz: Vector2) -> Vector2:
	var enter := clampf((t - SCENE_HERO) / 1.1, 0.0, 1.0)
	return Vector2(lerpf(-120.0, sz.x * 0.24, ease(enter, 0.25)), sz.y * 0.47 + sin(t * 2.4) * 10.0)


func _draw_hero(sz: Vector2) -> void:
	var p := _hero_pos(sz)
	for k in 6:
		var flicker := 0.6 + 0.4 * sin(t * 40.0 + k)
		draw_line(p + Vector2(-30, 0), p + Vector2(-60 - k * 22.0 * flicker, 0), Color(0.4, 0.9, 1.0, 0.5 - k * 0.07),
			14.0 - k * 2.0, true)
	var hero := SkinLibrary.lookup(TitleScreen.HERO_KEY)
	if hero.is_empty():
		PlaceholderArt.draw(self, "player_ship", Vector2(96, 48), t, false, Color.WHITE, p)
	else:
		var d := SkinnedSprite.draw_size_for(hero, TitleScreen.HERO_SIZE)
		draw_texture_rect(hero.texture, Rect2(p - d * 0.5, d), false)
	var gather := clampf((t - SCENE_HERO - 0.6) / 2.2, 0.0, 1.0)
	if gather < 1.0:
		for i in ESSENCE_COLORS.size():
			var ang := t * 3.0 + i * TAU / ESSENCE_COLORS.size()
			var r := lerpf(230.0, 0.0, ease(gather, 2.2))
			var q := p + Vector2.from_angle(ang) * Vector2(r, r * 0.6)
			draw_circle(q, 22.0, Color(ESSENCE_COLORS[i], 0.25))
			draw_circle(q, 13.0, ESSENCE_COLORS[i])
			draw_string(ThemeDB.fallback_font, q + Vector2(-13, 5), ESSENCE_GLYPHS[i], HORIZONTAL_ALIGNMENT_CENTER, 26, 12,
				Color(0.05, 0.05, 0.1))
	var fuse := t - (SCENE_HERO + 2.8)
	if fuse > 0.0 and fuse < 0.8:
		var k := fuse / 0.8
		draw_circle(p, 40.0 + 260.0 * k, Color(1, 1, 1, 0.6 * (1.0 - k)))
		draw_arc(p, 20.0 + 420.0 * k, 0.0, TAU, 48, Color(1.0, 0.5, 0.9, 1.0 - k), 6.0, true)


## The mega-beam: stacked bands in every essence colour, jittering.
func _draw_beam(sz: Vector2) -> void:
	var p := _hero_pos(sz) + Vector2(40, 0)
	var grow := clampf((t - SCENE_BEAM) / 0.25, 0.0, 1.0)
	var fade := clampf((SCENE_FLASH - t) / 0.4, 0.0, 1.0)
	var h := 120.0 * grow * fade
	for i in ESSENCE_COLORS.size():
		var band := h * (1.0 - float(i) / ESSENCE_COLORS.size())
		var jitter := sin(t * 60.0 + i * 2.0) * 4.0
		draw_rect(Rect2(p.x, p.y - band * 0.5 + jitter, sz.x, band), Color(ESSENCE_COLORS[i], 0.35))
	draw_rect(Rect2(p.x, p.y - h * 0.18, sz.x, h * 0.36), Color(1, 1, 1, 0.95))
	draw_circle(p, h * 0.6, Color(1, 1, 1, 0.8))
	for k in 3:
		var pew_t := t - SCENE_BEAM - 0.3 - k * 0.45
		if pew_t > 0.0 and pew_t < 0.6:
			var s := 1.0 + 1.5 * maxf(0.0, 0.25 - pew_t) * 4.0
			draw_set_transform(Vector2(sz.x * (0.45 + k * 0.17), sz.y * (0.25 + (k % 2) * 0.48)), -0.15 + k * 0.12,
				Vector2(s, s))
			draw_string_outline(DISPLAY_FONT, Vector2(-120, 0), "PEW!", HORIZONTAL_ALIGNMENT_CENTER, 240, 64, 12,
				Color(0.05, 0.0, 0.1, 1.0 - pew_t / 0.6))
			draw_string(DISPLAY_FONT, Vector2(-120, 0), "PEW!", HORIZONTAL_ALIGNMENT_CENTER, 240, 64,
				Color(1.0, 0.85, 0.3, 1.0 - pew_t / 0.6))
	draw_set_transform(Vector2.ZERO)


## Typewriter captions per scene.
func _draw_story(sz: Vector2) -> void:
	var lines := [[0.3, 1.4, "YEAR 20XX."], [1.4, 3.1, "THE BULLET-HELL WARS NEVER ENDED."],
		[3.6, 4.9, "THEY TOOK OUR CAPSULES."], [4.9, 6.3, "THEY TOOK OUR POWER BAR."],
		[6.9, 8.1, "BUT THEY FORGOT ONE THING..."], [8.2, 9.3, "EVERY GUN FUSES."]]
	for line in lines:
		var start: float = line[0]
		var stop: float = line[1]
		if t < start or t > stop + 0.3:
			continue
		var text: String = line[2]
		var shown := text.substr(0, mini(text.length(), int((t - start) * 34.0)))
		var a := clampf((stop + 0.3 - t) / 0.3, 0.0, 1.0)
		var big := text == "EVERY GUN FUSES."
		var fs := 44 if big else 26
		var y := sz.y * (0.5 if big else 0.82)
		var col := Color(1.0, 0.85, 0.3, a) if big else Color(0.85, 0.95, 1.0, a)
		draw_string_outline(DISPLAY_FONT, Vector2(0, y), shown, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, 8,
			Color(0, 0, 0, a))
		draw_string(DISPLAY_FONT, Vector2(0, y), shown, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, col)
