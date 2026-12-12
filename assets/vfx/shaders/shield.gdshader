shader_type canvas_item;
render_mode unshaded, blend_add;
// Force field: fresnel-like rim, drifting hex-ish noise and up to eight hit
// ripples. hits[i] = (uv.x, uv.y, seconds since hit, strength); the caller
// reuses the oldest slot once all eight are busy.

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.4, 0.75, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 6.0) = 1.6;
uniform float rim_width : hint_range(0.01, 0.5) = 0.18;
uniform vec4 hits[8];

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float inside = 1.0 - smoothstep(0.96, 1.0, r);
	float rim = smoothstep(1.0 - rim_width, 0.98, r) * inside;
	vec2 cell = p * 6.0 + vec2(TIME * 0.6, 0.0);
	float hex = smoothstep(0.55, 0.6, value_noise(cell)) * 0.25 * inside;
	float ripple = 0.0;
	for (int i = 0; i < 8; i++) {
		if (hits[i].w > 0.0) {
			float d = distance(UV, hits[i].xy);
			float front = hits[i].z * 1.6;
			ripple += (1.0 - smoothstep(0.0, 0.08, abs(d - front))) * hits[i].w * exp(-hits[i].z * 4.0);
		}
	}
	float v = rim + hex + ripple * inside;
	COLOR = vec4(vfx_hot(color.rgb, ripple) * v * intensity, COLOR.a * vfx_saturate(v));
}
