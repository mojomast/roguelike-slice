class_name VfxGallery
extends Node2D
## Standalone VFX gallery and shader swatch viewer:
##   godot --path . res://tools/vfx_gallery.tscn
## Page 0 lays out every VfxDef in data/vfx/defs/ on a grid and replays them
## in a loop. Page 1 renders a live swatch for every shader include in
## assets/vfx/shaders/lib/. F9 toggles VfxOverlay.

enum Page { EFFECTS = 0, SWATCHES = 1 }

const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const HEADER_HEIGHT := 40.0
const GRID_MARGIN := 12.0
const GRID_GAP := 6.0
const GRID_COLS := 8
const SWATCH_COLS := 4
const SWATCH_GAP := 14.0
const LABEL_HEIGHT := 18.0
const MIN_REPLAY_INTERVAL := 1.4
const REPLAY_GAP := 0.45
const TRAIL_ORBIT_RADIUS := 20.0
const TRAIL_ORBIT_SPEED := 3.0
const SHADER_LIB_DIR := "res://assets/vfx/shaders/lib"

var _vfx_bus: VfxBus
var _overlay: VfxOverlay
var _effects_root: Node2D
var _swatches_root: Node2D
var _ui_layer: CanvasLayer
var _header_title: Label
var _header_hint: Label
var _btn_effects: Button
var _btn_swatches: Button

var _def_ids: Array[StringName] = []
var _cells: Array[Dictionary] = []
var _shader_includes: PackedStringArray = PackedStringArray()
var _page: int = Page.EFFECTS
var _time: float = 0.0
var _film_mode: bool = false


func _ready() -> void:
	var args: Dictionary = CliArgs.from_os()
	_film_mode = bool(args.get("film", false))

	_vfx_bus = get_node_or_null("VfxLayer") as VfxBus
	if _vfx_bus == null:
		_vfx_bus = VfxBus.new()
		_vfx_bus.name = "VfxLayer"
		add_child(_vfx_bus)

	_overlay = get_node_or_null("Overlay") as VfxOverlay
	if _overlay == null:
		_overlay = VfxOverlay.new()
		_overlay.name = "Overlay"
		add_child(_overlay)
	_overlay.vfx_bus = _vfx_bus

	_effects_root = Node2D.new()
	_effects_root.name = "EffectsGrid"
	add_child(_effects_root)

	_swatches_root = Node2D.new()
	_swatches_root.name = "ShaderSwatches"
	add_child(_swatches_root)

	_ui_layer = get_node_or_null("UI") as CanvasLayer
	if _ui_layer == null:
		_ui_layer = CanvasLayer.new()
		_ui_layer.name = "UI"
		_ui_layer.layer = 10
		add_child(_ui_layer)

	_build_header()
	_build_effects_grid()
	_build_shader_swatches()
	set_page(Page.EFFECTS)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_TAB or key.keycode == KEY_SPACE:
		set_page(Page.SWATCHES if _page == Page.EFFECTS else Page.EFFECTS)
	elif key.keycode == KEY_1:
		set_page(Page.EFFECTS)
	elif key.keycode == KEY_2:
		set_page(Page.SWATCHES)
	elif key.keycode == KEY_R:
		replay_all()


func _process(delta: float) -> void:
	_time += delta
	if _page != Page.EFFECTS:
		return
	for i in _cells.size():
		var cell: Dictionary = _cells[i]
		if bool(cell["attached"]):
			var anchor: Node2D = cell["anchor"] as Node2D
			var center: Vector2 = cell["center"]
			var phase: float = _time * TRAIL_ORBIT_SPEED + float(i) * 0.4
			anchor.position = center + Vector2(
				cos(phase) * TRAIL_ORBIT_RADIUS,
				sin(phase * 2.0) * (TRAIL_ORBIT_RADIUS * 0.5)
			)
		var timer: float = float(cell["timer"]) - delta
		if timer <= 0.0:
			_replay_cell(cell)
		else:
			cell["timer"] = timer


func listed_def_ids() -> Array[StringName]:
	return _def_ids.duplicate()


func listed_shader_includes() -> PackedStringArray:
	return _shader_includes.duplicate()


func current_page() -> int:
	return _page


func vfx_bus() -> VfxBus:
	return _vfx_bus


func overlay() -> VfxOverlay:
	return _overlay


func set_page(page: int) -> void:
	_page = clampi(page, Page.EFFECTS, Page.SWATCHES)
	var show_effects: bool = _page == Page.EFFECTS
	_effects_root.visible = show_effects
	_vfx_bus.visible = show_effects
	_swatches_root.visible = not show_effects
	if show_effects:
		replay_all()
	else:
		_vfx_bus.clear_all()
	if _header_title != null:
		if show_effects:
			_header_title.text = "VFX GALLERY — %d EFFECTS" % _def_ids.size()
		else:
			_header_title.text = "SHADER INCLUDE SWATCHES — %d INCLUDES" % _shader_includes.size()
	if _btn_effects != null:
		_btn_effects.disabled = show_effects
	if _btn_swatches != null:
		_btn_swatches.disabled = not show_effects


func replay_all() -> void:
	_vfx_bus.clear_all()
	for cell in _cells:
		_replay_cell(cell)


func _build_header() -> void:
	var bar := PanelContainer.new()
	bar.name = "HeaderBar"
	bar.position = Vector2.ZERO
	bar.size = Vector2(VIEWPORT_SIZE.x, HEADER_HEIGHT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.BG.r, Palette.BG.g, Palette.BG.b, 0.92)
	style.border_color = Color(Palette.PLAYER_ACCENT.r, Palette.PLAYER_ACCENT.g, Palette.PLAYER_ACCENT.b, 0.45)
	style.border_width_bottom = 1
	style.set_content_margin_all(6)
	bar.add_theme_stylebox_override("panel", style)
	_ui_layer.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	_header_title = Label.new()
	_header_title.add_theme_font_size_override("font_size", 14)
	_header_title.add_theme_color_override("font_color", Palette.PLAYER_ACCENT)
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(_header_title)

	_btn_effects = Button.new()
	_btn_effects.text = "1: Effects"
	_btn_effects.pressed.connect(func() -> void: set_page(Page.EFFECTS))
	hbox.add_child(_btn_effects)

	_btn_swatches = Button.new()
	_btn_swatches.text = "2: Shader Swatches"
	_btn_swatches.pressed.connect(func() -> void: set_page(Page.SWATCHES))
	hbox.add_child(_btn_swatches)

	if not _film_mode:
		_header_hint = Label.new()
		_header_hint.text = "[Tab] Page  [R] Replay  [F9] Perf Overlay"
		_header_hint.add_theme_font_size_override("font_size", 12)
		_header_hint.add_theme_color_override("font_color", Palette.TEXT_DIM)
		hbox.add_child(_header_hint)


func _build_effects_grid() -> void:
	_def_ids.clear()
	_cells.clear()
	var raw_ids: Array = _vfx_bus.def_ids()
	for raw_id in raw_ids:
		_def_ids.append(StringName(raw_id))
	var count: int = _def_ids.size()
	if count == 0:
		return

	var cols: int = maxi(1, GRID_COLS)
	var rows: int = int(ceil(float(count) / float(cols)))
	var usable_w: float = VIEWPORT_SIZE.x - GRID_MARGIN * 2.0 - GRID_GAP * float(cols - 1)
	var usable_h: float = (VIEWPORT_SIZE.y - HEADER_HEIGHT) - GRID_MARGIN * 2.0 - GRID_GAP * float(rows - 1)
	var cell_w: float = usable_w / float(cols)
	var cell_h: float = usable_h / float(rows)

	for i in count:
		var id: StringName = _def_ids[i]
		var def: VfxDef = _vfx_bus.get_def(id)
		var col: int = i % cols
		var row: int = i / cols
		var origin := Vector2(
			GRID_MARGIN + float(col) * (cell_w + GRID_GAP),
			HEADER_HEIGHT + GRID_MARGIN + float(row) * (cell_h + GRID_GAP)
		)
		var center := origin + Vector2(cell_w * 0.5, (cell_h - LABEL_HEIGHT) * 0.5)

		var bg := ColorRect.new()
		bg.position = origin
		bg.size = Vector2(cell_w, cell_h)
		bg.color = Color(Palette.BG.r + 0.03, Palette.BG.g + 0.035, Palette.BG.b + 0.05, 0.9)
		_effects_root.add_child(bg)

		var lbl := Label.new()
		lbl.text = String(id)
		lbl.position = Vector2(origin.x + 3.0, origin.y + cell_h - LABEL_HEIGHT)
		lbl.size = Vector2(cell_w - 6.0, LABEL_HEIGHT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Palette.TEXT_DIM)
		_effects_root.add_child(lbl)

		var attached: bool = _is_attached_def(def)
		var anchor: Node2D = Node2D.new()
		anchor.name = "Anchor_%s" % String(id)
		anchor.position = center
		_effects_root.add_child(anchor)

		var interval: float = maxf(MIN_REPLAY_INTERVAL, (def.lifetime if def else 1.0) + REPLAY_GAP)
		_cells.append({
			"id": id,
			"def": def,
			"center": center,
			"size": Vector2(cell_w, cell_h - LABEL_HEIGHT),
			"anchor": anchor,
			"attached": attached,
			"handle": 0,
			"timer": interval,
			"interval": interval,
		})


func _is_attached_def(def: VfxDef) -> bool:
	if def == null:
		return false
	for b in def.blocks:
		if b.block == &"line_trail" or b.block == &"ribbon_trail" or b.block == &"afterimage":
			return true
	return false


func _replay_cell(cell: Dictionary) -> void:
	var old_handle: int = int(cell["handle"])
	if old_handle > 0:
		_vfx_bus.stop(old_handle, true)
	var id: StringName = cell["id"]
	var center: Vector2 = cell["center"]
	var cell_size: Vector2 = cell["size"]
	var opts: Dictionary = {
		"rotation": 0.0,
		"direction": Vector2.RIGHT,
		"length": cell_size.x * 0.72,
		"target_pos": center + Vector2(cell_size.x * 0.36, 0.0),
		"scale": 0.75,
	}
	var handle: int = 0
	if bool(cell["attached"]):
		var anchor: Node2D = cell["anchor"] as Node2D
		anchor.position = center
		handle = _vfx_bus.attach(id, anchor, opts)
	else:
		handle = _vfx_bus.play(id, center, opts)
	cell["handle"] = handle
	cell["timer"] = float(cell["interval"])


func _build_shader_swatches() -> void:
	_shader_includes.clear()
	var files: PackedStringArray = DirAccess.get_files_at(SHADER_LIB_DIR)
	var sorted: Array[String] = []
	for f in files:
		if f.ends_with(".gdshaderinc"):
			sorted.append(f)
	sorted.sort()
	for f in sorted:
		_shader_includes.append(f)

	var count: int = _shader_includes.size()
	if count == 0:
		return

	var cols: int = maxi(1, mini(SWATCH_COLS, count))
	var rows: int = int(ceil(float(count) / float(cols)))
	var usable_w: float = VIEWPORT_SIZE.x - GRID_MARGIN * 2.0 - SWATCH_GAP * float(cols - 1)
	var usable_h: float = (VIEWPORT_SIZE.y - HEADER_HEIGHT) - GRID_MARGIN * 2.0 - SWATCH_GAP * float(rows - 1)
	var card_w: float = usable_w / float(cols)
	var card_h: float = usable_h / float(rows)

	for i in count:
		var filename: String = _shader_includes[i]
		var col: int = i % cols
		var row: int = i / cols
		var origin := Vector2(
			GRID_MARGIN + float(col) * (card_w + SWATCH_GAP),
			HEADER_HEIGHT + GRID_MARGIN + float(row) * (card_h + SWATCH_GAP)
		)

		var frame := ColorRect.new()
		frame.position = origin
		frame.size = Vector2(card_w, card_h)
		frame.color = Color(Palette.BG.r + 0.04, Palette.BG.g + 0.045, Palette.BG.b + 0.06, 0.95)
		_swatches_root.add_child(frame)

		var swatch := ColorRect.new()
		swatch.name = "Swatch_%s" % filename.get_basename()
		swatch.position = origin + Vector2(6.0, 6.0)
		swatch.size = Vector2(card_w - 12.0, card_h - 34.0)
		var mat := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = _swatch_shader_code(filename)
		mat.shader = shader
		swatch.material = mat
		_swatches_root.add_child(swatch)

		var lbl := Label.new()
		lbl.text = filename
		lbl.position = Vector2(origin.x + 6.0, origin.y + card_h - 24.0)
		lbl.size = Vector2(card_w - 12.0, 20.0)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Palette.TEXT)
		_swatches_root.add_child(lbl)


func _swatch_shader_code(filename: String) -> String:
	var inc: String = '#include "%s/%s"\n' % [SHADER_LIB_DIR, filename]
	match filename:
		"vfx_common.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	float heat = vfx_saturate(vfx_remap(UV.x, 0.1, 0.9, 0.0, 1.0));
	float pulse = 0.75 + 0.25 * sin(TIME * 2.5 + UV.y * VFX_TAU);
	vec3 col = vfx_hot(vec3(0.15, 0.65, 1.0), heat * pulse);
	COLOR = vec4(vfx_hdr(col, 1.0 + heat * 0.8), 1.0);
}
"""
		"noise.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	vec2 p = domain_warp(UV * 4.5 + vec2(TIME * 0.35, 0.0), 0.75);
	float n = fbm(p);
	COLOR = vec4(vec3(n * 0.35, n * 0.85, n * 1.15), 1.0);
}
"""
		"sdf2d.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	vec2 p = UV - vec2(0.5);
	float c = sd_circle(p - vec2(-0.22, 0.0), 0.14 + 0.02 * sin(TIME * 3.0));
	float b = sd_box(p - vec2(0.22, 0.0), vec2(0.12, 0.12));
	float s = sd_capsule(p, vec2(-0.18, 0.22), vec2(0.18, 0.22), 0.04);
	float d = min(min(c, b), s);
	float fill = sdf_fill(d, 0.02);
	float glow = sdf_glow(d, 0.12);
	vec3 col = vec3(0.2, 0.85, 1.0) * glow + vec3(1.0) * fill;
	COLOR = vec4(col, 1.0);
}
"""
		"palette.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	vec3 top_col = neon_cycle(UV.x + TIME * 0.25);
	vec3 bot_col = cosine_palette(UV.x - TIME * 0.2, vec3(0.5), vec3(0.5), vec3(1.0), vec3(0.1, 0.4, 0.8));
	COLOR = vec4(mix(top_col, bot_col, step(0.5, UV.y)), 1.0);
}
"""
		"blend.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	vec4 beam = glow_core(abs(UV.y - 0.5), 0.06, 0.22, vec3(0.2, 0.8, 1.0), 1.4);
	vec3 bg = vec3(0.08, 0.1, 0.22);
	vec3 scr = blend_screen(bg, beam.rgb);
	vec3 soft = blend_soft_light(vec3(0.3, 0.15, 0.5), beam.rgb);
	COLOR = vec4(mix(scr, soft, step(0.5, UV.x)), 1.0);
}
"""
		"uv_fx.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	vec2 w = uv_wave(UV, 0.04, 18.0, 4.0, TIME);
	vec2 s = uv_scroll(w, vec2(0.2, 0.0), TIME);
	vec2 pol = uv_polar(UV, vec2(0.5));
	float rings = 0.5 + 0.5 * sin(pol.y * 36.0 - TIME * 5.0);
	float grid = 0.5 + 0.5 * sin(s.x * 24.0) * sin(s.y * 24.0);
	COLOR = vec4(vec3(rings * 0.5, grid * 0.8, 0.9), 1.0);
}
"""
		"distortion.gdshaderinc":
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	float r = fract(TIME * 0.45) * 0.55;
	vec2 off = ring_offset(UV, vec2(0.5), r, 0.08, 0.06, 1.0);
	off += segment_offset(UV, vec2(0.15, 0.8), vec2(0.85, 0.2), 0.07, 0.03, 1.0);
	vec2 uvd = UV + off;
	vec2 g = abs(fract(uvd * 10.0 - 0.5) - 0.5);
	float line = 1.0 - smoothstep(0.02, 0.06, min(g.x, g.y));
	COLOR = vec4(mix(vec3(0.06, 0.08, 0.16), vec3(0.3, 0.9, 1.0), line), 1.0);
}
"""
		_:
			return "shader_type canvas_item;\n" + inc + """
void fragment() {
	COLOR = vec4(UV.x, UV.y, 0.5 + 0.5 * sin(TIME), 1.0);
}
"""
