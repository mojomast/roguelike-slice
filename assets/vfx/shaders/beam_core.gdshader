shader_type canvas_item;
render_mode unshaded, blend_add;
// Procedural beam drawn on a rect from origin (UV.x = 0) to the hit point
// (UV.x = 1). One shader covers the laser, rail gun and enemy warning beam
// through material uniforms. length_px keeps noise from stretching.

#include "res://assets/vfx/shaders/lib/blend.gdshaderinc"
#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"
#include "res://assets/vfx/shaders/lib/uv_fx.gdshaderinc"

uniform vec4 color : source_color = vec4(0.3, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.2;
uniform float core_width : hint_range(0.0, 1.0) = 0.22;
uniform float glow_width : hint_range(0.01, 2.0) = 0.6;
uniform float noise_speed : hint_range(0.0, 40.0) = 9.0;
uniform float noise_amount : hint_range(0.0, 1.0) = 0.35;
uniform float wave_amp : hint_range(0.0, 0.5) = 0.0;
uniform float wave_freq : hint_range(0.0, 0.2) = 0.0;
uniform float wave_speed : hint_range(0.0, 40.0) = 10.0;
uniform float length_px = 600.0;

void fragment() {
	vec2 uv = uv_wave(UV, wave_amp, wave_freq * length_px, wave_speed, TIME);
	float y = uv.y * 2.0 - 1.0;
	float n = fbm(vec2(UV.x * length_px * 0.025 - TIME * noise_speed, y * 1.5));
	float dist = abs(y) * (1.0 + (n - 0.5) * 2.0 * noise_amount);
	vec4 g = glow_core(dist, core_width, glow_width, color.rgb, intensity);
	float caps = smoothstep(0.0, 12.0 / length_px, UV.x) * (1.0 - smoothstep(1.0 - 6.0 / length_px, 1.0, UV.x));
	COLOR = vec4(g.rgb, g.a * caps * COLOR.a);
}
