shader_type canvas_item;
render_mode unshaded;
// GORE-3: scrolling flow-map blood for rivers, pools and falls. Background
// and set-piece sprites set flow_dir / flow_speed / gloss plus a vein pulse.
// One cheap pass: two fbm samples, no feedback buffers.
//
// Colour comes from the active level's &"blood" role (see GoreFluid).

#include "res://assets/vfx/shaders/lib/noise.gdshaderinc"

uniform vec4 blood_color : source_color = vec4(0.58, 0.045, 0.055, 1.0);
uniform vec4 blood_dark : source_color = vec4(0.24, 0.012, 0.02, 1.0);
// Direction the blood travels in UV space (normalized by the shader).
uniform vec2 flow_dir = vec2(0.0, -1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.35;
uniform float noise_scale : hint_range(0.5, 32.0) = 5.0;
uniform float gloss : hint_range(0.0, 2.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 8.0) = 1.6;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.3;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	vec2 dir = normalize(flow_dir + vec2(0.0001));
	float t = TIME * flow_speed;
	vec2 flow = uv * noise_scale - dir * t;
	float n = fbm(flow);
	float n2 = fbm(flow * 1.7 + vec2(3.1, 7.4));

	// Vein pulse: bright bands travelling along the flow direction.
	float along = dot(uv, dir) * noise_scale - t * 1.6;
	float pulse = 0.5 + 0.5 * sin(along * 6.2831 + n2 * 6.2831);
	pulse = pow(pulse, 3.0) * pulse_amount * (0.4 + 0.6 * sin(TIME * pulse_speed));

	vec3 body = mix(blood_dark.rgb, blood_color.rgb, clamp(n * 1.15, 0.0, 1.0));
	body += blood_color.rgb * max(pulse, 0.0);
	float sheen = pow(clamp(n2, 0.0, 1.0), 4.0) * gloss;
	body += vec3(sheen) * 0.25;

	vec4 base = texture(TEXTURE, uv);
	COLOR = vec4(body * base.rgb, base.a * opacity);
}
