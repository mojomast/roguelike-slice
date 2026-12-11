shader_type canvas_item;
render_mode unshaded, blend_add;
// Lightning bolt on a Line2D (texture_mode = stretch so UV.y spans the
// width). White core, coloured halo, fast flicker along the bolt.

#include "res://assets/vfx/shaders/lib/blend.gdshaderinc"
#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.55, 0.65, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.6;
uniform float core_width : hint_range(0.0, 1.0) = 0.25;
uniform float flicker_speed : hint_range(0.0, 80.0) = 40.0;

void fragment() {
	float y = abs(UV.y * 2.0 - 1.0);
	float flicker = 0.7 + 0.3 * value_noise(vec2(TIME * flicker_speed, UV.x * 8.0));
	vec4 g = glow_core(y, core_width, 0.7, color.rgb, intensity * flicker);
	COLOR = vec4(g.rgb, g.a * COLOR.a);
}
