shader_type canvas_item;
render_mode unshaded, blend_mix;
// GORE-2 ground/edge blood splat. Each MultiMesh instance passes a random
// seed and its wetness in INSTANCE_CUSTOM; fbm noise carves an irregular
// splat mask and adds a wet highlight that dries over a couple of seconds.

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"

uniform vec4 blood_color : source_color = vec4(0.58, 0.045, 0.055, 1.0);
uniform vec4 wet_color : source_color = vec4(0.86, 0.24, 0.26, 1.0);
uniform float use_atlas = 0.0;
uniform sampler2D pool_tex : hint_default_white, filter_linear, repeat_disable;

varying vec4 v_custom;
varying float opacity;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	opacity = COLOR.a;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float noise_seed = v_custom.x;
	float wet = clamp(v_custom.y, 0.0, 1.0);
	float pool = step(0.5, v_custom.z);
	vec2 offset = vec2(noise_seed * 37.0, noise_seed * 19.0);
	float n = fbm(p * 2.4 + offset);
	float n2 = fbm(p * 4.1 - offset * 1.7 + 11.3);
	float d = length(p);
	float mask = smoothstep(0.98, 0.34, d + (n - 0.5) * 0.85);
	float angle = noise_seed * 6.2831853;
	vec2 lobe_center = vec2(cos(angle), sin(angle)) * 0.42;
	float lobe = smoothstep(0.52, 0.04, length(p - lobe_center) + (n2 - 0.5) * 0.5);
	float a = clamp(mask * 0.92 + lobe * 0.45, 0.0, 1.0) * opacity;
	float sheen = smoothstep(0.62, 0.98, n2) * wet;
	if (use_atlas > 0.5) {
		vec4 painted;
		if (pool > 0.5) {
			painted = texture(pool_tex, UV);
		} else {
			float frame = floor(clamp(noise_seed, 0.0, 0.999) * 4.0);
			vec2 suv = vec2((UV.x + frame) / 4.0, UV.y);
			painted = texture(TEXTURE, suv);
		}
		a = painted.a * opacity;
		if (a < 0.02) {
			discard;
		}
		vec3 painted_col = mix(painted.rgb, wet_color.rgb, sheen * 0.22);
		COLOR = vec4(painted_col, a);
	} else {
		if (a < 0.01) {
			discard;
		}
		vec3 col = mix(blood_color.rgb, wet_color.rgb, sheen * 0.55);
		col += vec3(0.28, 0.06, 0.06) * pow(clamp(1.0 - d, 0.0, 1.0), 3.0) * wet;
		COLOR = vec4(col, a);
	}
}
