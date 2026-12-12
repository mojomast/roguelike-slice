shader_type canvas_item;
render_mode unshaded, blend_add;
// Ribbon segment quad: UV.y runs across the trail, UV.x along it. The
// MultiMesh supplies per-segment colour, so the block can taper and fade a
// whole trail in one draw call. Additive glow keeps the hotspot in HDR.

#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"
#include "res://assets/vfx/shaders/lib/blend.gdshaderinc"

uniform vec4 color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.0;
uniform float core_width : hint_range(0.0, 1.0) = 0.22;
uniform float glow_width : hint_range(0.0, 1.0) = 0.65;

void fragment() {
	float y = abs(UV.y * 2.0 - 1.0);
	vec4 g = glow_core(y, core_width, glow_width, color.rgb, intensity);
	COLOR = vec4(g.rgb * COLOR.rgb, g.a * COLOR.a);
}
