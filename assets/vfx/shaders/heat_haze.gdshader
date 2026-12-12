shader_type canvas_item;
render_mode unshaded;
// Post pass 1: screen-space heat haze over registered rectangular regions
// (behind boss engines, over sustained beams). Driven by PostStack uniforms
// and hidden whenever no region is active or reduced motion is enabled.

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
// xy = top-left screen UV, zw = size in screen UV.
uniform vec4 region_rects[8];
// x = strength (UV offset), y = scroll speed, z = noise scale, w = edge softness (0..0.5).
uniform vec4 region_params[8];
uniform int region_count = 0;
uniform float haze_time = 0.0;
uniform float aspect = 1.7777778;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 offset = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= region_count) {
			break;
		}
		vec4 rect = region_rects[i];
		vec4 params = region_params[i];
		if (rect.z <= 0.0 || rect.w <= 0.0 || params.x <= 0.0) {
			continue;
		}
		vec2 local = (uv - rect.xy) / rect.zw;
		if (local.x < 0.0 || local.x > 1.0 || local.y < 0.0 || local.y > 1.0) {
			continue;
		}
		float feather = max(params.w, 0.001);
		float mx = smoothstep(0.0, feather, local.x) * smoothstep(0.0, feather, 1.0 - local.x);
		float my = smoothstep(0.0, feather, local.y) * smoothstep(0.0, feather, 1.0 - local.y);
		float mask = mx * my;
		vec2 n_uv = vec2(uv.x * aspect, uv.y) * params.z + vec2(0.0, haze_time * params.y);
		float nx = fbm(n_uv + vec2(1.7, 9.2)) * 2.0 - 1.0;
		float ny = fbm(n_uv + vec2(8.3, 2.8)) * 2.0 - 1.0;
		offset += vec2(nx / aspect, ny) * params.x * mask;
	}
	vec2 sample_uv = clamp(uv + offset, vec2(0.0), vec2(1.0));
	COLOR = vec4(textureLod(screen_tex, sample_uv, 0.0).rgb, 1.0);
}
