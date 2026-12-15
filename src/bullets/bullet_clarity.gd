class_name BulletClarity
extends RefCounted
## Presentation state cached once per field; change uniforms only on reselection.

const CUES: ProjectileClassStyle = preload("res://data/vfx/projectile_class_styles.tres")
const SHADER := preload("res://assets/vfx/shaders/bullet_clarity.gdshader")
const SHAPES := [&"hex", &"ring", &"diamond", &"spike", &"star"]

var _calm := false
var _contrast := false
var _mode := 0
var _accent := Color.TRANSPARENT


func refresh() -> bool:
	var access := AccessibilityOptions.live
	var calm := Settings.reduced_motion() or AccessibilityOptions.flashes_reduced()
	var contrast := AccessibilityOptions.clarity_on() or (access != null and access.high_contrast_bullets)
	var mode := access.colorblind_mode if access != null else 0
	if _accent == Palette.ENEMY_BULLET and _mode == mode and _calm == calm and _contrast == contrast:
		return false
	_accent = Palette.ENEMY_BULLET
	_mode = mode
	_calm = calm
	_contrast = contrast
	return true


func configure(layer: MultiMeshInstance2D, def: BulletDef) -> void:
	var mat := layer.material as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		layer.material = mat
	var cue := ProjectileClassStyle.presented(CUES, def.interaction, _calm)
	var shape: StringName = cue.shape_key
	var secondary: Color = cue.secondary_tint
	var base := AccessibilityOptions.remap_color(def.color, _mode).lerp(_accent, 0.22)
	mat.set_shader_parameter("body_color", AccessibilityOptions.contrast_bullet_color(base, _contrast))
	mat.set_shader_parameter("accent", AccessibilityOptions.remap_color(secondary, _mode))
	mat.set_shader_parameter("silhouette", maxi(0, SHAPES.find(shape)))
	mat.set_shader_parameter("outline_px", float(cue.outline_px))
	mat.set_shader_parameter("dashed", bool(cue.outline_dash))
	mat.set_shader_parameter("pulse_hz", float(cue.pulse_hz))
	mat.set_shader_parameter("spin", deg_to_rad(float(cue.spin_deg_per_s)))
	mat.set_shader_parameter("contrast", _contrast)
	mat.set_shader_parameter("skinned", layer.texture != null)
	mat.set_shader_parameter("short_axis", minf(def.visual_size.x, def.visual_size.y))
	mat.set_shader_parameter("heat", VfxBus.overbright())
