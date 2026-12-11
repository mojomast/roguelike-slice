shader_type canvas_item;
render_mode unshaded;
// Post pass 1: screen-space shockwave rings and rail-gun line warps, with a
// chromatic split on the displaced band. Driven by PostStack uniforms.

#include "res://assets/vfx/shaders/lib/distortion.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
// xy = centre (screen UV), z = radius (UV height units), w = strength.
uniform vec4 rings[4];
uniform float ring_width : hint_range(0.0, 0.2) = 0.045;
// xy = start, zw = end (screen UV); strengths in line_strength.
uniform vec4 lines[2];
uniform vec2 line_strength = vec2(0.0);
uniform float line_width : hint_range(0.0, 0.2) = 0.035;
uniform float aspect = 1.7777778;
uniform float chroma : hint_range(0.0, 3.0) = 1.2;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 off = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		if (rings[i].w != 0.0) {
			off += ring_offset(uv, rings[i].xy, rings[i].z, ring_width, rings[i].w, aspect);
		}
	}
	for (int i = 0; i < 2; i++) {
		float s = i == 0 ? line_strength.x : line_strength.y;
		if (s != 0.0) {
			off += segment_offset(uv, lines[i].xy, lines[i].zw, line_width, s, aspect);
		}
	}
	vec2 split = off * chroma;
	float r = textureLod(screen_tex, uv - off - split, 0.0).r;
	float g = textureLod(screen_tex, uv - off, 0.0).g;
	float b = textureLod(screen_tex, uv - off + split, 0.0).b;
	COLOR = vec4(r, g, b, 1.0);
}
