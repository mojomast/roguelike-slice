shader_type canvas_item;
render_mode unshaded, blend_mix;
// GORE-2 screen-edge blood vignette. `strength` is driven by player damage
// and drains in gore_vignette.gd; `pulse` is zero under reduced motion.

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7777778;
uniform vec4 blood_color : source_color = vec4(0.55, 0.03, 0.04, 1.0);
uniform sampler2D edge_tex : hint_default_black, filter_linear, repeat_disable;

void fragment() {
	vec2 uv = UV;
	vec2 d = (uv - 0.5) * vec2(aspect, 1.0);
	float n = fbm(uv * vec2(7.0, 5.0) + vec2(0.0, TIME * 0.02));
	float n2 = fbm(uv * vec2(13.0, 9.0) + 5.0);
	float edge = smoothstep(0.24, 0.72, length(d));
	float drip = smoothstep(0.62, 0.0, uv.y) * smoothstep(0.34, 0.78, length(d * vec2(0.85, 1.0)));
	float mask = clamp(edge * (0.72 + 0.55 * n) + drip * 0.35 * (0.4 + n2), 0.0, 1.0);
	mask = max(mask, texture(edge_tex, uv).a * 0.85);
	float pulse_k = 1.0 + pulse * 0.18 * sin(TIME * 9.0);
	float a = clamp(strength * mask * pulse_k, 0.0, 1.0);
	vec3 col = mix(blood_color.rgb, blood_color.rgb * 0.55, 1.0 - edge);
	COLOR = vec4(col, a);
}
