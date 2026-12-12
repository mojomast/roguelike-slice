shader_type canvas_item;
render_mode unshaded;
// GORE-3: threshold a low-res buffer of soft blood blobs into a gooey
// metaball fluid. The buffer is drawn at half/quarter resolution by
// GoreFluid; this is the single full-screen pass that merges nearby drops,
// darkens their rim and adds a wet specular highlight.
//
// Purely presentation: no gameplay reads anything back from this pass.

uniform sampler2D buffer_tex : filter_linear, repeat_disable;
uniform vec4 blood_color : source_color = vec4(0.58, 0.045, 0.055, 1.0);
uniform vec4 blood_dark : source_color = vec4(0.20, 0.01, 0.02, 1.0);
uniform float threshold : hint_range(0.0, 1.0) = 0.55;
uniform float edge_softness : hint_range(0.001, 0.5) = 0.16;
uniform float gloss : hint_range(0.0, 2.0) = 1.0;
uniform float specular : hint_range(0.0, 2.0) = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

float field_at(vec2 uv) {
	vec3 c = texture(buffer_tex, uv).rgb;
	return max(c.r, max(c.g, c.b));
}

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(buffer_tex, 0));
	float f = field_at(UV);
	float mask = smoothstep(threshold, threshold + edge_softness, f);
	if (mask <= 0.003) {
		discard;
	}

	// Field gradient gives a fake surface normal for the wet highlight.
	float dx = field_at(UV + vec2(texel.x, 0.0)) - field_at(UV - vec2(texel.x, 0.0));
	float dy = field_at(UV + vec2(0.0, texel.y)) - field_at(UV - vec2(0.0, texel.y));
	vec2 grad = vec2(dx, dy);
	vec2 n = normalize(grad + vec2(0.0001));
	vec2 light = normalize(vec2(-0.55, -0.85));
	float sheen = pow(clamp(dot(n, -light), 0.0, 1.0), 3.0);
	sheen *= clamp(length(grad) * 6.0, 0.0, 1.0);

	// Gooey body: dark near the threshold rim, saturated toward the core.
	float core = smoothstep(threshold + edge_softness, threshold + edge_softness * 4.0, f);
	vec3 body = mix(blood_dark.rgb, blood_color.rgb, core);
	body = mix(body, blood_color.rgb * 1.25, sheen * gloss * specular);

	COLOR = vec4(body, mask * opacity);
}
