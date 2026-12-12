shader_type canvas_item;
render_mode unshaded, blend_add;
// Turbulent plasma beam for boss attacks. Uses domain-warped fbm noise to
// carve swirling plasma filaments around a hot white core. Compatible with
// BeamCoreBlock via the length_px uniform.

#include "res://assets/vfx/shaders/lib/blend.gdshaderinc"
#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"
#include "res://assets/vfx/shaders/lib/uv_fx.gdshaderinc"
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

uniform vec4 color_primary : source_color = vec4(1.0, 0.2, 0.55, 1.0);
uniform vec4 color_secondary : source_color = vec4(0.55, 0.15, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.8;
uniform float core_width : hint_range(0.0, 1.0) = 0.22;
uniform float glow_width : hint_range(0.01, 2.0) = 0.72;
uniform float scroll_speed : hint_range(0.0, 40.0) = 14.0;
uniform float turbulence : hint_range(0.0, 2.0) = 0.85;
uniform float warp_strength : hint_range(0.0, 2.0) = 0.65;
uniform float filament_scale : hint_range(0.005, 0.1) = 0.025;
uniform float pulse_speed : hint_range(0.0, 40.0) = 8.0;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.2;
uniform float length_px = 600.0;

void fragment() {
	float y = UV.y * 2.0 - 1.0;
	float safe_len = max(length_px, 1.0);
	vec2 p = uv_scroll(vec2(UV.x * safe_len * filament_scale, y * 2.0), vec2(-scroll_speed * 0.35, 0.0), TIME);
	vec2 warped = domain_warp(p, warp_strength);
	float plasma_a = fbm(warped);
	float plasma_b = fbm(warped * 1.8 - vec2(TIME * scroll_speed * 0.2, y));
	float filaments = vfx_saturate((plasma_a * 0.65 + plasma_b * 0.35) * 1.35);
	float dist = abs(y) * (1.0 + (filaments - 0.5) * turbulence);
	float pulse = 1.0 + sin(TIME * pulse_speed - UV.x * safe_len * 0.02) * pulse_amount;
	vec3 tint_rgb = mix(color_secondary.rgb, color_primary.rgb, filaments);
	vec4 g = glow_core(dist, core_width, glow_width, tint_rgb, intensity * pulse);
	vec3 hot = vfx_hot(g.rgb, filaments * (1.0 - abs(y)) * 0.4);
	float caps = smoothstep(0.0, 16.0 / safe_len, UV.x) * (1.0 - smoothstep(1.0 - 8.0 / safe_len, 1.0, UV.x));
	COLOR = vec4(hot, g.a * caps * COLOR.a);
}
