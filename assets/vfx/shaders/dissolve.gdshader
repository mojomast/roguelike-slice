shader_type canvas_item;
// Noise-threshold dissolve. One shared material; each drawing node drives its
// own `dissolve` instance uniform from 0 (solid) to 1 (gone), so a dissolve
// never duplicates the material. The edge burns brighter than the body.
// `radial` 0 keeps the square look; 1 gives a soft-edged disc that burns in
// from the rim.

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform float edge_width : hint_range(0.0, 0.25) = 0.06;
uniform float noise_scale : hint_range(1.0, 64.0) = 18.0;
uniform float edge_gain : hint_range(0.0, 4.0) = 1.8;
uniform float radial : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float d = distance(UV, vec2(0.5));
	float n = fbm(UV * noise_scale);
	// Radial dissolves burn from the rim inward.
	n -= radial * 0.35 * d;
	// Bias the threshold so dissolve 0 is fully solid and 1 is fully gone.
	float threshold = dissolve * 1.02 - 0.01;
	float alive = smoothstep(threshold - 0.004, threshold + 0.004, n);
	float edge = smoothstep(edge_width, 0.0, abs(n - threshold)) * step(0.001, dissolve) * alive;
	vec3 body = COLOR.rgb;
	vec3 hot = vfx_hot(edge_color.rgb, edge) * edge_gain;
	float disc = mix(1.0, 1.0 - smoothstep(0.30, 0.5, d), radial);
	COLOR = vec4(mix(body, hot, edge), COLOR.a * alive * disc);
}
