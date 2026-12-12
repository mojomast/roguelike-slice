class_name VfxTintProfile
extends Resource
## Per-level look for the VFX library, layered on top of the renderer profile:
## a colour multiplier over every effect, how hot glowing things burn,
## colour-role remaps, and glow tuning. data/vfx/tints/<id>.tres, referenced
## by LevelDef.vfx_tint.

@export var id: StringName = &"neutral"
## Multiplies every effect's colour (VFX autoload modulate). Can exceed 1.
@export var tint: Color = Color.WHITE
## Scales VfxBus.overbright() (bullets, beams, sparks).
@export var overbright_mult: float = 1.0
@export var glow_intensity_mult: float = 1.0
@export var glow_strength_mult: float = 1.0
@export var glow_bloom_add: float = 0.0
## Optional colour-role remap (role name -> Color, e.g. "explosion" -> green
## fire for biomech levels). Applied when a VfxDef colour is tagged with a
## named role; an empty map keeps every effect's base colour.
@export var color_roles: Dictionary = {}


## Pure lookup: returns the remapped Color for `role` when present in
## `color_roles`, otherwise returns `base` unchanged.
func resolve_color(role: StringName, base: Color) -> Color:
	if role == &"" or color_roles.is_empty():
		return base
	var mapped: Variant = null
	if color_roles.has(role):
		mapped = color_roles[role]
	else:
		var role_str := String(role)
		if color_roles.has(role_str):
			mapped = color_roles[role_str]
	if mapped is Color:
		return mapped as Color
	if mapped is String and Color.html_is_valid(mapped as String):
		return Color.html(mapped as String)
	return base


## Null-safe helper for call sites reading `VfxBus.tint` directly.
static func resolve_color_for(profile: VfxTintProfile, role: StringName, base: Color) -> Color:
	if profile == null:
		return base
	return profile.resolve_color(role, base)
