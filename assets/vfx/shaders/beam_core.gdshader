shader_type canvas_item;
render_mode unshaded, blend_add;
// Procedural beam drawn on a rect from origin (UV.x = 0) to the hit point
// (UV.x = 1). One shader covers the laser, rail gun, enemy warning beam,
// and pulse/wavy/charge beam modes through material uniforms. length_px
// keeps noise and waves from stretching.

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
uniform float pulse_speed : hint_range(0.0, 40.0) = 0.0;
uniform float pulse_freq : hint_range(0.0, 0.2) = 0.0;
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.0;
uniform float charge_progress : hint_range(0.0, 1.0) = 0.0;
uniform float charge_glow : hint_range(0.0, 2.0) = 0.0;
uniform float length_px = 600.0;

void fragment() {
	vec2 uv = uv_wave(UV, wave_amp, wave_freq * length_px, wave_speed, TIME);
	float y = uv.y * 2.0 - 1.0;
	float n = fbm(vec2(UV.x * length_px * 0.025 - TIME * noise_speed, y * 1.5));
	float dist = abs(y) * (1.0 + (n - 0.5) * 2.0 * noise_amount);

	float pulse_mod = 1.0;
	if (pulse_depth > 0.0) {
		float pwave = 0.5 + 0.5 * sin(UV.x * length_px * pulse_freq - TIME * pulse_speed);
		pulse_mod = mix(1.0 - pulse_depth, 1.0, pwave);
	}

	float charge_mod = 1.0;
	float eff_core = core_width;
	float eff_glow = glow_width;
	if (charge_glow > 0.0) {
		float origin_focus = exp(-UV.x * length_px * 0.015) * (1.0 - charge_progress);
		eff_core = core_width * mix(0.35, 1.25, charge_progress);
		eff_glow = glow_width * mix(0.5, 1.2, charge_progress);
		charge_mod = mix(0.25, 1.0 + charge_glow * 0.5, charge_progress) + origin_focus * charge_glow;
	}

	vec4 g = glow_core(dist, eff_core, eff_glow, color.rgb, intensity * pulse_mod * charge_mod);
	float safe_len = max(length_px, 1.0);
	float caps = smoothstep(0.0, 12.0 / safe_len, UV.x) * (1.0 - smoothstep(1.0 - 6.0 / safe_len, 1.0, UV.x));
	COLOR = vec4(g.rgb, g.a * caps * COLOR.a);
}
