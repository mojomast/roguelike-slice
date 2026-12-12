class_name VfxOverlay
extends CanvasLayer
## Performance and VFX pool overlay toggled by F9.
## Displays draw calls, rolling-window frame time p95, live VFX per pool,
## live bullets, and live particles against the VFX_RESEARCH §5 budgets.
## Reads counts through public getters and degrades gracefully when a system
## is absent.

const OVERLAY_LAYER := 100
const TOGGLE_KEY := KEY_F9
const FRAME_WINDOW_SIZE := 120
const DEFAULT_REFRESH_INTERVAL := 0.2
const PANEL_MARGIN := 12.0
const PANEL_MIN_WIDTH := 320.0

## Performance budgets from docs/VFX_RESEARCH.md §5.
const BUDGET_FRAME_MS := 16.6
const BUDGET_DRAW_CALLS_FORWARD := 300
const BUDGET_DRAW_CALLS_COMPAT := 200
const BUDGET_PARTICLES_GPU := 20000
const BUDGET_PARTICLES_CPU := 3000
const BUDGET_BULLETS_FORWARD := 2000
const BUDGET_BULLETS_COMPAT := 1000

@export var vfx_bus: VfxBus = null
@export var bullet_field: BulletField = null
@export var window_size: int = FRAME_WINDOW_SIZE
@export var refresh_interval: float = DEFAULT_REFRESH_INTERVAL

var _samples: PackedFloat32Array = PackedFloat32Array()
var _sample_count: int = 0
var _sample_head: int = 0
var _refresh_accum: float = 0.0
var _last_snapshot: Dictionary = {}

var _root: Control
var _panel: PanelContainer
var _header_label: Label
var _body_label: Label


func _ready() -> void:
	layer = OVERLAY_LAYER
	visible = false
	_init_ring_buffer()
	_build_ui()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.pressed and not key_event.echo and key_event.keycode == TOGGLE_KEY:
			toggle()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()


func _process(delta: float) -> void:
	record_frame_ms(delta * 1000.0)
	if not visible:
		return
	_refresh_accum += delta
	if _refresh_accum >= refresh_interval:
		_refresh_accum = 0.0
		refresh()


func toggle() -> void:
	set_open(not visible)


func set_open(open: bool) -> void:
	visible = open
	if visible:
		_refresh_accum = 0.0
		refresh()


func record_frame_ms(ms: float) -> void:
	var cap: int = maxi(1, window_size)
	if _samples.size() != cap:
		_init_ring_buffer()
	_samples[_sample_head] = maxf(0.0, ms)
	_sample_head = (_sample_head + 1) % cap
	if _sample_count < cap:
		_sample_count += 1


func clear_frame_samples() -> void:
	_sample_count = 0
	_sample_head = 0
	_samples.fill(0.0)


## Nearest-rank p95 over the rolling window, matching FrameStats semantics.
func frame_time_p95_ms() -> float:
	if _sample_count <= 0:
		return 0.0
	var active: PackedFloat32Array = _samples.slice(0, _sample_count)
	active.sort()
	var rank: int = int(ceil(0.95 * float(active.size()))) - 1
	return active[clampi(rank, 0, active.size() - 1)]


func is_compat_renderer() -> bool:
	if VfxBus.profile != null:
		return VfxBus.profile.compat
	return VfxProfile.current_method() == "gl_compatibility"


func budgets() -> Dictionary:
	var compat: bool = is_compat_renderer()
	return {
		"frame_ms": BUDGET_FRAME_MS,
		"draw_calls": BUDGET_DRAW_CALLS_COMPAT if compat else BUDGET_DRAW_CALLS_FORWARD,
		"particles": BUDGET_PARTICLES_CPU if compat else BUDGET_PARTICLES_GPU,
		"particles_cpu": BUDGET_PARTICLES_CPU,
		"bullets": BUDGET_BULLETS_COMPAT if compat else BUDGET_BULLETS_FORWARD,
	}


func snapshot() -> Dictionary:
	var bus: VfxBus = _resolve_vfx_bus()
	var vfx_available: bool = bus != null
	var vfx_pools: Dictionary = {}
	var vfx_total_alive: int = 0
	var vfx_created: int = 0
	var vfx_steals: int = 0
	var profile_id: StringName = &""

	if bus != null:
		var s: Dictionary = bus.stats()
		var raw_alive: Dictionary = s.get("alive", {})
		vfx_pools = raw_alive.duplicate()
		vfx_total_alive = int(s.get("total_alive", 0))
		vfx_created = int(s.get("created", 0))
		vfx_steals = int(s.get("steals", 0))
		profile_id = StringName(s.get("profile", &""))

	var particles: Dictionary = _count_live_particles(bus)
	var live_particles_gpu: int = int(particles.get("gpu", 0))
	var live_particles_cpu: int = int(particles.get("cpu", 0))
	var gore: Dictionary = GoreSystem.stats()
	var gore_particles: int = int(gore.get("particles", 0))
	var gore_gibs: int = int(gore.get("gibs", 0))
	var live_particles: int = int(particles.get("total", 0)) + gore_particles + gore_gibs
	live_particles_cpu += gore_particles + gore_gibs

	var bullets_available: bool = bullet_field != null and is_instance_valid(bullet_field)
	var live_bullets: int = 0
	if bullets_available and not bullet_field.pools.is_empty():
		live_bullets = bullet_field.count()

	var draw_calls: int = _read_draw_calls()
	var frame_p95: float = frame_time_p95_ms()
	var b: Dictionary = budgets()
	var compat: bool = is_compat_renderer()

	var gore_over: bool = gore_particles > int(gore.get("particle_budget", 0)) \
		or gore_gibs > int(gore.get("gib_budget", 0))
	var over_budget: Dictionary = {
		"frame_ms": frame_p95 > float(b["frame_ms"]),
		"draw_calls": draw_calls > int(b["draw_calls"]),
		"particles": live_particles > int(b["particles"]) or live_particles_cpu > int(b["particles_cpu"]),
		"bullets": live_bullets > int(b["bullets"]),
		"gore": gore_over,
	}

	return {
		"draw_calls": draw_calls,
		"frame_p95_ms": frame_p95,
		"vfx_available": vfx_available,
		"vfx_pools": vfx_pools,
		"vfx_total_alive": vfx_total_alive,
		"vfx_created": vfx_created,
		"vfx_steals": vfx_steals,
		"live_particles": live_particles,
		"live_particles_gpu": live_particles_gpu,
		"live_particles_cpu": live_particles_cpu,
		"gore": gore,
		"live_gore_particles": gore_particles,
		"live_gore_gibs": gore_gibs,
		"bullets_available": bullets_available,
		"live_bullets": live_bullets,
		"profile": profile_id,
		"compat": compat,
		"budgets": b,
		"over_budget": over_budget,
	}


func refresh() -> void:
	_last_snapshot = snapshot()
	if _body_label != null:
		_render_snapshot(_last_snapshot)


func last_snapshot() -> Dictionary:
	return _last_snapshot


func formatted_text() -> String:
	return _body_label.text if _body_label != null else ""


func _init_ring_buffer() -> void:
	var cap: int = maxi(1, window_size)
	_samples.resize(cap)
	_samples.fill(0.0)
	_sample_count = 0
	_sample_head = 0


func _resolve_vfx_bus() -> VfxBus:
	if vfx_bus != null and is_instance_valid(vfx_bus):
		return vfx_bus
	if is_inside_tree():
		var node: Node = get_node_or_null("/root/VFX")
		if node is VfxBus:
			return node as VfxBus
	return null


func _read_draw_calls() -> int:
	var vp: Viewport = get_viewport()
	if vp == null:
		return 0
	return vp.get_render_info(
		Viewport.RENDER_INFO_TYPE_CANVAS,
		Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
	)


func _count_live_particles(bus: VfxBus) -> Dictionary:
	var gpu: int = 0
	var cpu: int = 0
	if bus == null:
		return {"gpu": 0, "cpu": 0, "total": 0}
	for child in bus.get_children():
		if not (child is VfxInstance):
			continue
		var inst: VfxInstance = child as VfxInstance
		if not inst.active:
			continue
		for block in inst.blocks:
			if block is EmitterBlock:
				var pnode: Node2D = (block as EmitterBlock).particle_node()
				if pnode is GPUParticles2D:
					var g: GPUParticles2D = pnode as GPUParticles2D
					gpu += int(round(float(g.amount) * g.amount_ratio))
				elif pnode is CPUParticles2D:
					var c: CPUParticles2D = pnode as CPUParticles2D
					cpu += c.amount
	return {"gpu": gpu, "cpu": cpu, "total": gpu + cpu}


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "OverlayRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "PerfPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -(PANEL_MIN_WIDTH + PANEL_MARGIN)
	_panel.offset_right = -PANEL_MARGIN
	_panel.offset_top = PANEL_MARGIN
	_panel.custom_minimum_size = Vector2(PANEL_MIN_WIDTH, 0.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.BG.r, Palette.BG.g, Palette.BG.b, 0.86)
	style.border_color = Color(Palette.PLAYER_ACCENT.r, Palette.PLAYER_ACCENT.g, Palette.PLAYER_ACCENT.b, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	_header_label = Label.new()
	_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_label.add_theme_font_size_override("font_size", 13)
	_header_label.add_theme_color_override("font_color", Palette.PLAYER_ACCENT)
	vbox.add_child(_header_label)

	_body_label = Label.new()
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.add_theme_font_size_override("font_size", 12)
	_body_label.add_theme_color_override("font_color", Palette.TEXT)
	vbox.add_child(_body_label)


func _render_snapshot(s: Dictionary) -> void:
	var profile_name: String = String(s.get("profile", &""))
	if profile_name.is_empty():
		profile_name = "compat" if bool(s.get("compat", false)) else "forward+"
	_header_label.text = "VFX PERF [F9]  (%s)" % profile_name

	var b: Dictionary = s["budgets"]
	var over: Dictionary = s["over_budget"]
	var lines: PackedStringArray = PackedStringArray()

	var p95: float = float(s["frame_p95_ms"])
	lines.append("Frame p95 : %5.2f / %.1f ms%s" % [
		p95, float(b["frame_ms"]), "  [!]" if bool(over["frame_ms"]) else ""
	])
	lines.append("Draw calls: %5d / %d%s" % [
		int(s["draw_calls"]), int(b["draw_calls"]), "  [!]" if bool(over["draw_calls"]) else ""
	])

	var part_total: int = int(s["live_particles"])
	var part_gpu: int = int(s["live_particles_gpu"])
	var part_cpu: int = int(s["live_particles_cpu"])
	lines.append("Particles : %5d / %d (GPU:%d CPU:%d)%s" % [
		part_total, int(b["particles"]), part_gpu, part_cpu,
		"  [!]" if bool(over["particles"]) else ""
	])

	var gore: Dictionary = s["gore"]
	if bool(gore.get("available", false)):
		lines.append("Gore      : %5d / %d  (gibs:%d/%d)%s" % [
			int(gore.get("particles", 0)), int(gore.get("particle_budget", 0)),
			int(gore.get("gibs", 0)), int(gore.get("gib_budget", 0)),
			"  [!]" if bool(over["gore"]) else ""
		])
	else:
		lines.append("Gore      :   n/a")

	if bool(s["bullets_available"]):
		lines.append("Bullets   : %5d / %d%s" % [
			int(s["live_bullets"]), int(b["bullets"]), "  [!]" if bool(over["bullets"]) else ""
		])
	else:
		lines.append("Bullets   :   n/a (budget %d)" % int(b["bullets"]))

	if bool(s["vfx_available"]):
		lines.append("VFX alive : %5d  (created:%d steals:%d)" % [
			int(s["vfx_total_alive"]), int(s["vfx_created"]), int(s["vfx_steals"])
		])
		var pools: Dictionary = s["vfx_pools"]
		var active_ids: Array = []
		for id in pools:
			if int(pools[id]) > 0:
				active_ids.append(id)
		active_ids.sort()
		if active_ids.is_empty():
			lines.append("Pools     : (none active)")
		else:
			lines.append("Pools:")
			for id in active_ids:
				lines.append("  %-22s %3d" % [String(id), int(pools[id])])
	else:
		lines.append("VFX alive :   n/a")

	_body_label.text = "\n".join(lines)
	var any_over: bool = bool(over["frame_ms"]) or bool(over["draw_calls"]) \
		or bool(over["particles"]) or bool(over["bullets"]) or bool(over["gore"])
	_header_label.add_theme_color_override("font_color", Palette.DANGER if any_over else Palette.PLAYER_ACCENT)
