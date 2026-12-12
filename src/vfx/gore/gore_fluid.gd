class_name GoreFluid
extends CanvasLayer
## GORE-3: the fluid blood look. Renders the live GoreParticles droplets into a
## half/quarter-resolution SubViewport as soft additive blobs, then a single
## full-screen pass (blood_metaball.gdshader) thresholds and shades them into a
## gooey metaball liquid with a glossy dark-red rim and a wet highlight.
##
## Purely visual. It reads the rendered GoreParticles batch (never gameplay
## state), uses its own cosmetic RandomNumberGenerator, and asks the shared gate
## before drawing:
##   GoreSystem.active()  -> draw the layer at all
##   GoreSystem.scale()   -> droplet and buffer looseness (0 .. 1)
##
## On the compatibility renderer the layer can be turned off; the plain
## GoreParticles droplets still draw on their own.

const BLOOD_ROLE := &"blood"
const BLOOD_DARK_ROLE := &"blood_dark"
const BLOOD_BASE := Color(0.58, 0.045, 0.055, 1.0)
const BLOOD_DARK_BASE := Color(0.3, 0.02, 0.025, 1.0)

const METABALL_SHADER := "res://src/vfx/gore/shaders/blood_metaball.gdshader"
const FLOW_SHADER := "res://src/vfx/gore/shaders/blood_flow.gdshader"

## Hard caps: never more than this many blobs, and never a buffer wider/taller
## than these bounds, whatever the window size or gore intensity.
const MAX_FLUID_DROPS := 192
const MAX_BUFFER_WIDTH := 960
const MAX_BUFFER_HEIGHT := 540
const MIN_DOWNSCALE := 2
const MAX_DOWNSCALE := 4

## Multiplies the source droplet size into the low-res blob buffer.
const BLOB_SIZE_MULT := 2.2
const BLOB_FIELD_MIN := 0.25

## 2 = half resolution, 4 = quarter resolution.
@export_range(MIN_DOWNSCALE, MAX_DOWNSCALE) var downscale: int = 2
@export_range(0.0, 1.0) var threshold: float = 0.55
@export_range(0.001, 0.5) var edge_softness: float = 0.16
@export_range(0.0, 2.0) var gloss: float = 1.0
@export_range(0.0, 2.0) var specular: float = 1.0
## False on renderers without the metaball pass; droplets keep drawing.
@export var metaball_enabled: bool = true

var _gore: GoreSystem
var _buffer: SubViewport
var _buffer_texture: ViewportTexture
var _drops: MultiMeshInstance2D
var _mm: MultiMesh
var _composite: ColorRect
var _material: ShaderMaterial
var _screen_size := Vector2(1280.0, 720.0)
var _buffer_size := Vector2i(640, 360)
var _source: MultiMesh
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = GlowSetup.CANVAS_MAX_LAYER
	_rng.seed = 0x60B1F1
	_build()


func _process(_delta: float) -> void:
	refresh()


func _build() -> void:
	_buffer = SubViewport.new()
	_buffer.name = "GoreFluidBuffer"
	_buffer.transparent_bg = true
	_buffer.disable_3d = true
	_buffer.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_buffer.gui_disable_input = true
	add_child(_buffer)

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mm.mesh = quad
	_mm.instance_count = MAX_FLUID_DROPS
	_mm.visible_instance_count = 0
	_drops = MultiMeshInstance2D.new()
	_drops.name = "MetaballDrops"
	_drops.multimesh = _mm
	_drops.texture = VfxTextures.get_texture("soft")
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_drops.material = blend
	_buffer.add_child(_drops)
	_buffer_texture = _buffer.get_texture()

	_composite = ColorRect.new()
	_composite.name = "GoreFluidComposite"
	_composite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_composite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = load(METABALL_SHADER) as Shader
	_material.set_shader_parameter("buffer_tex", _buffer_texture)
	_composite.material = _material
	_composite.visible = false
	add_child(_composite)
	_sync_material()


## Shared gate + renderer toggle. True only on a blood level with gore on.
func is_fluid_active() -> bool:
	return metaball_enabled and GoreSystem.active()


func layer_visible() -> bool:
	return _composite != null and _composite.visible


func metaball_viewport() -> SubViewport:
	return _buffer


func metaball_texture() -> ViewportTexture:
	return _buffer_texture


func metaball_material() -> ShaderMaterial:
	return _material


## The rendered gore droplet batch this pass reads, or null without a node.
func particle_source() -> GoreParticles:
	if _gore == null or not is_instance_valid(_gore):
		_gore = GoreSystem.instance()
	if _gore == null or _gore.particles == null:
		return null
	return _gore.particles


func source_multimesh() -> MultiMesh:
	return _source


func fluid_drop_count() -> int:
	return _mm.visible_instance_count if _mm != null else 0


## Full-intensity droplet cap (192) scaled by the shared gore scale.
func drop_budget() -> int:
	return int(floor(float(MAX_FLUID_DROPS) * GoreSystem.scale()))


func buffer_size() -> Vector2i:
	return _buffer_size


## Rebuilds the low-res blob buffer from the current gore batch. Safe to call
## without waiting for a frame (tests and tools drive it directly).
func refresh() -> bool:
	if _buffer == null or _mm == null:
		return false
	_gore = GoreSystem.instance()
	_screen_size = _viewport_size()
	_buffer_size = _target_buffer_size()

	var active := is_fluid_active()
	if not active:
		_mm.visible_instance_count = 0
		_source = null
		_buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _composite != null:
			_composite.visible = false
		return false

	if _buffer.size != _buffer_size:
		_buffer.size = _buffer_size
	_sync_material()

	var budget := drop_budget()
	var source := _find_multimesh()
	_source = source
	var count := 0
	if source != null and budget > 0:
		var canvas := _canvas_transform()
		var scale_xy := Vector2(float(_buffer_size.x) / maxf(_screen_size.x, 1.0),
			float(_buffer_size.y) / maxf(_screen_size.y, 1.0))
		var limit := mini(source.visible_instance_count, budget)
		for i in limit:
			var xf := source.get_instance_transform_2d(i)
			var tint := source.get_instance_color(i)
			var screen_pos := canvas * xf.origin
			var blob := xf.get_scale().y * BLOB_SIZE_MULT
			var field := clampf(tint.a, BLOB_FIELD_MIN, 1.0)
			var pos := screen_pos * scale_xy
			var size := maxf(0.5, blob * scale_xy.y)
			_mm.set_instance_transform_2d(count, Transform2D(0.0, Vector2(size, size), 0.0, pos))
			_mm.set_instance_color(count, Color(field, field, field, field))
			count += 1
	_mm.visible_instance_count = count
	_buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _composite != null:
		_composite.visible = true
	return true


func _find_multimesh() -> MultiMesh:
	var source := particle_source()
	if source == null:
		return null
	for child in source.get_children():
		if child is MultiMeshInstance2D:
			return (child as MultiMeshInstance2D).multimesh
	return null


func _sync_material() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("blood_color", _role_color(BLOOD_ROLE, BLOOD_BASE))
	_material.set_shader_parameter("blood_dark", _role_color(BLOOD_DARK_ROLE, BLOOD_DARK_BASE))
	_material.set_shader_parameter("threshold", threshold)
	_material.set_shader_parameter("edge_softness", edge_softness)
	_material.set_shader_parameter("gloss", gloss)
	_material.set_shader_parameter("specular", specular)
	_material.set_shader_parameter("opacity", 1.0)


func _role_color(role: StringName, fallback: Color) -> Color:
	return VfxTintProfile.resolve_color_for(GoreSystem.active_tint(), role, fallback)


func _viewport_size() -> Vector2:
	if is_inside_tree() and get_viewport() != null:
		return get_viewport().get_visible_rect().size
	return _screen_size


func _canvas_transform() -> Transform2D:
	if is_inside_tree() and get_viewport() != null:
		return get_viewport().get_canvas_transform()
	return Transform2D.IDENTITY


func _target_buffer_size() -> Vector2i:
	var d := clampi(downscale, MIN_DOWNSCALE, MAX_DOWNSCALE)
	var w := int(round(_screen_size.x / float(d)))
	var h := int(round(_screen_size.y / float(d)))
	w = clampi(w, 1, MAX_BUFFER_WIDTH)
	h = clampi(h, 1, MAX_BUFFER_HEIGHT)
	return Vector2i(w, h)


## Used by the audit/tests: true when the current renderer can run the pass.
static func supports_metaball() -> bool:
	return RenderingServer.get_rendering_device() != null
