shader_type canvas_item;
render_mode unshaded, blend_mix;

// The skin paints the enamel, never the coverage. Even a transparent sprite
// centre or a bright background must leave a solid ink edge and a hot centre.
uniform vec4 body_color : source_color;
uniform vec4 accent : source_color;
uniform int silhouette;
uniform bool dashed;
uniform bool skinned;
uniform bool contrast;
uniform float short_axis = 16.0;
uniform float outline_px = 1.5;
uniform float pulse_hz;
uniform float spin;
uniform float heat = 1.0;

float contour(vec2 p) {
	vec2 q = abs(p);
	if (silhouette == 1) { return length(p); }
	if (silhouette == 2) { return q.x + q.y; }
	if (silhouette == 3) { return max(q.x, q.y) + 1.6 * min(q.x, q.y); }
	if (silhouette == 4) {
		float a = mod(atan(p.x, -p.y + 0.00001) + PI / 5.0, TAU / 5.0) - PI / 5.0;
		return length(p) * (cos(a) + 1.65 * abs(sin(a)));
	}
	return max(q.y, dot(q, vec2(0.8660254, 0.5))) / 0.8660254;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (spin != 0.0) {
		float a = TIME * spin;
		p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	}
	float d = contour(p);
	float px = 2.0 / max(short_axis, 1.0);
	float aa = clamp(fwidth(d) * 0.48, 0.02, 0.16);
	float edge = 0.97 - clamp((outline_px + (contrast ? 0.6 : 0.0)) * px, 0.13, 0.39);
	float fill = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float core = 1.0 - smoothstep(edge * 0.26, edge * 0.64, d);
	vec3 paint = body_color.rgb;
	if (skinned) {
		vec4 skin = texture(TEXTURE, UV);
		paint = mix(paint, skin.rgb, skin.a * (contrast ? 0.12 : 0.42));
	}
	// Dashed keys break only the accent stripe; the dark border stays closed.
	float stripe = smoothstep(edge - 0.19, edge, d);
	if (dashed) { stripe *= step(0.0, cos(8.0 * atan(p.y, p.x + 0.00001))); }
	paint = mix(paint, accent.rgb, stripe * 0.85);
	if (silhouette == 1) { paint *= 1.0 - 0.8 * smoothstep(0.26, 0.36, d) * (1.0 - smoothstep(0.38, 0.49, d)); }
	float pulse = 1.0 + 0.08 * sin(TAU * TIME * pulse_hz);
	vec3 light = mix(paint, vec3(1.0), contrast ? 1.0 : 0.88) * heat * pulse;
	vec3 rgb = mix(vec3(0.006, 0.004, 0.015), mix(paint, light, core), fill);
	COLOR = vec4(rgb, 1.0 - smoothstep(0.97 - aa, 0.97 + aa, d));
}
