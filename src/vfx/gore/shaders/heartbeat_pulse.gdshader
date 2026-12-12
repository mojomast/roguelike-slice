shader_type canvas_item;
render_mode unshaded, blend_mix;
// VFX-L3: a soft dark-red screen-edge throb for the blood level. `strength`
// is the lub-dub envelope computed in heartbeat_pulse.gd; `pulse` is zero
// under reduced motion so the tint stays static.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7777778;
uniform vec4 blood_color : source_color = vec4(0.3, 0.02, 0.025, 1.0);

void fragment() {
	vec2 d = (UV - 0.5) * vec2(aspect, 1.0);
	float edge = smoothstep(0.26, 0.8, length(d));
	float throb = 1.0 + pulse * 0.14 * sin(TIME * 6.0);
	float a = clamp(strength * edge * throb, 0.0, 1.0);
	vec3 col = mix(blood_color.rgb * 0.6, blood_color.rgb, edge);
	COLOR = vec4(col, a);
}
